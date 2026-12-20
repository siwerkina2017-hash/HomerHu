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

local renderConn: RBXScriptConnection? = nil
local farmConn: RBXScriptConnection? = nil
local noclipConn: RBXScriptConnection? = nil
local descAddConn: RBXScriptConnection? = nil
local descRemConn: RBXScriptConnection? = nil

local fovCircle: Frame? = nil
local fovStroke: UIStroke? = nil

local cachedGunDrop: BasePart? = nil
local activeCoinContainer: Instance? = nil
local savedFarmCollide: { [BasePart]: boolean } = {}
local wasFarming = false

local roleCache: { [Player]: RoleInfo } = {}
local lastRoleUpdate = 0.0
local lastGrabTick = 0.0
local visitedCoins: { [BasePart]: number } = {}

local function getMyParts(): (Model?, BasePart?, Humanoid?)
	local char = player.Character
	if not char then return nil, nil, nil end
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char:FindFirstChildOfClass("Humanoid")
	return char, hrp, hum
end

local function isCoinPart(inst: Instance): boolean
	if not inst:IsA("BasePart") then return false end
	return inst.Name == "Coin_Server" or inst.Name == "Coin" or inst:FindFirstChild("TouchInterest") ~= nil
end

local function findCoinContainer(): Instance?
	if activeCoinContainer and activeCoinContainer.Parent then
		return activeCoinContainer
	end
	activeCoinContainer = nil
	-- Поиск контейнера монет в загруженной карте (обычно workspace.<MapName>.CoinContainer)
	for _, obj in workspace:GetChildren() do
		if obj:IsA("Model") or obj:IsA("Folder") then
			if obj.Name == "CoinContainer" then
				activeCoinContainer = obj
				return obj
			end
			local cc = obj:FindFirstChild("CoinContainer", true)
			if cc then
				activeCoinContainer = cc
				return cc
			end
		end
	end
	return nil
end

local function registerInstance(inst: Instance)
	if inst.Name == "GunDrop" then
		if inst:IsA("BasePart") then
			cachedGunDrop = inst
		elseif inst:IsA("Model") then
			cachedGunDrop = inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart")
		end
	elseif inst.Name == "CoinContainer" then
		activeCoinContainer = inst
	end
end

local function unregisterInstance(inst: Instance)
	if inst == cachedGunDrop or (cachedGunDrop and inst:IsAncestorOf(cachedGunDrop)) then
		cachedGunDrop = nil
	elseif inst == activeCoinContainer then
		activeCoinContainer = nil
		table.clear(visitedCoins)
	end
end

local function restoreFarmState()
	for part, orig in savedFarmCollide do
		if part and part.Parent then
			part.CanCollide = orig
		end
	end
	table.clear(savedFarmCollide)

	local _, hrp, hum = getMyParts()
	if hrp then
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.AssemblyAngularVelocity = Vector3.zero
	end
	if hum and not Config.Fly_Enabled then
		hum.PlatformStand = false
		hum.AutoRotate = true
		hum:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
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

local function refreshAllRoles()
	local hasAliveSheriff = false
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("Role") == "Sheriff" then
			local char = p.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then
				hasAliveSheriff = true
				break
			end
		end
	end

	for _, p in Players:GetPlayers() do
		if hasToolNamed(p, "Knife") then
			roleCache[p] = { role = "MURDERER", color = ROLE_COLORS.Murderer }
		elseif hasToolNamed(p, "Gun") then
			local attr = p:GetAttribute("Role")
			if attr == "Hero" or (attr ~= "Sheriff" and not hasAliveSheriff) then
				roleCache[p] = { role = "HERO", color = ROLE_COLORS.Hero }
			else
				roleCache[p] = { role = "SHERIFF", color = ROLE_COLORS.Sheriff }
			end
		else
			local roleAttr = p:GetAttribute("Role")
			if roleAttr == "Murderer" then
				roleCache[p] = { role = "MURDERER", color = ROLE_COLORS.Murderer }
			elseif roleAttr == "Sheriff" then
				roleCache[p] = { role = "SHERIFF", color = ROLE_COLORS.Sheriff }
			elseif roleAttr == "Hero" then
				roleCache[p] = { role = "HERO", color = ROLE_COLORS.Hero }
			else
				roleCache[p] = { role = "INNOCENT", color = ROLE_COLORS.Innocent }
			end
		end
	end
end

function MM2.GetRole(p: Player): RoleInfo
	local now = tick()
	if (now - lastRoleUpdate) >= 0.35 then
		lastRoleUpdate = now
		refreshAllRoles()
	end
	return roleCache[p] or { role = "INNOCENT", color = ROLE_COLORS.Innocent }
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
	if cachedGunDrop and cachedGunDrop.Parent then
		return cachedGunDrop
	end
	cachedGunDrop = nil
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
	return workspace:Raycast(origin, dir, params) == nil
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

		local dx = screenPos.X - mousePos.X
		local dy = screenPos.Y - mousePos.Y
		local dist2D = math.sqrt(dx * dx + dy * dy)
		if dist2D <= bestDist and isPartVisible(aimPart, char) then
			bestDist = dist2D
			bestPart = aimPart
		end
	end

	return bestPart
end

