--!strict
local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local Config = require(script.Parent:WaitForChild("Config"))

local Fling = {}

local hbConn: RBXScriptConnection? = nil
local rsConn: RBXScriptConnection? = nil
local stepConn: RBXScriptConnection? = nil
local camInputConn: RBXScriptConnection? = nil
local savedCollide: { [BasePart]: boolean } = {}
local safeCF: CFrame? = nil
local syncCallback: ((boolean) -> ())? = nil
local targetLabelCallback: ((string) -> ())? = nil

-- Параметры сглаженной камеры (без тряски от вращения персонажа)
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
	if hbConn then hbConn:Disconnect(); hbConn = nil end
	if rsConn then rsConn:Disconnect(); rsConn = nil end
	if stepConn then stepConn:Disconnect(); stepConn = nil end
	safeCF = nil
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
		safeCF = hrp.CFrame
		camFocusPos = hrp.Position + Vector3.new(0, 2, 0)

		-- Инициализация углов камеры из текущего обзора
		local look = camera.CFrame.LookVector
		camYaw = math.atan2(-look.X, -look.Z)
		camPitch = math.clamp(math.asin(math.clamp(look.Y, -0.95, 0.95)), -1.35, 1.35)
		camDist = math.clamp((camera.CFrame.Position - camFocusPos).Magnitude, 6, 32)

		-- Поворот камеры правой кнопкой мыши и зум колесом в режиме Anti-Shake
		camInputConn = UserInputService.InputChanged:Connect(function(inp)
			if not Config.Fling_AntiShake then return end
			if inp.UserInputType == Enum.UserInputType.MouseMovement and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
				camYaw -= inp.Delta.X * 0.0055
				camPitch = math.clamp(camPitch - inp.Delta.Y * 0.0055, -1.35, 1.35)
			elseif inp.UserInputType == Enum.UserInputType.MouseWheel then
				camDist = math.clamp(camDist - inp.Position.Z * 2.0, 5, 45)
			end
		end)

		-- NoClip конечностей при сохранении коллизии HumanoidRootPart для передачи удара
		stepConn = RunService.Stepped:Connect(function()
			local c = player.Character
			if not c then return end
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
		end)

		-- Основной цикл флинга и привязки к цели
		hbConn = RunService.Heartbeat:Connect(function()
			local root, humanoid = getParts(player)
			if not root or not humanoid or humanoid.Health <= 0 then
				Fling.SetEnabled(false)
				return
			end

			local targetPos: Vector3? = nil

			-- Режим закрепления за выбранным игроком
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
						-- Упреждение по движению цели для плотного попадания хитбоксом
						local lead = tHrp.AssemblyLinearVelocity * 0.11
						targetPos = tHrp.Position + lead
					end
				end
			end

			if targetPos then
				safeCF = CFrame.new(targetPos) * root.CFrame.Rotation
				root.CFrame = safeCF
			else
				local curPos = root.Position
				if safeCF and (curPos - safeCF.Position).Magnitude > 18 then
					root.CFrame = safeCF
					curPos = safeCF.Position
				end
				safeCF = CFrame.new(curPos) * root.CFrame.Rotation
			end

			-- Гашение линейного разгона, чтобы не улететь самому
			local vel = root.AssemblyLinearVelocity
			if targetPos or vel.Magnitude > 90 then
				root.AssemblyLinearVelocity = Vector3.zero
			else
				root.AssemblyLinearVelocity = Vector3.new(vel.X, math.clamp(vel.Y, -30, 30), vel.Z)
			end

			-- Усиленный многоосевой импульс вращения
			local p = Config.Fling_Power
			root.AssemblyAngularVelocity = Vector3.new(p * 0.45, p, p * 0.45)
		end)

		-- Подавление тряски камеры и страховка координат на рендере
		rsConn = RunService.RenderStepped:Connect(function(dt)
			local root = getParts(player)
			if not root or not safeCF then return end

			if Config.Fling_Lock and safeCF then
				root.CFrame = CFrame.new(safeCF.Position) * root.CFrame.Rotation
				root.AssemblyLinearVelocity = Vector3.zero
			elseif root.AssemblyLinearVelocity.Magnitude > 90 then
				root.AssemblyLinearVelocity = Vector3.zero
				root.CFrame = safeCF
			end

			if Config.Fling_AntiShake then
				camera.CameraType = Enum.CameraType.Scriptable
				local desiredFocus = safeCF.Position + Vector3.new(0, 2, 0)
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
			if safeCF then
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
