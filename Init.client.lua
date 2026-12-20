--!strict
local Players          = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local folder = script.Parent

local Config  = require(folder:WaitForChild("Config"))
local UI      = require(folder:WaitForChild("UI"))
local Flight  = require(folder:WaitForChild("Flight"))
local Visuals = require(folder:WaitForChild("Visuals"))
local Grab    = require(folder:WaitForChild("Grab"))

local app = UI.Build()
Visuals.Init(app.gui)

app.AddSection(58, "FEATURES")
local pageMovement = app.AddTab("Movement", "Movement", 78)
local pageVisuals  = app.AddTab("Visuals",  "Visuals",  114)

-- Movement: Flight (Колонка 1)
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

-- Movement: Player Grab (Колонка 2)
local boxGrab = app.AddGroupBox(pageMovement, "Player Grab", 2, 0, 196)
Grab.BindUI(app.AddToggle(
	boxGrab, 38, "Grab Nearest", false,
	function(v) Grab.SetEnabled(v) end,
	function() return Config.Grab_Bind end,
	function(k) Config.Grab_Bind = k end,
	"Grab"
))
app.AddSlider(boxGrab, 74, "Hold Distance", Config.Grab_MinDist, Config.Grab_MaxDist, Config.Grab_Dist, function(v)
	Config.Grab_Dist = v
end)
app.AddSlider(boxGrab, 118, "Throw Power", 0, 250, Config.Grab_Throw, function(v)
	Config.Grab_Throw = v
end)

local grabStatus = Instance.new("TextLabel")
grabStatus.Size = UDim2.new(1, -20, 0, 20)
grabStatus.Position = UDim2.new(0, 10, 0, 166)
grabStatus.BackgroundTransparency = 1
grabStatus.Text = "Target: None"
grabStatus.TextColor3 = Color3.fromRGB(122, 136, 160)
grabStatus.Font = Enum.Font.GothamBold
grabStatus.TextSize = 11
grabStatus.TextXAlignment = Enum.TextXAlignment.Left
grabStatus.Parent = boxGrab

Grab.BindStatus(function(text: string)
	grabStatus.Text = text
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

-- Сброс при респавне
player.CharacterAdded:Connect(function()
	Flight.SetEnabled(false)
	Grab.SetEnabled(false)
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
	elseif Config.Grab_Bind and inp.KeyCode == Config.Grab_Bind then
		Grab.SetEnabled(not Config.Grab_Enabled)
	elseif Config.ESP_Bind and inp.KeyCode == Config.ESP_Bind then
		Config.ESP_Enabled = not Config.ESP_Enabled
		syncEspUI(Config.ESP_Enabled)
	end
end)
