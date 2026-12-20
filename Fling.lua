--!strict
local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local Config = require(script.Parent:WaitForChild("Config"))

local Fling = {}

local activeConn: RBXScriptConnection? = nil
local noclipConn: RBXScriptConnection? = nil
local camRenderConn: RBXScriptConnection? = nil
local camInputConn: RBXScriptConnection? = nil

local uiSync: ((boolean) -> ())? = nil
local targetSync: ((string) -> ())? = nil

local camYaw = 0.0
local camPitch = -0.35
local camDist = 14.0
local camFocus = Vector3.zero

local function getRoot(): (BasePart?, Humanoid?)
	local char = player.Character
	if not char then return nil, nil end
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char:FindFirstChildOfClass("Humanoid")
	return hrp, hum
end

local function releaseCamera()
	if camRenderConn then
		camRenderConn:Disconnect()
		camRenderConn = nil
	end
	if camInputConn then
		camInputConn:Disconnect()
		camInputConn = nil
	end
	local _, hum = getRoot()
	camera.CameraType = Enum.CameraType.Custom
	if hum then
		camera.CameraSubject = hum
	end
end

local function bindCamera(startPos: Vector3)
	releaseCamera()
	camFocus = startPos + Vector3.new(0, 2, 0)

	local look = camera.CFrame.LookVector
	camYaw = math.atan2(-look.X, -look.Z)
	camPitch = math.clamp(math.asin(math.clamp(look.Y, -0.95, 0.95)), -1.35, 1.35)
	camDist = math.clamp((camera.CFrame.Position - camFocus).Magnitude, 6, 36)

	camInputConn = UserInputService.InputChanged:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseMovement and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
			camYaw -= inp.Delta.X * 0.0055
			camPitch = math.clamp(camPitch - inp.Delta.Y * 0.0055, -1.35, 1.35)
		elseif inp.UserInputType == Enum.UserInputType.MouseWheel then
			camDist = math.clamp(camDist - inp.Position.Z * 2.0, 5, 45)
		end
	end)

	camRenderConn = RunService.RenderStepped:Connect(function(dt)
		if not Config.Fling_AntiShake then
			if camera.CameraType == Enum.CameraType.Scriptable then
				releaseCamera()
			end
			return
		end

		local hrp = getRoot()
		if not hrp then return end

		camera.CameraType = Enum.CameraType.Scriptable
		local targetFocus = hrp.Position + Vector3.new(0, 2, 0)
		if (targetFocus - camFocus).Magnitude > 30 then
			camFocus = targetFocus
		else
			camFocus = camFocus:Lerp(targetFocus, math.clamp(dt * 26, 0, 1))
		end

		local rot = CFrame.fromEulerAnglesYXZ(camPitch, camYaw, 0)
		local camPos = camFocus - (rot.LookVector * camDist)
		camera.CFrame = CFrame.lookAt(camPos, camFocus)
	end)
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
	releaseCamera()

	local char = player.Character
	if char then
		for _, part in char:GetDescendants() do
			if part:IsA("BasePart") then
				part.CanCollide = (part.Name == "HumanoidRootPart" or part.Name == "Torso" or part.Name == "UpperTorso")
			end
		end
	end
end

function Fling.SetEnabled(state: boolean)
	if Config.Fling_Enabled == state then return end
	Config.Fling_Enabled = state
	if uiSync then uiSync(state) end

	if not state then
		Fling.Cleanup()
		local hrp, hum = getRoot()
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
		end
		return
	end

	Fling.Cleanup()

	local startHrp = getRoot()
	if startHrp and Config.Fling_AntiShake then
		bindCamera(startHrp.Position)
	end

	local movel = 0.1
	local spinAngle = 0.0

	noclipConn = RunService.Stepped:Connect(function()
		if not Config.Fling_NoClip then return end
		local char = player.Character
		if not char then return end
		for _, inst in char:GetDescendants() do
			if inst:IsA("BasePart") and inst.CanCollide then
				inst.CanCollide = false
			end
		end
	end)

	activeConn = RunService.Heartbeat:Connect(function(dt)
		local hrp, hum = getRoot()
		if not hrp or not hum or hum.Health <= 0 then
			Fling.SetEnabled(false)
			return
		end

		if Config.Fling_AntiShake and not camRenderConn then
			bindCamera(hrp.Position)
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

		local vel = hrp.AssemblyLinearVelocity
		local power = Config.Fling_Power
		spinAngle += dt * 40.0

		-- Горизонтальный вектор выброса за карту даже если персонаж стоит неподвижно
		local outDir = vel.Magnitude > 1
			and Vector3.new(vel.X, 0.45, vel.Z).Unit
			or Vector3.new(math.cos(spinAngle), 0.45, math.sin(spinAngle)).Unit

		-- 1. До шага физики: экстремальный импульс в сторону + вверх и раскрутка
		hrp.AssemblyLinearVelocity = outDir * power
		hrp.AssemblyAngularVelocity = Vector3.new(power, power, power)

		RunService.RenderStepped:Wait()

		-- 2. После шага физики: возврат скорости, чтобы самому не улететь
		if hrp and hrp.Parent then
			hrp.AssemblyLinearVelocity = vel
			hrp.AssemblyAngularVelocity = Vector3.zero
		end

		RunService.Stepped:Wait()

		if hrp and hrp.Parent then
			hrp.AssemblyLinearVelocity = vel + Vector3.new(0, movel, 0)
			movel = -movel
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
