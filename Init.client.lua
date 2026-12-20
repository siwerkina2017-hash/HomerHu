--!strict
local Players          = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local folder = script.Parent

local Config  = require(folder:WaitForChild("Config"))
local UI      = require(folder:WaitForChild("UI"))
local Flight  = require(folder:WaitForChild("Flight"))
local MM2     = require(folder:WaitForChild("MM2"))
local Visuals = require(folder:WaitForChild("Visuals"))

local app = UI.Build()
Visuals.Init(app.gui)
MM2.Init(app.gui)

app.AddSection(58, "FEATURES")
local pageMovement = app.AddTab("Movement", "Movement", 78)
local pageVisuals  = app.AddTab("Visuals",  "Visuals",  114)
local pageMM2      = app.AddTab("MM2",      "MM2",      150)

-- ============================================================================
-- MOVEMENT
-- ============================================================================
local boxFly = app.AddGroupBox(pageMovement, "Flight Controller", 1, 0, 124)
Flight.BindUI(app.AddToggle(
	boxFly, 38, "Enable Flight", false,
	function(v) Flight.SetEnabled(v) end,
	function() return Config.Fly_Bind end,
	function(k) Config.Fly_Bind = k end,
	"Flight"
))
app.AddSlider(boxFly, 74, "Flight Speed", Config.MinSpeed, Config.MaxSpeed, Config.Speed, function(v)
	Config.Speed = v
end)

-- ============================================================================
-- VISUALS
-- ============================================================================
local boxEsp = app.AddGroupBox(pageVisuals, "Player ESP", 1, 0, 196)
local syncEspUI = app.AddToggle(
	boxEsp, 38, "Enable ESP", Config.ESP_Enabled,
	function(v) Config.ESP_Enabled = v end,
	function() return Config.ESP_Bind end,
	function(k) Config.ESP_Bind = k end,
	"ESP"
)
app.AddToggle(boxEsp, 70, "2D Bounding Box", Config.ESP_Box, function(v) Config.ESP_Box = v end, nil, nil, nil)
app.AddToggle(boxEsp, 102, "Skeleton Overlay", Config.ESP_Skeleton, function(v) Config.ESP_Skeleton = v end, nil, nil, nil)
app.AddToggle(boxEsp, 134, "Health Bar", Config.ESP_Health, function(v) Config.ESP_Health = v end, nil, nil, nil)
app.AddToggle(boxEsp, 164, "Name & Distance", Config.ESP_Names, function(v) Config.ESP_Names = v end, nil, nil, nil)

local boxEspStyle = app.AddGroupBox(pageVisuals, "Appearance & Range", 2, 0, 130)
app.AddSlider(boxEspStyle, 38, "Render Distance", Config.ESP_MinDist, Config.ESP_MaxCap, Config.ESP_MaxDist, function(v)
	Config.ESP_MaxDist = v
end)

local colorLbl = Instance.new("TextLabel")
colorLbl.Size = UDim2.new(0, 80, 0, 22)
colorLbl.Position = UDim2.new(0, 10, 0, 90)
colorLbl.BackgroundTransparency = 1
colorLbl.Text = "Accent Color"
colorLbl.TextColor3 = Color3.fromRGB(122, 136, 160)
colorLbl.Font = Enum.Font.GothamMedium
colorLbl.TextSize = 12
colorLbl.TextXAlignment = Enum.TextXAlignment.Left
colorLbl.Parent = boxEspStyle

