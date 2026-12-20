--!strict
local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local Config = require(script.Parent:WaitForChild("Config"))

local Fling = {}

local stepConn: RBXScriptConnection? = nil
local hbConn: RBXScriptConnection? = nil
local rsConn: RBXScriptConnection? = nil

local savedCollide: { [BasePart]: boolean } = {}
local basePos: Vector3? = nil
local smoothCamPos: Vector3 = Vector3.zero
local orbitAngle = 0.0
local pulseSign = 1

local uiSync: ((boolean) -> ())? = nil
local targetSync: ((string) -> ())? = nil

local function getCharacter(): (Model?, BasePart?, Humanoid?)
	local char = player.Character
	if not char then return nil, nil, nil end
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char:FindFirstChildOfClass("Humanoid")
	return char, hrp, hum
end

local function getFloorY(char: Model, origin: Vector3): number?
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { char }
	params.FilterType = Enum.RaycastFilterType.Exclude
	local hit = workspace:Raycast(origin + Vector3.new(0, 4, 0), Vector3.new(0, -16, 0), params)
	return hit and hit.Position.Y or nil
end

local function restoreCollisions()
	for part, orig in savedCollide do
		if part and part.Parent then
			part.CanCollide = orig
		end
	end
	table.clear(savedCollide)
end

local function clearCameraOffset()
	local _, _, hum = getCharacter()
	if hum then
		hum.CameraOffset = Vector3.zero
	end
end

function Fling.BindUI(cb: (boolean) -> ())
	uiSync = cb
end

function Fling.BindTargetLabel(cb: (string) -> ())
	targetSync = cb
end

