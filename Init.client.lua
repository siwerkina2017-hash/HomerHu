--!strict
local Players          = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local folder = script.Parent

local Config  = require(folder:WaitForChild("Config"))
local UI      = require(folder:WaitForChild("UI"))
local Flight  = require(folder:WaitForChild("Flight"))
local Visuals = require(folder:WaitForChild("Visuals"))
require(folder:WaitForChild("MM2"))

local app = UI.Build()
Visuals.Init(app.gui)

app.AddSection(58, "FEATURES")
local pageMovement = app.AddTab("Movement", "Movement", 78)
local pageVisuals  = app.AddTab("Visuals",  "Visuals",  114)
local pageMM2      = app.AddTab("MM2",      "MM2",      150)

-- Movement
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

-- Visuals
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

-- MM2
local boxMM2 = app.AddGroupBox(pageMM2, "MM2 Role ESP", 1, 0, 136)
local syncMM2UI = app.AddToggle(
	boxMM2, 38, "Enable Role ESP", Config.MM2_ESP_Enabled,
	function(v) Config.MM2_ESP_Enabled = v end,
	function() return Config.MM2_ESP_Bind end,
	function(k) Config.MM2_ESP_Bind = k end,
	"MM2 ESP"
)
app.AddToggle(boxMM2, 70, "Chams Highlight", Config.MM2_Highlight, function(v)
	Config.MM2_Highlight = v
end, nil, nil, nil)
app.AddToggle(boxMM2, 102, "Show Innocents", Config.MM2_ShowInnocent, function(v)
	Config.MM2_ShowInnocent = v
end, nil, nil, nil)

local boxLegend = app.AddGroupBox(pageMM2, "Role Legend", 2, 0, 136)
local legendItems = {
	{ text = "Murderer — Red (Knife)",     col = Color3.fromRGB(255, 55, 70),  y = 40 },
	{ text = "Sheriff — Blue (Gun)",       col = Color3.fromRGB(45, 145, 255), y = 64 },
	{ text = "Hero — Gold (Picked Gun)",   col = Color3.fromRGB(255, 200, 45), y = 88 },
	{ text = "Innocent — Green",           col = Color3.fromRGB(65, 225, 115), y = 112 },
}
for _, item in ipairs(legendItems) do
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -20, 0, 18)
	lbl.Position = UDim2.new(0, 12, 0, item.y)
	lbl.BackgroundTransparency = 1
	lbl.Text = item.text
	lbl.TextColor3 = item.col
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 11
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = boxLegend
end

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
		syncMM2UI(Config.MM2_ESP_Enabled)
	end
end)
