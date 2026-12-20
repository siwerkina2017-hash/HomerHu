--!strict
local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local Config = require(script.Parent:WaitForChild("Config"))

local Fling = {}

local activeConn: RBXScriptConnection? = nil
local noclipConn: RBXScriptConnection? = nil
local uiSync: ((boolean) -> ())? = nil
local targetSync: ((string) -> ())? = nil

local function getRoot(): (BasePart?, Humanoid?)
	local char = player.Character
	if not char then return nil, nil end
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char:FindFirstChildOfClass("Humanoid")
	return hrp, hum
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

	local movel = 0.1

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

	activeConn = RunService.Heartbeat:Connect(function()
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

		local vel = hrp.AssemblyLinearVelocity
		local power = Config.Fling_Power

		-- 1. До шага физики: подаём экстремальный импульс + микро-сдвиг (обход сна физического тела)
		hrp.AssemblyLinearVelocity = vel * power + Vector3.new(0, power, 0)
		hrp.AssemblyAngularVelocity = Vector3.new(power, power, power)

		RunService.RenderStepped:Wait()

		-- 2. После шага физики (до рендера кадра): возвращаем нормальную скорость, чтобы самому не улететь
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
