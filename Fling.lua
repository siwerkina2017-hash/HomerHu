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
local savedPhys: { [BasePart]: PhysicalProperties? } = {}
local anchorCF: CFrame? = nil
local preStepVel: Vector3 = Vector3.zero
local smoothPos: Vector3 = Vector3.zero
local spinAngle = 0.0
local movel = 0.1
local stopping = false

local uiSync: ((boolean) -> ())? = nil
local targetSync: ((string) -> ())? = nil

local function getRoot(): (BasePart?, Humanoid?)
	local char = player.Character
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

local function resetCamera()
	local _, hum = getRoot()
	if hum then
		hum.CameraOffset = Vector3.zero
	end
	camera.CameraType = Enum.CameraType.Custom
	if hum then
		camera.CameraSubject = hum
	end
end

function Fling.BindUI(cb: (boolean) -> ())
	uiSync = cb
end

function Fling.BindTargetLabel(cb: (string) -> ())
	targetSync = cb
end

function Fling.CycleTarget()
	local others: { Player } = {}
	for _, p in Players:GetPlayers() do
		if p ~= player then
			table.insert(others, p)
		end
	end
	if #others == 0 then
		Config.Fling_Target = nil
		if targetSync then targetSync("None") end
		return
	end
	local idx = 1
	for i, p in ipairs(others) do
		if p == Config.Fling_Target then
			idx = (i % #others) + 1
			break
		end
	end
	Config.Fling_Target = others[idx]
	if targetSync then
		targetSync(others[idx].DisplayName)
	end
end

function Fling.Cleanup()
	if stepConn then stepConn:Disconnect(); stepConn = nil end
	if hbConn then hbConn:Disconnect(); hbConn = nil end
	if rsConn then rsConn:Disconnect(); rsConn = nil end
	anchorCF = nil
	resetCamera()
	restoreParts()
end

function Fling.SetEnabled(state: boolean)
	if Config.Fling_Enabled == state then return end
	Config.Fling_Enabled = state
	if uiSync then uiSync(state) end

	if not state then
		stopping = true
		if stepConn then stepConn:Disconnect(); stepConn = nil end
		if hbConn then hbConn:Disconnect(); hbConn = nil end
		if rsConn then rsConn:Disconnect(); rsConn = nil end
		resetCamera()

		local hrp, hum = getRoot()
		if hrp and hum then
			local exitPos = (anchorCF and anchorCF.Position or hrp.Position) + Vector3.new(0, 1.5, 0)
			anchorCF = nil

			hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
			hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
			hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)

			task.spawn(function()
				for _ = 1, 5 do
					local r, h = getRoot()
					if r then
						r.AssemblyLinearVelocity = Vector3.zero
						r.AssemblyAngularVelocity = Vector3.zero
						r.CFrame = CFrame.new(exitPos) * r.CFrame.Rotation
					end
					if h then
						h:ChangeState(Enum.HumanoidStateType.GettingUp)
					end
					RunService.Stepped:Wait()
					if r then
						r.AssemblyLinearVelocity = Vector3.zero
						r.AssemblyAngularVelocity = Vector3.zero
					end
					RunService.Heartbeat:Wait()
				end

				restoreParts()

				local r, h = getRoot()
				if r and not Config.Fly_Enabled then
					local flatLook = Vector3.new(camera.CFrame.LookVector.X, 0, camera.CFrame.LookVector.Z)
					r.CFrame = flatLook.Magnitude > 0.01 and CFrame.lookAt(exitPos, exitPos + flatLook) or CFrame.new(exitPos)
					r.AssemblyLinearVelocity = Vector3.zero
					r.AssemblyAngularVelocity = Vector3.zero
				end
				if h then
					h:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
					h:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, true)
					h:SetStateEnabled(Enum.HumanoidStateType.Dead, true)
					if not Config.Fly_Enabled then
						h.PlatformStand = false
						h.AutoRotate = true
						h:ChangeState(Enum.HumanoidStateType.Running)
					else
						h.AutoRotate = false
					end
				end
				stopping = false
			end)
		else
			anchorCF = nil
			restoreParts()
			stopping = false
		end
		return
	end

	stopping = false
	Fling.Cleanup()

	local startHrp, startHum = getRoot()
	if not startHrp or not startHum then return end

	camera.CameraType = Enum.CameraType.Custom
	camera.CameraSubject = startHum

	anchorCF = startHrp.CFrame
	smoothPos = startHrp.Position
	spinAngle = 0.0
	movel = 0.1

	savedPhys[startHrp] = startHrp.CustomPhysicalProperties
	startHrp.CustomPhysicalProperties = PhysicalProperties.new(100, 0.0, 1.0, 100, 100)

	-- 1. PRE-PHYSICS (Stepped): фиксируем якорь движения и подаём боевой импульс на физический тик
	stepConn = RunService.Stepped:Connect(function(_, dt)
		if not Config.Fling_Enabled or stopping then return end
		local hrp, hum = getRoot()
		local char = player.Character
		if not char or not hrp or not hum or hum.Health <= 0 then
			Fling.SetEnabled(false)
			return
		end

		hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
		hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)

		if Config.Fling_NoClip then
			for _, inst in char:GetDescendants() do
				if inst:IsA("BasePart") then
					if savedCollide[inst] == nil then
						savedCollide[inst] = inst.CanCollide
					end
					inst.CanCollide = false
				end
			end
		end

		-- Обновляем опорную координату (привязка к цели или текущая позиция игрока)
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
					local targetPos = tHrp.Position + tHrp.AssemblyLinearVelocity * 0.11
					anchorCF = CFrame.new(targetPos) * hrp.CFrame.Rotation
				end
			end
		else
			-- Защита от телепортационного выброса: если физика откинула больше чем на 20 стадов за кадр, оставляем старый якорь
			if not anchorCF or (hrp.Position - anchorCF.Position).Magnitude < 20 then
				anchorCF = hrp.CFrame
			end
		end

		if not anchorCF then return end
		hrp.CFrame = anchorCF

		preStepVel = hrp.AssemblyLinearVelocity
		local power = Config.Fling_Power
		spinAngle += dt * 45.0

		local outDir = preStepVel.Magnitude > 2
			and Vector3.new(preStepVel.X, 0.45, preStepVel.Z).Unit
			or Vector3.new(math.cos(spinAngle), 0.45, math.sin(spinAngle)).Unit

		-- Инъекция импульса строго на время шага физического солвера
		hrp.AssemblyLinearVelocity = outDir * power + Vector3.new(0, movel, 0)
		hrp.AssemblyAngularVelocity = Vector3.new(power, power, power)
		movel = -movel
	end)

	-- 2. POST-PHYSICS (Heartbeat): сразу после передачи импульса возвращаем персонажа в anchorCF и гасим отдачу
	hbConn = RunService.Heartbeat:Connect(function()
		if not Config.Fling_Enabled or stopping then return end
		local hrp = getRoot()
		if not hrp or not anchorCF then return end

		hrp.CFrame = anchorCF
		if Config.Fly_Enabled then
			hrp.AssemblyLinearVelocity = preStepVel
		else
			hrp.AssemblyLinearVelocity = Vector3.new(
				math.clamp(preStepVel.X, -80, 80),
				math.clamp(preStepVel.Y, -40, 40),
				math.clamp(preStepVel.Z, -80, 80)
			)
		end
		hrp.AssemblyAngularVelocity = Vector3.zero
	end)

	-- 3. RENDER (RenderStepped): удерживаем якорь до отрисовки и сглаживаем камеру
	rsConn = RunService.RenderStepped:Connect(function(dt)
		if not Config.Fling_Enabled or stopping then return end
		local hrp, hum = getRoot()
		if not hrp or not hum or not anchorCF then return end

		hrp.CFrame = anchorCF
		hrp.AssemblyAngularVelocity = Vector3.zero

		if Config.Fling_AntiShake then
			local targetPos = anchorCF.Position
			if (targetPos - smoothPos).Magnitude > 25 then
				smoothPos = targetPos
			else
				smoothPos = smoothPos:Lerp(targetPos, math.clamp(dt * 24, 0, 1))
			end
			hum.CameraOffset = hrp.CFrame:VectorToObjectSpace(smoothPos - targetPos)
		else
			hum.CameraOffset = Vector3.zero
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

