--!strict
local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local Config = require(script.Parent:WaitForChild("Config"))

local Fling = {}

local stepConn: RBXScriptConnection? = nil
local hbConn: RBXScriptConnection? = nil
local thrust: BodyThrust? = nil
local savedCollide: { [BasePart]: boolean } = {}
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

local function restoreCollisions()
	for part, orig in savedCollide do
		if part and part.Parent then
			part.CanCollide = orig
		end
	end
	table.clear(savedCollide)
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
	if thrust then thrust:Destroy(); thrust = nil end
	restoreCollisions()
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

		local bt = Instance.new("BodyThrust")
		bt.Name = "TouchFlingThrust"
		bt.Force = Vector3.new(Config.Fling_Power, 0, Config.Fling_Power)
		bt.Location = hrp.Position
		bt.Parent = hrp
		thrust = bt

		stepConn = RunService.Stepped:Connect(function()
			local c = player.Character
			if not c then return end
			for _, inst in c:GetDescendants() do
				if inst:IsA("BasePart") then
					if savedCollide[inst] == nil then
						savedCollide[inst] = inst.CanCollide
					end
					if Config.Fling_NoClip then
						inst.CanCollide = false
					end
				end
			end
		end)

		hbConn = RunService.Heartbeat:Connect(function()
			local root, humanoid = getParts(player)
			if not root or not humanoid or humanoid.Health <= 0 then
				Fling.SetEnabled(false)
				return
			end

			local p = Config.Fling_Power
			if thrust and thrust.Parent == root then
				thrust.Force = Vector3.new(p, 0, p)
				thrust.Location = root.Position
			end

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
						root.CFrame = CFrame.new(tHrp.Position + tHrp.AssemblyLinearVelocity * 0.12) * root.CFrame.Rotation
					end
				end
			end

			local vel = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = Vector3.new(
				math.clamp(vel.X, -200, 200),
				math.clamp(vel.Y, -50, 50),
				math.clamp(vel.Z, -200, 200)
			)
			root.AssemblyAngularVelocity = Vector3.new(p, p, p)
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
			hrp.CFrame = CFrame.new(hrp.Position)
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