local swatchRings: { UIStroke } = {}
for i, preset in ipairs(Config.COLOR_PRESETS) do
	local sw = Instance.new("TextButton")
	sw.Size = UDim2.new(0, 16, 0, 16)
	sw.Position = UDim2.new(1, -10 - (#Config.COLOR_PRESETS - i + 1) * 20, 0, 93)
	sw.BackgroundColor3 = preset.Color
	sw.Text = ""
	sw.AutoButtonColor = false
	sw.Parent = boxEspStyle
	Instance.new("UICorner", sw).CornerRadius = UDim.new(1, 0)

	local st = Instance.new("UIStroke")
	st.Color = Color3.new(1, 1, 1)
	st.Thickness = (i == Config.ColorIndex) and 1.8 or 0
	st.Parent = sw
	swatchRings[i] = st

	sw.MouseButton1Click:Connect(function()
		Config.ColorIndex = i
		for idx, ring in ipairs(swatchRings) do
			ring.Thickness = (idx == i) and 1.8 or 0
		end
	end)
end

-- ============================================================================
-- MM2 (Колонка 1: Углублённый ESP | Колонка 2: Aimbot + Auto Farm / Gun Grab)
-- ============================================================================
local boxMM2Esp = app.AddGroupBox(pageMM2, "MM2 Role & Gun ESP", 1, 0, 326)
local syncMM2EspUI = app.AddToggle(
	boxMM2Esp, 36, "Enable MM2 ESP", Config.MM2_ESP_Enabled,
	function(v) Config.MM2_ESP_Enabled = v end,
	function() return Config.MM2_ESP_Bind end,
	function(k) Config.MM2_ESP_Bind = k end,
	"MM2 ESP"
)
app.AddToggle(boxMM2Esp, 66, "Show Murderer", Config.MM2_ShowMurderer, function(v) Config.MM2_ShowMurderer = v end, nil, nil, nil)
app.AddToggle(boxMM2Esp, 96, "Show Sheriff / Hero", Config.MM2_ShowSheriff, function(v) Config.MM2_ShowSheriff = v end, nil, nil, nil)
app.AddToggle(boxMM2Esp, 126, "Show Innocents", Config.MM2_ShowInnocent, function(v) Config.MM2_ShowInnocent = v end, nil, nil, nil)
app.AddToggle(boxMM2Esp, 156, "Chams Highlight", Config.MM2_Highlight, function(v) Config.MM2_Highlight = v end, nil, nil, nil)
app.AddToggle(boxMM2Esp, 186, "Role 2D Box", Config.MM2_RoleBox, function(v) Config.MM2_RoleBox = v end, nil, nil, nil)
app.AddToggle(boxMM2Esp, 216, "Role Tracers", Config.MM2_Tracers, function(v) Config.MM2_Tracers = v end, nil, nil, nil)
app.AddToggle(boxMM2Esp, 246, "GunDrop ESP", Config.MM2_GunDrop_ESP, function(v) Config.MM2_GunDrop_ESP = v end, nil, nil, nil)
app.AddSlider(boxMM2Esp, 280, "Chams Transparency", 0, 95, Config.MM2_ChamsAlpha, function(v)
	Config.MM2_ChamsAlpha = v
end)

local boxMM2Aim = app.AddGroupBox(pageMM2, "MM2 Aimbot (RMB)", 2, 0, 184)
local syncMM2AimUI = app.AddToggle(
	boxMM2Aim, 36, "Enable Aimbot", Config.MM2_Aim_Enabled,
	function(v) Config.MM2_Aim_Enabled = v end,
	function() return Config.MM2_Aim_Bind end,
	function(k) Config.MM2_Aim_Bind = k end,
	"MM2 Aim"
)
app.AddToggle(boxMM2Aim, 66, "Draw FOV Circle", Config.MM2_Aim_ShowFOV, function(v) Config.MM2_Aim_ShowFOV = v end, nil, nil, nil)
app.AddToggle(boxMM2Aim, 96, "Wall Check", Config.MM2_Aim_WallCheck, function(v) Config.MM2_Aim_WallCheck = v end, nil, nil, nil)
app.AddSlider(boxMM2Aim, 132, "Aim FOV Radius", 40, 450, Config.MM2_Aim_FOV, function(v)
	Config.MM2_Aim_FOV = v
end)

local boxMM2Auto = app.AddGroupBox(pageMM2, "Gun Grab & Coin Farm", 2, 192, 134)
local syncAutoGunUI = app.AddToggle(
	boxMM2Auto, 36, "Auto Grab Gun", Config.MM2_AutoGun,
	function(v) Config.MM2_AutoGun = v end,
	function() return Config.MM2_AutoGun_Bind end,
	function(k) Config.MM2_AutoGun_Bind = k end,
	"Grab Gun"
)
local syncCoinFarmUI = app.AddToggle(
	boxMM2Auto, 66, "Auto Coin Farm", Config.MM2_CoinFarm,
	function(v) Config.MM2_CoinFarm = v end,
	function() return Config.MM2_CoinFarm_Bind end,
	function(k) Config.MM2_CoinFarm_Bind = k end,
	"Coin Farm"
)
app.AddSlider(boxMM2Auto, 96, "Farm Speed", 16, 65, Config.MM2_FarmSpeed, function(v)
	Config.MM2_FarmSpeed = v
end)

-- Сброс при респавне
player.CharacterAdded:Connect(function()
	Flight.SetEnabled(false)
end)

-- Горячие клавиши и перехват биндов
UserInputService.InputBegan:Connect(function(inp, gpe)
	if UI.ListeningBindCallback and inp.UserInputType == Enum.UserInputType.Keyboard then
		local cb = UI.ListeningBindCallback
		UI.ListeningBindCallback = nil
		if inp.KeyCode == Enum.KeyCode.Escape or inp.KeyCode == Enum.KeyCode.Backspace or inp.KeyCode == Enum.KeyCode.Delete then
			cb(nil)
		else
			cb(inp.KeyCode)
		end
		return
	end

	if gpe then return end

	if inp.KeyCode == Config.MenuKey then
		app.ToggleMenu()
	elseif Config.Fly_Bind and inp.KeyCode == Config.Fly_Bind then
		Flight.SetEnabled(not Config.Fly_Enabled)
	elseif Config.ESP_Bind and inp.KeyCode == Config.ESP_Bind then
		Config.ESP_Enabled = not Config.ESP_Enabled
		syncEspUI(Config.ESP_Enabled)
	elseif Config.MM2_ESP_Bind and inp.KeyCode == Config.MM2_ESP_Bind then
		Config.MM2_ESP_Enabled = not Config.MM2_ESP_Enabled
		syncMM2EspUI(Config.MM2_ESP_Enabled)
	elseif Config.MM2_Aim_Bind and inp.KeyCode == Config.MM2_Aim_Bind then
		Config.MM2_Aim_Enabled = not Config.MM2_Aim_Enabled
		syncMM2AimUI(Config.MM2_Aim_Enabled)
	elseif Config.MM2_AutoGun_Bind and inp.KeyCode == Config.MM2_AutoGun_Bind then
		Config.MM2_AutoGun = not Config.MM2_AutoGun
		syncAutoGunUI(Config.MM2_AutoGun)
	elseif Config.MM2_CoinFarm_Bind and inp.KeyCode == Config.MM2_CoinFarm_Bind then
		Config.MM2_CoinFarm = not Config.MM2_CoinFarm
		syncCoinFarmUI(Config.MM2_CoinFarm)
	end
end)