function Fling.CycleTarget()
	local list: { Player } = {}
	for _, p in Players:GetPlayers() do
		if p ~= player then
			table.insert(list, p)
		end
	end
	if #list == 0 then
		Config.Fling_Target = nil
		if targetSync then targetSync("None") end
		return
	end
	local nextIdx = 1
	for i, p in ipairs(list) do
		if p == Config.Fling_Target then
			nextIdx = (i % #list) + 1
			break
		end
	end
	Config.Fling_Target = list[nextIdx]
	if targetSync then
		targetSync(list[nextIdx].DisplayName)
	end
end

function Fling.Cleanup()
	if stepConn then stepConn:Disconnect(); stepConn = nil end
	if hbConn then hbConn:Disconnect(); hbConn = nil end
	if rsConn then rsConn:Disconnect(); rsConn = nil end
	basePos = nil
	clearCameraOffset()
	restoreCollisions()
end

function Fling.SetEnabled(state: boolean)
	if Config.Fling_Enabled == state then return end
	Config.Fling_Enabled = state
	if uiSync then uiSync(state) end

	local char, hrp, hum = getCharacter()

	-- БЕЗОПАСНОЕ ВЫКЛЮЧЕНИЕ (исключает смерть от падения и провал под карту)
	if not state then
		local lastPos = basePos or (hrp and hrp.Position)
		Fling.Cleanup()

		if char and hrp and hum then
			local safeY = lastPos and getFloorY(char, lastPos)
			local finalPos = lastPos or hrp.Position
			if safeY and not Config.Fly_Enabled then
				finalPos = Vector3.new(finalPos.X, safeY + 3.1, finalPos.Z)
			end

			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.AssemblyAngularVelocity = Vector3.zero

			local look = camera.CFrame.LookVector
			local flatLook = Vector3.new(look.X, 0, look.Z)
			hrp.CFrame = flatLook.Magnitude > 0.01
				and CFrame.lookAt(finalPos, finalPos + flatLook)
				or CFrame.new(finalPos)

			hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
			hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, true)
			if not Config.Fly_Enabled then
				hum.PlatformStand = false
				hum.AutoRotate = true
				hum:ChangeState(Enum.HumanoidStateType.Running)
			end
		end
		return
	end

	-- ВКЛЮЧЕНИЕ
	if not char or not hrp or not hum or hum.Health <= 0 then
		Config.Fling_Enabled = false
		if uiSync then uiSync(false) end
		return
	end

	Fling.Cleanup()

	basePos = hrp.Position
	smoothCamPos = hrp.Position
	orbitAngle = 0.0
	pulseSign = 1

	hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
	hum.AutoRotate = false

	-- 1. PRE-PHYSICS (Stepped): NoClip + расчёт опорной позиции + ударный проход
	stepConn = RunService.Stepped:Connect(function(_, dt)
		local c, root, humanoid = getCharacter()
		if not c or not root or not humanoid or humanoid.Health <= 0 then
			Fling.SetEnabled(false)
			return
		end

		if Config.Fling_NoClip then
			for _, inst in c:GetDescendants() do
				if inst:IsA("BasePart") then
					if savedCollide[inst] == nil then
						savedCollide[inst] = inst.CanCollide
					end
					inst.CanCollide = false
				end
			end
		end

		orbitAngle += dt * 50.0
		local power = Config.Fling_Power

		-- Определяем, где должен находиться игрок
		if Config.Fling_Lock then
			local target = Config.Fling_Target
			if not target or not target.Parent then
				Fling.CycleTarget()
				target = Config.Fling_Target
			end
			if target and target.Character then
				local tHrp = target.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				local tHum = target.Character:FindFirstChildOfClass("Humanoid")
				if tHrp and tHum and tHum.Health > 0 then
					basePos = tHrp.Position + tHrp.AssemblyLinearVelocity * 0.12
				end
			end
		elseif Config.Fly_Enabled then
			basePos = root.Position
		else
			-- Обычная ходьба по земле без провала под пол
			local pos = basePos or root.Position
			local move = humanoid.MoveDirection
			if move.Magnitude > 0.01 then
				pos += move.Unit * (humanoid.WalkSpeed * dt)
			end
			local floorY = getFloorY(c, pos)
			if floorY then
				pos = Vector3.new(pos.X, floorY + 3.0, pos.Z)
			end
			basePos = pos
		end

		if not basePos then return end

		-- Микро-орбита вокруг опорной точки для гарантированного касания хитбокса цели
		local strikeOffset = Vector3.new(
			math.cos(orbitAngle) * 1.15,
			math.sin(orbitAngle * 1.5) * 0.35,
			math.sin(orbitAngle) * 1.15
		)
		local strikePos = basePos + strikeOffset
		local rot = Config.Fly_Enabled
			and camera.CFrame.Rotation
			or CFrame.Angles(0, orbitAngle * 2.0, 0)

		root.CFrame = CFrame.new(strikePos) * rot

		-- Подача импульса строго на физический тик (в сторону + вверх за карту)
		local flingVec = Vector3.new(
			math.cos(orbitAngle + 1.57) * power,
			power * 0.55 * pulseSign,
			math.sin(orbitAngle + 1.57) * power
		)
		pulseSign = -pulseSign

		root.AssemblyLinearVelocity = flingVec
		root.AssemblyAngularVelocity = Vector3.new(power, power, power)
	end)

	-- 2. POST-PHYSICS (Heartbeat): мгновенный возврат в basePos и сброс скорости (исключает самоотброс и урон от падения)
	hbConn = RunService.Heartbeat:Connect(function()
		local _, root = getCharacter()
		if not root or not basePos then return end

		if not Config.Fly_Enabled then
			root.AssemblyLinearVelocity = Vector3.zero
		end
		root.AssemblyAngularVelocity = Vector3.zero

		local flatLook = Vector3.new(camera.CFrame.LookVector.X, 0, camera.CFrame.LookVector.Z)
		local stableRot = Config.Fly_Enabled
			and camera.CFrame.Rotation
			or (flatLook.Magnitude > 0.01 and CFrame.lookAt(Vector3.zero, flatLook) or CFrame.identity)

		root.CFrame = CFrame.new(basePos) * stableRot
	end)

	-- 3. RENDER (RenderStepped): удерживаем ровную стойку и сглаживаем камеру через CameraOffset
	rsConn = RunService.RenderStepped:Connect(function(dt)
		local _, root, humanoid = getCharacter()
		if not root or not humanoid or not basePos then return end

		local flatLook = Vector3.new(camera.CFrame.LookVector.X, 0, camera.CFrame.LookVector.Z)
		local stableRot = Config.Fly_Enabled
			and camera.CFrame.Rotation
			or (flatLook.Magnitude > 0.01 and CFrame.lookAt(Vector3.zero, flatLook) or CFrame.identity)

		root.CFrame = CFrame.new(basePos) * stableRot

		if Config.Fling_AntiShake then
			if (basePos - smoothCamPos).Magnitude > 25 then
				smoothCamPos = basePos
			else
				smoothCamPos = smoothCamPos:Lerp(basePos, math.clamp(dt * 24, 0, 1))
			end
			humanoid.CameraOffset = root.CFrame:VectorToObjectSpace(smoothCamPos - basePos)
		else
			humanoid.CameraOffset = Vector3.zero
		end
	end)
end

Players.PlayerRemoving:Connect(function(p)
	if Config.Fling_Target == p then
		Config.Fling_Target = nil
		if targetSync then targetSync("None") end
	end
end)

return Fling
