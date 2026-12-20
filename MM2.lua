--!strict
local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local Config = require(script.Parent:WaitForChild("Config"))

local MM2 = {}

export type RoleInfo = {
	role: string,
	color: Color3,
}

local ROLE_COLORS = {
	Murderer = Color3.fromRGB(255, 55, 70),
	Sheriff  = Color3.fromRGB(45, 145, 255),
	Hero     = Color3.fromRGB(255, 200, 45),
	Innocent = Color3.fromRGB(65, 225, 115),
}

local mainConn: RBXScriptConnection? = nil
local fovCircle: Frame? = nil
local fovStroke: UIStroke? = nil
local lastGrabTick = 0.0
local farmIndex = 1

local function getMyParts(): (Model?, BasePart?, Humanoid?)
	local char = player.Character
	if not char then return nil, nil, nil end
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char:FindFirstChildOfClass("Humanoid")
	return char, hrp, hum
end

local function hasToolNamed(p: Player, toolName: string): boolean
	local bp = p:FindFirstChildOfClass("Backpack")
	if bp and bp:FindFirstChild(toolName) then
		return true
	end
	local char = p.Character
	if char and char:FindFirstChild(toolName) then
		return true
	end
	return false
end

local function sheriffAlive(): boolean
	for _, p in Players:GetPlayers() do
		local r = p:GetAttribute("Role")
		if r == "Sheriff" then
			local char = p.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then
				return true
			end
		end
	end
	return false
end

function MM2.GetRole(p: Player): RoleInfo
	if hasToolNamed(p, "Knife") then
		return { role = "MURDERER", color = ROLE_COLORS.Murderer }
	end
	if hasToolNamed(p, "Gun") then
		local attr = p:GetAttribute("Role")
		if attr == "Hero" or (attr ~= "Sheriff" and not sheriffAlive()) then
			return { role = "HERO", color = ROLE_COLORS.Hero }
		end
		return { role = "SHERIFF", color = ROLE_COLORS.Sheriff }
	end

	local roleAttr = p:GetAttribute("Role")
	if roleAttr == "Murderer" then
		return { role = "MURDERER", color = ROLE_COLORS.Murderer }
	elseif roleAttr == "Sheriff" then
		return { role = "SHERIFF", color = ROLE_COLORS.Sheriff }
	elseif roleAttr == "Hero" then
		return { role = "HERO", color = ROLE_COLORS.Hero }
	end

	return { role = "INNOCENT", color = ROLE_COLORS.Innocent }
end

function MM2.ShouldRender(info: RoleInfo): boolean
	if not Config.MM2_ESP_Enabled then
		return false
	end
	if info.role == "MURDERER" then
		return Config.MM2_ShowMurderer
	elseif info.role == "SHERIFF" or info.role == "HERO" then
		return Config.MM2_ShowSheriff
	else
		return Config.MM2_ShowInnocent
	end
end

function MM2.FindGunDrop(): BasePart?
	for _, inst in workspace:GetDescendants() do
		if inst.Name == "GunDrop" then
			if inst:IsA("BasePart") then
				return inst
			elseif inst:IsA("Model") then
				return inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart")
			end
		end
	end
	return nil
end

local function isPartVisible(targetPart: BasePart, targetChar: Model): boolean
	if not Config.MM2_Aim_WallCheck then
		return true
	end
	local origin = camera.CFrame.Position
	local dir = targetPart.Position - origin
	local params = RaycastParams.new()
	local ignore: { Instance } = { targetChar }
	if player.Character then
		table.insert(ignore, player.Character)
	end
	params.FilterDescendantsInstances = ignore
	params.FilterType = Enum.RaycastFilterType.Exclude
	local hit = workspace:Raycast(origin, dir, params)
	return hit == nil
end

local function getAimTarget(): BasePart?
	local myRole = MM2.GetRole(player).role
	local mousePos = UserInputService:GetMouseLocation()
	local bestPart: BasePart? = nil
	local bestDist = Config.MM2_Aim_FOV

	for _, p in Players:GetPlayers() do
		if p == player then continue end
		local char = p.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not char or not hum or hum.Health <= 0 then continue end

		local info = MM2.GetRole(p)
		local isEnemy = false
		if myRole == "SHERIFF" or myRole == "HERO" then
			isEnemy = (info.role == "MURDERER")
		elseif myRole == "MURDERER" then
			isEnemy = (info.role == "SHERIFF" or info.role == "HERO" or info.role == "INNOCENT")
		else
			isEnemy = (info.role == "MURDERER")
		end

		if not isEnemy then continue end

		local aimPart = (char:FindFirstChild(Config.MM2_Aim_Part) or char:FindFirstChild("HumanoidRootPart")) :: BasePart?
		if not aimPart then continue end

		local screenPos, onScreen = camera:WorldToViewportPoint(aimPart.Position)
		if not onScreen or screenPos.Z <= 0 then continue end

		local dist2D = (Vector2.new(screenPos.X, screenPos.Y) - mousePos).Magnitude
		if dist2D <= bestDist and isPartVisible(aimPart, char) then
			bestDist = dist2D
			bestPart = aimPart
		end
	end

	return bestPart
