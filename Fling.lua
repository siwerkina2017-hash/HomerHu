--!strict
local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local Config = require(script.Parent:WaitForChild("Config"))

local Fling = {}

local stepConn: RBXScriptConnection? = nil
local hbConn: RBXScriptConnection? = nil
local rsConn: RBXScriptConnection? = nil
local camInputConn: RBXScriptConnection? = nil
local savedCollide: { [BasePart]: boolean } = {}
local safePos: Vector3? = nil
local phase = 0.0
local syncCallback: ((boolean) -> ())? = nil
local targetLabelCallback: ((string) -> ())? = nil

local camYaw = 0.0
local camPitch = -0.35
local camDist = 14.0
local camFocusPos = Vector3.zero

local function getParts(targetPlayer: Player?): (BasePart?, Humanoid?)
	local p = targetPlayer or player
	local char = p.Character
	if not char then return nil, nil end
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char:FindFirstChildOfClass("Humanoid")
	return hrp, hum
end

local function restoreCollisions()
	for part, orig in savedCollide do
		if part and part.Parent then
			part.CanCollide = orig
		end
	end
	table.clear(savedCollide)
end

local function restoreCamera()
	if camInputConn then
		camInputConn:Disconnect()
		camInputConn = nil
	end
	local _, hum = getParts(player)
	camera.CameraType = Enum.CameraType.Custom
	if hum then
		camera.CameraSubject = hum
	end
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
	safePos = nil
	restoreCollisions()
	restoreCamera()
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
		hum.AutoRotate = false
		safePos = hrp.Position
		camFocusPos = hrp.Position + Vector3.new(0, 2, 0)
		phase = 0.0

		local look = camera.CFrame.LookVector
		camYaw = math.atan2(-look.X, -look.Z)
		camPitch = math.clamp(math.asin(math.clamp(look.Y, -0.95, 0.95)), -1.35, 1.35)
		camDist = math.clamp((camera.CFrame.Position - camFocusPos).Magnitude, 6, 32)

		camInputConn = UserInputService.InputChanged:Connect(function(inp)
			if not Config.Fling_AntiShake then return end
			if inp.UserInputType == Enum.UserInputType.MouseMovement and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
				camYaw -= inp.Delta.X * 0.0055
				camPitch = math.clamp(camPitch - inp.Delta.Y * 0.0055, -1.35, 1.35)
			elseif inp.UserInputType == Enum.UserInputType.MouseWheel then
				camDist = math.clamp(camDist - inp.Position.Z * 2.0, 5, 45)
			end
		end)

		-- 1. PRE-PHYSICS (Stepped): выставляем коллизии, смещение на удар и боевой импульс до расчёта солвера
		stepConn = RunService.Stepped:Connect(function(_, dt)
			local c = player.Character
			local root, humanoid = getParts(player)
			if not c or not root or not humanoid or humanoid.Health <= 0 then
				Fling.SetEnabled(false)
				return
			end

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

			phase += dt * 48.0
			local p = Config.Fling_Power

			-- Определение опорной точки (привязка к цели или свободное управление)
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
						local lead = tHrp.AssemblyLinearVelocity * 0.13
						safePos = tHrp.Position + lead
					end
				end
			else
				if not safePos or (root.Position - safePos).Magnitude > 14 then
					safePos = root.Position
				else
					safePos = root.Position
				end
			end

			if not safePos then return end

			-- Спиральный проход сквозь центр масс цели (удар снизу-сбоку под углом, чтобы цель не стояла сверху)
			local sweepOffset = Vector3.new(
				math.cos(phase) * 1.35,
				math.sin(phase * 1.7) * 0.85,
				math.sin(phase) * 1.35
			)
			local tiltRot = CFrame.Angles(phase * 1.3, phase * 2.1, phase * 0.9)
			root.CFrame = CFrame.new(safePos + sweepOffset) * tiltRot

			-- Инъекция линейного + вращательного импульса прямо перед физическим тиком
			local strikeDir = Vector3.new(math.cos(phase + 1.57), 0.75, math.sin(phase + 1.57)).Unit
			root.AssemblyLinearVelocity = strikeDir * p
			root.AssemblyAngularVelocity = Vector3.new(p, p, p)
		end)

		-- 2. POST-PHYSICS (Heartbeat): сразу после передачи импульса возвращаем персонажа и гасим отдачу
		hbConn = RunService.Heartbeat:Connect(function()
			local root = getParts(player)
			if not root or not safePos then return end

			root.AssemblyLinearVelocity = Vector3.zero
			root.CFrame = CFrame.new(safePos) * root.CFrame.Rotation
		end)

		-- 3. RENDER (RenderStepped): удерживаем плавную камеру без тряски
		rsConn = RunService.RenderStepped:Connect(function(dt)
			local root = getParts(player)
			if not root or not safePos then return end

			root.AssemblyLinearVelocity = Vector3.zero
			root.CFrame = CFrame.new(safePos) * root.CFrame.Rotation

			if Config.Fling_AntiShake then
				camera.CameraType = Enum.CameraType.Scriptable
				local desiredFocus = safePos + Vector3.new(0, 2, 0)
				camFocusPos = camFocusPos:Lerp(desiredFocus, math.clamp(dt * 28, 0, 1))
				local rot = CFrame.fromEulerAnglesYXZ(camPitch, camYaw, 0)
				local camPos = camFocusPos - (rot.LookVector * camDist)
				camera.CFrame = CFrame.lookAt(camPos, camFocusPos)
			else
				if camera.CameraType == Enum.CameraType.Scriptable then
					restoreCamera()
				end
			end
		end)
	else
		Fling.Cleanup()
		if hum then
			hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
			hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, true)
			if not Config.Fly_Enabled then
				hum.AutoRotate = true
			end
		end
		if hrp then
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.AssemblyAngularVelocity = Vector3.zero
			if safePos then
				hrp.CFrame = CFrame.new(safePos)
			else
				hrp.CFrame = CFrame.new(hrp.Position)
			end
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

