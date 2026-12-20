--!strict
local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local Config = require(script.Parent:WaitForChild("Config"))

local Fling = {}

local activeConn: RBXScriptConnection? = nil
local noclipConn: RBXScriptConnection? = nil
local camConn: RBXScriptConnection? = nil

local savedCollide: { [BasePart]: boolean } = {}
local uiSync: ((boolean) -> ())? = nil
local targetSync: ((string) -> ())? = nil
local stopping = false

local function getRoot(): (BasePart?, Humanoid?)
	local char = player.Character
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

local function resetCamera()
	if camConn then
		camConn:Disconnect()
		camConn = nil
	end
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
	if activeConn then
		activeConn:Disconnect()
		activeConn = nil
	end
	if noclipConn then
		noclipConn:Disconnect()
		noclipConn = nil
	end
	resetCamera()
	restoreCollisions()
end

function Fling.SetEnabled(state: boolean)
	if Config.Fling_Enabled == state then return end
	Config.Fling_Enabled = state
	if uiSync then uiSync(state) end

	if not state then
		stopping = true
		if activeConn then
			activeConn:Disconnect()
			activeConn = nil
		end
		if noclipConn then
			noclipConn:Disconnect()
			noclipConn = nil
		end
		resetCamera()

		local hrp, hum = getRoot()
		if hrp and hum then
			local safePos = hrp.Position + Vector3.new(0, 1.5, 0)
			-- Блокируем состояния падения и обнуляем импульс в течение 6 кадров (Pre + Post physics)
			hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
			hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
			hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)

			task.spawn(function()
				for _ = 1, 6 do
					local r, h = getRoot()
					if r then
						r.AssemblyLinearVelocity = Vector3.zero
						r.AssemblyAngularVelocity = Vector3.zero
						r.CFrame = CFrame.new(safePos) * r.CFrame.Rotation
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

				restoreCollisions()

				local r, h = getRoot()
				if r and not Config.Fly_Enabled then
					local flatLook = Vector3.new(camera.CFrame.LookVector.X, 0, camera.CFrame.LookVector.Z)
					r.CFrame = flatLook.Magnitude > 0.01 and CFrame.lookAt(safePos, safePos + flatLook) or CFrame.new(safePos)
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
			restoreCollisions()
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
	local smoothPos = startHrp.Position

	camConn = RunService.RenderStepped:Connect(function(dt)
		local r, h = getRoot()
		if not r or not h then return end
		if Config.Fling_AntiShake then
			local targetPos = r.Position
			if (targetPos - smoothPos).Magnitude > 25 then
				smoothPos = targetPos
			else
				smoothPos = smoothPos:Lerp(targetPos, math.clamp(dt * 22, 0, 1))
			end
			h.CameraOffset = r.CFrame:VectorToObjectSpace(smoothPos - targetPos)
		else
			h.CameraOffset = Vector3.zero
		end
	end)

	local movel = 0.1
	local spinAngle = 0.0

	noclipConn = RunService.Stepped:Connect(function()
		if not Config.Fling_NoClip then return end
		local char = player.Character
		if not char then return end
		for _, inst in char:GetDescendants() do
			if inst:IsA("BasePart") then
				if savedCollide[inst] == nil then
					savedCollide[inst] = inst.CanCollide
				end
				inst.CanCollide = false
			end
		end
	end)

	activeConn = RunService.Heartbeat:Connect(function(dt)
		if not Config.Fling_Enabled or stopping then return end
		local hrp, hum = getRoot()
		if not hrp or not hum or hum.Health <= 0 then
			Fling.SetEnabled(false)
			return
		end

		hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
		hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)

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
					hrp.CFrame = CFrame.new(tHrp.Position + tHrp.AssemblyLinearVelocity * 0.1) * hrp.CFrame.Rotation
				end
			end
		end

		local baseVel = hrp.AssemblyLinearVelocity
		local power = Config.Fling_Power
		spinAngle += dt * 40.0

		local outDir = baseVel.Magnitude > 2
			and Vector3.new(baseVel.X, 0.45, baseVel.Z).Unit
			or Vector3.new(math.cos(spinAngle), 0.45, math.sin(spinAngle)).Unit

		hrp.AssemblyLinearVelocity = outDir * power
		hrp.AssemblyAngularVelocity = Vector3.new(power, power, power)

		RunService.RenderStepped:Wait()

		if not hrp or not hrp.Parent then return end
		if not Config.Fling_Enabled or stopping then
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.AssemblyAngularVelocity = Vector3.zero
			return
		end

		hrp.AssemblyLinearVelocity = baseVel
		hrp.AssemblyAngularVelocity = Vector3.zero

		RunService.Stepped:Wait()

		if not hrp or not hrp.Parent then return end
		if not Config.Fling_Enabled or stopping then
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.AssemblyAngularVelocity = Vector3.zero
			return
		end

		hrp.AssemblyLinearVelocity = baseVel + Vector3.new(0, movel, 0)
		movel = -movel
	end)
end

Players.PlayerRemoving:Connect(function(p)
	if Config.Fling_Target == p then
		Config.Fling_Target = nil
		if targetSync then targetSync("None") end
	end
end)

return Fling
