--!strict
local Players          = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local folder = script.Parent

local Config  = require(folder:WaitForChild("Config"))
local UI      = require(folder:WaitForChild("UI"))
local Flight  = require(folder:WaitForChild("Flight"))
local Visuals = require(folder:WaitForChild("Visuals"))
local Fling   = require(folder:WaitForChild("Fling"))

local app = UI.Build()
Visuals.Init(app.gui)

app.AddSection(58, "FEATURES")
local pageMovement = app.AddTab("Movement", "Movement", 78)
local pageVisuals  = app.AddTab("Visuals",  "Visuals",  114)
local pageCombat   = app.AddTab("Combat",   "Combat",   150)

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

-- Combat (Fling + Anti-Shake + Target Lock)
local boxFling = app.AddGroupBox(pageCombat, "Touch Fling", 1, 0, 188)
Fling.BindUI(app.AddToggle(
	boxFling, 38, "Enable Fling", false,
	function(v) Fling.SetEnabled(v) end,
	function() return Config.Fling_Bind end,
	function(k) Config.Fling_Bind = k end,
	"Fling"
))
app.AddToggle(boxFling, 70, "Full NoClip", Config.Fling_NoClip, function(v)
	Config.Fling_NoClip = v
	if not v then Fling.Cleanup() end
end, nil, nil, nil)
app.AddToggle(boxFling, 102, "Anti-Shake Cam", Config.Fling_AntiShake, function(v)
	Config.Fling_AntiShake = v
end, nil, nil, nil)
app.AddSlider(boxFling, 138, "Fling Power", Config.Fling_Min, Config.Fling_Max, Config.Fling_Power, function(v)
	Config.Fling_Power = v
end)

local boxTarget = app.AddGroupBox(pageCombat, "Target Lock", 2, 0, 112)
app.AddToggle(boxTarget, 38, "Lock To Target", Config.Fling_Lock, function(v)
	Config.Fling_Lock = v
	if v and not Config.Fling_Target then
		Fling.CycleTarget()
	end
end, nil, nil, nil)

local targetBtn = Instance.new("TextButton")
targetBtn.Size = UDim2.new(1, -20, 0, 28)
targetBtn.Position = UDim2.new(0, 10, 0, 72)
targetBtn.BackgroundColor3 = Color3.fromRGB(22, 30, 46)
targetBtn.Text = "Target: None (Click)"
targetBtn.TextColor3 = Color3.fromRGB(232, 238, 248)
targetBtn.Font = Enum.Font.GothamBold
targetBtn.TextSize = 11
targetBtn.Parent = boxTarget
Instance.new("UICorner", targetBtn).CornerRadius = UDim.new(0, 5)
Instance.new("UIStroke", targetBtn).Color = Color3.fromRGB(28, 39, 58)

Fling.BindTargetLabel(function(name: string)
	targetBtn.Text = "Target: " .. name
end)

targetBtn.MouseButton1Click:Connect(function()
	Fling.CycleTarget()
end)

-- Сброс при респавне
player.CharacterAdded:Connect(function()
	Flight.SetEnabled(false)
	Fling.SetEnabled(false)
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
	elseif Config.Fling_Bind and inp.KeyCode == Config.Fling_Bind then
		Fling.SetEnabled(not Config.Fling_Enabled)
	end
end)