local function getNearestCoin(origin: Vector3): BasePart?
	local cc = findCoinContainer()
	if not cc then return nil end

	local now = tick()
	local bestCoin: BasePart? = nil
	local bestDist = math.huge

	for _, item in cc:GetChildren() do
		local coinPart: BasePart? = nil
		if isCoinPart(item) then
			coinPart = item :: BasePart
		elseif item:IsA("Model") then
			coinPart = item.PrimaryPart or item:FindFirstChildWhichIsA("BasePart")
		end

		if coinPart and coinPart.Parent and coinPart.Transparency < 0.9 then
			local skipUntil = visitedCoins[coinPart]
			if not skipUntil or now >= skipUntil then
				local d = (coinPart.Position - origin).Magnitude
				if d < bestDist then
					bestDist = d
					bestCoin = coinPart
				end
			end
		end
	end

	return bestCoin
end

local function touchCoin(hrp: BasePart, coin: BasePart)
	local fireTouch = firetouchinterest :: ((BasePart, BasePart, number) -> ())?
	if fireTouch then
		pcall(fireTouch, hrp, coin, 0)
		pcall(fireTouch, hrp, coin, 1)
	end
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
	touchCoin(hrp, drop)
	task.delay(0.15, function()
		if hrp and hrp.Parent then
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.CFrame = savedCF
		end
	end)
	return true
end

function MM2.Init(parentGui: ScreenGui)
	if renderConn then renderConn:Disconnect() end
	if farmConn then farmConn:Disconnect() end
	if noclipConn then noclipConn:Disconnect() end
	if descAddConn then descAddConn:Disconnect() end
	if descRemConn then descRemConn:Disconnect() end
	if fovCircle then fovCircle:Destroy() end

	cachedGunDrop = nil
	activeCoinContainer = nil
	table.clear(visitedCoins)

	findCoinContainer()
	for _, obj in workspace:GetChildren() do
		if obj.Name == "GunDrop" then
			registerInstance(obj)
		end
	end

	descAddConn = workspace.DescendantAdded:Connect(registerInstance)
	descRemConn = workspace.DescendantRemoving:Connect(unregisterInstance)
	refreshAllRoles()

	Players.PlayerRemoving:Connect(function(p)
		roleCache[p] = nil
	end)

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
    -- 1. Рендер-цикл: FOV + Aimbot
    renderConn = RunService.RenderStepped:Connect(function(dt)
    if fovCircle and fovStroke then
    if Config.MM2_Aim_Enabled and Config.MM2_Aim_ShowFOV then
    local mPos = UserInputService:GetMouseLocation()
    local d = Config.MM2_Aim_FOV * 2
    fovCircle.Position = UDim2.fromOffset(mPos.X, mPos.Y)
    fovCircle.Size = UDim2.fromOffset(d, d)
    fovStroke.Color = Config.GetAccentColor()
    if not fovCircle.Visible then fovCircle.Visible = true end
    elseif fovCircle.Visible then
    fovCircle.Visible = false
    end
    end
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
    end)
    -- 2. NoClip во время фарма монет (чтобы не застревать в стенах и полах)
    noclipConn = RunService.Stepped:Connect(function()
    if not Config.MM2_CoinFarm or Config.Fly_Enabled then return end
    local char = player.Character
    if not char then return end
    for _, inst in char:GetDescendants() do
    if inst:IsA("BasePart") and inst.CanCollide then
    if savedFarmCollide[inst] == nil then
    savedFarmCollide[inst] = true
    end
    inst.CanCollide = false
    end
    end
    end)
    -- 3. Цикл Coin Farm и Auto Grab Gun
    farmConn = RunService.Heartbeat:Connect(function(dt)
    local now = tick()
    -- Auto Grab Gun
    if Config.MM2_AutoGun and cachedGunDrop and (now - lastGrabTick) > 0.85 then
    if MM2.GrabGunOnce() then
    lastGrabTick = now
    end
    end
    -- Coin Farm
    if Config.MM2_CoinFarm and not Config.Fly_Enabled then
    local _, hrp, hum = getMyParts()
    if not hrp or not hum or hum.Health <= 0 then
    if wasFarming then
    wasFarming = false
    restoreFarmState()
    end
    return
    end
    wasFarming = true
    hum.PlatformStand = true
    hum.AutoRotate = false
    hrp.AssemblyLinearVelocity = Vector3.zero
    hrp.AssemblyAngularVelocity = Vector3.zero
    local coin = getNearestCoin(hrp.Position)
    if coin then
    local delta = coin.Position - hrp.Position
    local dist = delta.Magnitude
    local step = Config.MM2_FarmSpeed * dt
    if dist <= math.max(step, 2.2) then
    hrp.CFrame = CFrame.new(coin.Position) * hrp.CFrame.Rotation
    touchCoin(hrp, coin)
    visitedCoins[coin] = now + 1.2
    else
    local nextPos = hrp.Position + delta.Unit * step
    hrp.CFrame = CFrame.lookAt(nextPos, nextPos + Vector3.new(delta.X, 0, delta.Z).Unit)
    end
    end
    elseif wasFarming then
    wasFarming = false
    restoreFarmState()
    end
    end)
    end
    return MM2