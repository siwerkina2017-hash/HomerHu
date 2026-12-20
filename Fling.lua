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

local flingAtt: Attachment? = nil
local angVel: AngularVelocity? = nil

local savedCollide: { [BasePart]: boolean } = {}
local savedPhys: { [BasePart]: PhysicalProperties? } = {}
local safePos: Vector3? = nil
local smoothCamPos: Vector3 = Vector3.zero
local phase = 0.0
local syncCallback: ((boolean) -> ())? = nil
local targetLabelCallback: ((string) -> ())? = nil

local function getParts(targetPlayer: Player?): (BasePart?, Humanoid?)
	local p = targetPlayer or player
	local char = p.Character
	if not char then return nil, nil end
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char:FindFirstChildOfClass("Humanoid")
	return hrp, hum
end

local function restoreParts()
	for part, orig in savedCollide do
		if part and part.Parent then
			part.CanCollide = orig
		end
	end
	table.clear(savedCollide)

	for part, phys in savedPhys do
		if part and part.Parent then
			part.CustomPhysicalProperties = phys
		end
	end
	table.clear(savedPhys)
end

local function resetCameraOffset()
	local _, hum = getParts(player)
	if hum then
		hum.CameraOffset = Vector3.zero
	end
	if camera.CameraType == Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Custom
		if hum then
			camera.CameraSubject = hum
		end
	end
end

local function getStableRotation(root: BasePart): CFrame
	if Config.Fly_Enabled then
		return camera.CFrame.Rotation
	end
	local look = camera.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude > 0.01 then
		return CFrame.lookAt(Vector3.zero, flat)
	end
	return root.CFrame.Rotation
end

local function findNearestTarget(origin: Vector3, maxRadius: number): BasePart?
	local bestPart: BasePart? = nil
	local bestDist = maxRadius
	for _, p in Players:GetPlayers() do
		if p ~= player then
			local tHrp, tHum = getParts(p)
			if tHrp and tHum and tHum.Health > 0 then
				local d = (tHrp.Position - origin).Magnitude
				if d < bestDist then
					bestDist = d
					bestPart = tHrp
				end
			end
		end
	end
	return bestPart
end