end

local function collectCoins(): { BasePart }
	local coins: { BasePart } = {}
	for _, inst in workspace:GetDescendants() do
		if inst.Name == "Coin_Server" and inst:IsA("BasePart") then
			if inst.Transparency < 1 and inst:FindFirstChild("TouchInterest") then
				table.insert(coins, inst)
			end
		end
	end
	return coins
end

function MM2.GrabGunOnce(): boolean
	local _, hrp, hum = getMyParts()
	if not hrp or not hum or hum.Health <= 0 then return false end
	if hasToolNamed(player, "Gun") or hasToolNamed(player, "Knife") then return false end

	local drop = MM2.FindGunDrop()
	if not drop then return false end

	local savedCF = hrp.CFrame
	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.CFrame = drop.CFrame + Vector3.new(0, 1.5, 0)
	task.delay(0.14, function()
		if hrp and hrp.Parent then
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.CFrame = savedCF
		end
	end)
	return true
end

function MM2.Init(parentGui: ScreenGui)
	if mainConn then mainConn:Disconnect() end
	if fovCircle then fovCircle:Destroy() end

	local circle = Instance.new("Frame")
	circle.Name = "MM2_FOV_Circle"
	circle.AnchorPoint = Vector2.new(0.5, 0.5)
	circle.BackgroundTransparency = 1
	circle.Visible = false
	circle.ZIndex = 15
	circle.Parent = parentGui
	Instance.new("UICorner", circle).CornerRadius = UDim.new(1, 0)

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1.3
	stroke.Color = Color3.fromRGB(255, 70, 85)
	stroke.Transparency = 0.25
	stroke.Parent = circle

	fovCircle = circle
	fovStroke = stroke

	mainConn = RunService.RenderStepped:Connect(function(dt)
		-- 1. Отрисовка круга FOV
		if fovCircle and fovStroke then
			if Config.MM2_Aim_Enabled and Config.MM2_Aim_ShowFOV then
				local mPos = UserInputService:GetMouseLocation()
				local d = Config.MM2_Aim_FOV * 2
				fovCircle.Position = UDim2.fromOffset(mPos.X, mPos.Y)
				fovCircle.Size = UDim2.fromOffset(d, d)
				fovStroke.Color = Config.GetAccentColor()
				fovCircle.Visible = true
			else
				fovCircle.Visible = false
			end
		end

		-- 2. Aimbot
		if Config.MM2_Aim_Enabled then
			local activeHold = not Config.MM2_Aim_HoldRMB or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
			if activeHold then
				local targetPart = getAimTarget()
				if targetPart then
					local lead = targetPart.AssemblyLinearVelocity * (Config.MM2_Aim_Predict / 100)
					local aimPos = targetPart.Position + lead
					local goalCF = CFrame.lookAt(camera.CFrame.Position, aimPos)
					local alpha = math.clamp((101 - Config.MM2_Aim_Smooth) * 0.01 * (dt * 60), 0.05, 1)
					camera.CFrame = camera.CFrame:Lerp(goalCF, alpha)
				end
			end
		end

		-- 3. Auto Grab Gun (автоподбор упавшего пистолета)
		if Config.MM2_AutoGun and (tick() - lastGrabTick) > 0.75 then
			if MM2.GrabGunOnce() then
				lastGrabTick = tick()
			end
		end

		-- 4. Coin Farm (плавный полёт к монетам по карте)
		if Config.MM2_CoinFarm and not Config.Fly_Enabled then
			local _, hrp, hum = getMyParts()
			if hrp and hum and hum.Health > 0 then
				local coins = collectCoins()
				if #coins > 0 then
					if farmIndex > #coins then farmIndex = 1 end
					local targetCoin = coins[farmIndex]
					if targetCoin and targetCoin.Parent then
						local toCoin = targetCoin.Position - hrp.Position
						local dist = toCoin.Magnitude
						if dist < 3.2 then
							farmIndex += 1
						else
							hrp.AssemblyLinearVelocity = Vector3.zero
							local step = math.min(dist, Config.MM2_FarmSpeed * dt)
							hrp.CFrame = CFrame.new(hrp.Position + toCoin.Unit * step) * hrp.CFrame.Rotation
						end
					else
						farmIndex += 1
					end
				end
			end
		end
	end)
end

return MM2
