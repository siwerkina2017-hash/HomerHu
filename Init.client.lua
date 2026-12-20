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
app.AddSection(64, "NAVIGATION")
local pageMovement = app.AddTab("Movement", "Movement", 84)
local pageVisuals  = app.AddTab("Visuals",  "Visuals",  122)
local pageMM2      = app.AddTab("MM2",      "MM2",      160)
-- ============================================================================
-- MOVEMENT
-- ============================================================================
local cardFly = app.AddCard(pageMovement.col1, "Flight Controller")
Flight.BindUI(app.AddToggle(
cardFly, "Enable Flight", false,
function(v) Flight.SetEnabled(v) end,
function() return Config.Fly_Bind end,
function(k) Config.Fly_Bind = k end,
"Flight"
))
app.AddSlider(cardFly, "Flight Speed", Config.MinSpeed, Config.MaxSpeed, Config.Speed, function(v)
Config.Speed = v
end)
-- ============================================================================
-- VISUALS
-- ============================================================================
local cardEsp = app.AddCard(pageVisuals.col1, "Player ESP")
local syncEspUI = app.AddToggle(
cardEsp, "Enable ESP", Config.ESP_Enabled,
function(v) Config.ESP_Enabled = v end,
function() return Config.ESP_Bind end,
function(k) Config.ESP_Bind = k end,
"ESP"
)
app.AddToggle(cardEsp, "2D Bounding Box", Config.ESP_Box, function(v) Config.ESP_Box = v end, nil, nil, nil)
app.AddToggle(cardEsp, "Skeleton Overlay", Config.ESP_Skeleton, function(v) Config.ESP_Skeleton = v end, nil, nil, nil)
app.AddToggle(cardEsp, "Health Bar", Config.ESP_Health, function(v) Config.ESP_Health = v end, nil, nil, nil)
app.AddToggle(cardEsp, "Name & Distance", Config.ESP_Names, function(v) Config.ESP_Names = v end, nil, nil, nil)
local cardStyle = app.AddCard(pageVisuals.col2, "Appearance & Theme")
app.AddSlider(cardStyle, "Render Distance", Config.ESP_MinDist, Config.ESP_MaxCap, Config.ESP_MaxDist, function(v)
Config.ESP_MaxDist = v
end)
local themeRow = Instance.new("Frame")
themeRow.Size = UDim2.new(1, 0, 0, 26)
themeRow.BackgroundTransparency = 1
themeRow.Parent = cardStyle
local colorLbl = Instance.new("TextLabel")
colorLbl.Size = UDim2.new(0, 90, 1, 0)
colorLbl.BackgroundTransparency = 1
colorLbl.Text = "Accent Theme"
colorLbl.TextColor3 = Color3.fromRGB(128, 142, 168)
colorLbl.Font = Enum.Font.GothamMedium
colorLbl.TextSize = 12
colorLbl.TextXAlignment = Enum.TextXAlignment.Left
colorLbl.Parent = themeRow
local swatchRings: { UIStroke } = {}
for i, preset in ipairs(Config.COLOR_PRESETS) do
local sw = Instance.new("TextButton")
sw.Size = UDim2.new(0, 18, 0, 18)
sw.Position = UDim2.new(1, -(#Config.COLOR_PRESETS - i + 1) * 23 + 4, 0.5, -9)
sw.BackgroundColor3 = preset.Color
sw.Text = ""
sw.AutoButtonColor = false
sw.Parent = themeRow
Instance.new("UICorner", sw).CornerRadius = UDim.new(1, 0)
local st = Instance.new("UIStroke")
st.Color = Color3.new(1, 1, 1)
st.Thickness = (i == Config.ColorIndex) and 1.8 or 0
st.Parent = sw
swatchRings[i] = st
sw.MouseButton1Click:Connect(function()
Config.ColorIndex = i
app.SetAccent(preset.Color)
for idx, ring in ipairs(swatchRings) do
ring.Thickness = (idx == i) and 1.8 or 0
end
end)
end
-- ============================================================================
-- MM2 (Автоматическая раскладка по двум колонкам со скроллом)
-- ============================================================================
local cardMM2Esp = app.AddCard(pageMM2.col1, "Role & World ESP")
local syncMM2EspUI = app.AddToggle(
cardMM2Esp, "Enable MM2 ESP", Config.MM2_ESP_Enabled,
function(v) Config.MM2_ESP_Enabled = v end,
function() return Config.MM2_ESP_Bind end,
function(k) Config.MM2_ESP_Bind = k end,
"MM2 ESP"
)
app.AddToggle(cardMM2Esp, "Show Murderer", Config.MM2_ShowMurderer, function(v) Config.MM2_ShowMurderer = v end, nil, nil, nil)
app.AddToggle(cardMM2Esp, "Show Sheriff / Hero", Config.MM2_ShowSheriff, function(v) Config.MM2_ShowSheriff = v end, nil, nil, nil)
app.AddToggle(cardMM2Esp, "Show Innocents", Config.MM2_ShowInnocent, function(v) Config.MM2_ShowInnocent = v end, nil, nil, nil)
app.AddToggle(cardMM2Esp, "Chams Highlight", Config.MM2_Highlight, function(v) Config.MM2_Highlight = v end, nil, nil, nil)
app.AddToggle(cardMM2Esp, "Role 2D Box", Config.MM2_RoleBox, function(v) Config.MM2_RoleBox = v end, nil, nil, nil)
app.AddToggle(cardMM2Esp, "GunDrop ESP", Config.MM2_GunDrop_ESP, function(v) Config.MM2_GunDrop_ESP = v end, nil, nil, nil)
app.AddSlider(cardMM2Esp, "Chams Transparency", 0, 95, Config.MM2_ChamsAlpha, function(v)
Config.MM2_ChamsAlpha = v
end)
local cardMM2Tracers = app.AddCard(pageMM2.col1, "Role Tracers")
app.AddToggle(cardMM2Tracers, "Enable Tracers", Config.MM2_Tracers, function(v) Config.MM2_Tracers = v end, nil, nil, nil)
app.AddSelector(cardMM2Tracers, "Tracer Origin", { "Bottom", "Crosshair", "Character" }, Config.MM2_TracerOrigin, function(opt)
Config.MM2_TracerOrigin = opt
end)
local cardMM2Aim = app.AddCard(pageMM2.col2, "Aimbot (Hold RMB)")
local syncMM2AimUI = app.AddToggle(
cardMM2Aim, "Enable Aimbot", Config.MM2_Aim_Enabled,
function(v) Config.MM2_Aim_Enabled = v end,
function() return Config.MM2_Aim_Bind end,
function(k) Config.MM2_Aim_Bind = k end,
"MM2 Aim"
)
app.AddToggle(cardMM2Aim, "Draw FOV Circle", Config.MM2_Aim_ShowFOV, function(v) Config.MM2_Aim_ShowFOV = v end, nil, nil, nil)
app.AddToggle(cardMM2Aim, "Wall Check", Config.MM2_Aim_WallCheck, function(v) Config.MM2_Aim_WallCheck = v end, nil, nil, nil)
app.AddSelector(cardMM2Aim, "Aim Target Bone", { "UpperTorso", "Head" }, Config.MM2_Aim_Part, function(opt)
Config.MM2_Aim_Part = opt
end)
app.AddSlider(cardMM2Aim, "Aim FOV Radius", 40, 450, Config.MM2_Aim_FOV, function(v)
Config.MM2_Aim_FOV = v
end)
app.AddSlider(cardMM2Aim, "Smoothness", 1, 95, Config.MM2_Aim_Smooth, function(v)
Config.MM2_Aim_Smooth = v
end)
local cardMM2Auto = app.AddCard(pageMM2.col2, "Automation")
local syncAutoGunUI = app.AddToggle(
cardMM2Auto, "Auto Grab Gun", Config.MM2_AutoGun,
function(v) Config.MM2_AutoGun = v end,
function() return Config.MM2_AutoGun_Bind end,
function(k) Config.MM2_AutoGun_Bind = k end,
"Grab Gun"
)
local syncCoinFarmUI = app.AddToggle(
cardMM2Auto, "Auto Coin Farm", Config.MM2_CoinFarm,
function(v) Config.MM2_CoinFarm = v end,
function() return Config.MM2_CoinFarm_Bind end,
function(k) Config.MM2_CoinFarm_Bind = k end,
"Coin Farm"
)
app.AddSlider(cardMM2Auto, "Farm Speed", 16, 65, Config.MM2_FarmSpeed, function(v)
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