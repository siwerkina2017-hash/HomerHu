--!strict
local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local Config = require(script.Parent:WaitForChild("Config"))

local Grab = {}

local hbConn: RBXScriptConnection? = nil
local stepConn: RBXScriptConnection? = nil
local grabbedPlayer: Player? = nil
local savedCollide: { [BasePart]: boolean } = {}
local syncCallback: ((boolean) -> ())? = nil
local statusCallback: ((string) -> ())? = nil

local function getParts(targetPlayer: Player?): (BasePart?, Humanoid?)
	local p = targetPlayer or player
	local char = p.Character
	if not char then return nil, nil end
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char:FindFirstChildOfClass("Humanoid")
	return hrp, hum
end

local function restoreTargetCollisions()
	for part, orig in savedCollide do
		if part and part.Parent then
			part.CanCollide = orig
		end
	end
	table.clear(savedCollide)
end

local function findBestTarget(origin: Vector3): Player?
	local bestPlayer: Player? = nil
	local bestScore = math.huge
	local camPos = camera.CFrame.Position
	local camLook = camera.CFrame.LookVector

	for _, p in Players:GetPlayers() do
		if p ~= player then
			local tHrp, tHum = getParts(p)
			if tHrp and tHum and tHum.Health > 0 then
				local dist = (tHrp.Position - origin).Magnitude
				if dist <= Config.Grab_MaxRange then
					local toTarget = (tHrp.Position - camPos).Unit
					local anglePenalty = (1 - math.clamp(camLook:Dot(toTarget), -1, 1)) * 18
					local score = dist + anglePenalty
					if score < bestScore then
						bestScore = score
						bestPlayer = p
					end
				end
			end
		end
	end
	return bestPlayer
end

function Grab.BindUI(cb: (boolean) -> ())
	syncCallback = cb
end

function Grab.BindStatus(cb: (string) -> ())
	statusCallback = cb
end

function Grab.Cleanup(throwTarget: boolean?)
	if hbConn then hbConn:Disconnect(); hbConn = nil end
	if stepConn then stepConn:Disconnect(); stepConn = nil end

	if grabbedPlayer and grabbedPlayer.Parent then
		local tHrp, tHum = getParts(grabbedPlayer)
		if tHum then
			tHum.PlatformStand = false
		end
		if tHrp then
			if throwTarget and Config.Grab_Throw > 0 then
				local throwDir = (camera.CFrame.LookVector + Vector3.new(0, 0.25, 0)).Unit
				tHrp.AssemblyLinearVelocity = throwDir * Config.Grab_Throw
			else
				tHrp.AssemblyLinearVelocity = Vector3.zero
			end
			tHrp.AssemblyAngularVelocity = Vector3.zero
		end
	end

	restoreTargetCollisions()
	grabbedPlayer = nil
	if statusCallback then
		statusCallback("Target: None")
	end
end

function Grab.SetEnabled(state: boolean)
	if Config.Grab_Enabled == state then return end

	local myHrp, myHum = getParts(player)
	if state then
		if not myHrp or not myHum or myHum.Health <= 0 then
			Config.Grab_Enabled = false
			if syncCallback then syncCallback(false) end
			return
		end

		local target = findBestTarget(myHrp.Position)
		if not target then
			Config.Grab_Enabled = false
			if syncCallback then syncCallback(false) end
			if statusCallback then statusCallback("Target: Not in range") end
			return
		end

		Grab.Cleanup(false)
		Config.Grab_Enabled = true
		grabbedPlayer = target
		if syncCallback then syncCallback(true) end
		if statusCallback then statusCallback("Grabbed: " .. target.DisplayName) end

		-- Отключаем локальные коллизии цели, чтобы она не толкала тебя в полёте
		stepConn = RunService.Stepped:Connect(function()
			if not grabbedPlayer or not grabbedPlayer.Parent then return end
			local tChar = grabbedPlayer.Character
			if not tChar then return end
			for _, inst in tChar:GetDescendants() do
				if inst:IsA("BasePart") then
					if savedCollide[inst] == nil then
						savedCollide[inst] = inst.CanCollide
					end
					inst.CanCollide = false
				end
			end
		end)

		-- Удержание цели перед персонажем и передача физического владения
		hbConn = RunService.Heartbeat:Connect(function()
			local root, hum = getParts(player)
			if not root or not hum or hum.Health <= 0 or not grabbedPlayer or not grabbedPlayer.Parent then
				Grab.SetEnabled(false)
				return
			end

			local tHrp, tHum = getParts(grabbedPlayer)
			if not tHrp or not tHum or tHum.Health <= 0 then
				Grab.SetEnabled(false)
				return
			end

			tHum.PlatformStand = true
			local holdCF = root.CFrame * CFrame.new(0, 0.5, -Config.Grab_Dist)
			tHrp.CFrame = holdCF
			tHrp.AssemblyLinearVelocity = root.AssemblyLinearVelocity
			tHrp.AssemblyAngularVelocity = Vector3.zero
		end)
	else
		Config.Grab_Enabled = false
		if syncCallback then syncCallback(false) end
		Grab.Cleanup(true)
	end
end

Players.PlayerRemoving:Connect(function(p)
	if grabbedPlayer == p then
		Grab.SetEnabled(false)
	end
end)

return Grab