function Fling.GetNextTarget(current: Player?): Player?
	local list: { Player } = {}
	for _, p in Players:GetPlayers() do
		if p ~= player then
			table.insert(list, p)
		end
	end
	if #list == 0 then return nil end
	if not current then return list[1] end
	for i, p in ipairs(list) do
		if p == current then
			return list[(i % #list) + 1]
		end
	end
	return list[1]
end

function Fling.BindUI(cb: (boolean) -> ())
	syncCallback = cb
end

function Fling.BindTargetLabel(cb: (string) -> ())
	targetLabelCallback = cb
end

function Fling.CycleTarget()
	Config.Fling_Target = Fling.GetNextTarget(Config.Fling_Target)
	if targetLabelCallback then
		targetLabelCallback(Config.Fling_Target and Config.Fling_Target.DisplayName or "None")
	end
end

function Fling.Cleanup()
	if stepConn then stepConn:Disconnect(); stepConn = nil end
	if hbConn then hbConn:Disconnect(); hbConn = nil end
	if rsConn then rsConn:Disconnect(); rsConn = nil end
	if angVel then angVel:Destroy(); angVel = nil end
	if flingAtt then flingAtt:Destroy(); flingAtt = nil end
	safePos = nil
	restoreParts()
	resetCameraOffset()
end

function Fling.SetEnabled(state: boolean)
	if Config.Fling_Enabled == state then return end
	Config.Fling_Enabled = state
	if syncCallback then syncCallback(state) end

	local char = player.Character
	local hrp, hum = getParts(player)

	if state and char and hrp and hum then
		Fling.Cleanup()
		hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
		hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
		hum:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
		hum.AutoRotate = false
		hum.PlatformStand = true

		safePos = hrp.Position
		smoothCamPos = hrp.Position
		phase = 0.0

		-- Камера остаётся в штатном режиме Custom (работает ShiftLock, ПКМ, зум и от 1-го лица)
		camera.CameraType = Enum.CameraType.Custom
		camera.CameraSubject = hum

		savedPhys[hrp] = hrp.CustomPhysicalProperties
		hrp.CustomPhysicalProperties = PhysicalProperties.new(100, 0.0, 1.0, 100, 100)

		local att = Instance.new("Attachment")
		att.Parent = hrp
		flingAtt = att

		local av = Instance.new("AngularVelocity")
		av.Attachment0 = att
		av.MaxTorque = math.huge
		av.AngularVelocity = Vector3.new(0, Config.Fling_Power, 0)
		av.RelativeTo = Enum.ActuatorRelativeTo.World
		av.Parent = hrp
		angVel = av

		-- 1. PRE-PHYSICS (Stepped): коллизии, смещение на удар и вращательный импульс до шага физики
		stepConn = RunService.Stepped:Connect(function(_, dt)
			local c = player.Character
			local root, humanoid = getParts(player)
			if not c or not root or not humanoid or humanoid.Health <= 0 then
				Fling.SetEnabled(false)
				return
			end

			humanoid.PlatformStand = true

			for _, inst in c:GetDescendants() do
				if inst:IsA("BasePart") then
					if savedCollide[inst] == nil then
						savedCollide[inst] = inst.CanCollide
					end
					if Config.Fling_NoClip then
						inst.CanCollide = (inst.Name == "HumanoidRootPart")
					end
				end
			end

			phase += dt * 55.0
			local p = Config.Fling_Power
			if angVel then
				angVel.Enabled = true
				angVel.AngularVelocity = Vector3.new(p * 0.35, p, p * 0.35)
			end

			if Config.Fly_Enabled then
				safePos = root.Position
			elseif not Config.Fling_Lock and safePos then
				local moveDir = humanoid.MoveDirection
				if moveDir.Magnitude > 0.01 then
					safePos += moveDir.Unit * (humanoid.WalkSpeed * dt)
				end
				local rayParams = RaycastParams.new()
				rayParams.FilterDescendantsInstances = { c }
				rayParams.FilterType = Enum.RaycastFilterType.Exclude
				local hit = workspace:Raycast(safePos + Vector3.new(0, 3, 0), Vector3.new(0, -12, 0), rayParams)
				if hit then
					safePos = Vector3.new(safePos.X, hit.Position.Y + 3.0, safePos.Z)
				end
			end

			local strikeCenter = safePos
			if Config.Fling_Lock then
				if not Config.Fling_Target or not Config.Fling_Target.Parent then
					Config.Fling_Target = Fling.GetNextTarget(nil)
					if targetLabelCallback then
						targetLabelCallback(Config.Fling_Target and Config.Fling_Target.DisplayName or "None")
					end
				end
				if Config.Fling_Target then
					local tHrp, tHum = getParts(Config.Fling_Target)
					if tHrp and tHum and tHum.Health > 0 then
						safePos = tHrp.Position + tHrp.AssemblyLinearVelocity * 0.14
						strikeCenter = safePos
					end
				end
			elseif safePos then
				local nearHrp = findNearestTarget(safePos, 14.0)
				if nearHrp then
					strikeCenter = nearHrp.Position + nearHrp.AssemblyLinearVelocity * 0.12
				end
			end

			if not strikeCenter or not safePos then return end

			local sweep = Vector3.new(math.cos(phase) * 1.4, math.sin(phase * 1.5) * 0.5, math.sin(phase) * 1.4)
			root.CFrame = CFrame.new(strikeCenter + sweep) * CFrame.Angles(0, phase * 2.5, 0)

			local tangent = Vector3.new(-math.sin(phase), 0.65, math.cos(phase)).Unit
			root.AssemblyLinearVelocity = tangent * p
			root.AssemblyAngularVelocity = Vector3.new(p * 0.35, p, p * 0.35)
		end)

		-- 2. POST-PHYSICS (Heartbeat): возвращаем персонажа в ровную стойку (в полёте — по камере) и гасим отдачу
		hbConn = RunService.Heartbeat:Connect(function()
			local root = getParts(player)
			if not root or not safePos then return end

			if not Config.Fly_Enabled then
				root.AssemblyLinearVelocity = Vector3.zero
			end
			root.AssemblyAngularVelocity = Vector3.zero
			root.CFrame = CFrame.new(safePos) * getStableRotation(root)
		end)

		-- 3. RENDER (RenderStepped): стабилизируем визуальную позу и компенсируем микро-рывки камеры через CameraOffset
		rsConn = RunService.RenderStepped:Connect(function(dt)
			local root, humanoid = getParts(player)
			if not root or not humanoid or not safePos then return end

			if not Config.Fly_Enabled then
				root.AssemblyLinearVelocity = Vector3.zero
			end
			root.AssemblyAngularVelocity = Vector3.zero
			root.CFrame = CFrame.new(safePos) * getStableRotation(root)

			if Config.Fling_AntiShake then
				smoothCamPos = smoothCamPos:Lerp(safePos, math.clamp(dt * 24, 0, 1))
				local worldDelta = smoothCamPos - root.Position
				-- Переводим дельту в локальные координаты персонажа, чтобы штатная камера не дёргалась
				humanoid.CameraOffset = root.CFrame:VectorToObjectSpace(worldDelta)
			else
				humanoid.CameraOffset = Vector3.zero
			end
		end)
	else
		local exitPos = safePos or (hrp and hrp.Position)
		Fling.Cleanup()
		if hum then
			hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
			hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, true)
			hum:SetStateEnabled(Enum.HumanoidStateType.GettingUp, true)
			if not Config.Fly_Enabled then
				hum.PlatformStand = false
				hum.AutoRotate = true
				hum:ChangeState(Enum.HumanoidStateType.GettingUp)
			end
		end
		if hrp then
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.AssemblyAngularVelocity = Vector3.zero
			local pos = exitPos or hrp.Position
			local flatLook = Vector3.new(camera.CFrame.LookVector.X, 0, camera.CFrame.LookVector.Z)
			hrp.CFrame = flatLook.Magnitude > 0.01 and CFrame.lookAt(pos, pos + flatLook) or CFrame.new(pos)
		end
	end
end

Players.PlayerRemoving:Connect(function(p)
	if Config.Fling_Target == p then
		Config.Fling_Target = nil
		if targetLabelCallback then
			targetLabelCallback("None")
		end
	end
end)

return Fling
