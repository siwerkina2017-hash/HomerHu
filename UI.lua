--!strict
local Players          = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService     = game:GetService("TweenService")

local player = Players.LocalPlayer
local Config = require(script.Parent:WaitForChild("Config"))

local UI = {}

local BG_WINDOW  = Color3.fromRGB(11, 16, 26)
local BG_SIDEBAR = Color3.fromRGB(8, 12, 20)
local BG_CARD    = Color3.fromRGB(16, 22, 34)
local BG_CONTROL = Color3.fromRGB(22, 30, 46)
local BORDER_COL = Color3.fromRGB(28, 39, 58)
local NL_BLUE    = Color3.fromRGB(24, 148, 255)
local TEXT_MAIN  = Color3.fromRGB(232, 238, 248)
local TEXT_DIM   = Color3.fromRGB(122, 136, 160)
local COL_ON     = Color3.fromRGB(58, 226, 120)
local tweenFast  = TweenInfo.new(0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

UI.ListeningBindCallback = nil :: ((Enum.KeyCode?) -> ())?

function UI.Build()
	local pg = player:WaitForChild("PlayerGui")
	local old = pg:FindFirstChild("HOMERHUB_UI")
	if old then old:Destroy() end

	local gui = Instance.new("ScreenGui")
	gui.Name = "HOMERHUB_UI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Parent = pg

	local modalCatcher = Instance.new("TextButton")
	modalCatcher.Size = UDim2.new(0, 0, 0, 0)
	modalCatcher.BackgroundTransparency = 1
	modalCatcher.Text = ""
	modalCatcher.Modal = true
	modalCatcher.Parent = gui

	-- ========================================================================
	-- ПЛАВАЮЩАЯ ПАНЕЛЬ БИНДОВ (видна поверх игры при наличии биндов)
	-- ========================================================================
	local keyListFrame = Instance.new("Frame")
	keyListFrame.Name = "KeybindList"
	keyListFrame.Size = UDim2.new(0, 196, 0, 32)
	keyListFrame.Position = UDim2.new(0, 16, 0.5, -60)
	keyListFrame.BackgroundColor3 = BG_WINDOW
	keyListFrame.BackgroundTransparency = 0.08
	keyListFrame.BorderSizePixel = 0
	keyListFrame.Visible = false
	keyListFrame.ZIndex = 20
	keyListFrame.Parent = gui
	Instance.new("UICorner", keyListFrame).CornerRadius = UDim.new(0, 7)
	Instance.new("UIStroke", keyListFrame).Color = BORDER_COL

	local klAccent = Instance.new("Frame")
	klAccent.Size = UDim2.new(1, 0, 0, 2)
	klAccent.BackgroundColor3 = NL_BLUE
	klAccent.BorderSizePixel = 0
	klAccent.ZIndex = 21
	klAccent.Parent = keyListFrame
	Instance.new("UICorner", klAccent).CornerRadius = UDim.new(0, 7)

	local klHeader = Instance.new("TextLabel")
	klHeader.Size = UDim2.new(1, -20, 0, 24)
	klHeader.Position = UDim2.new(0, 10, 0, 3)
	klHeader.BackgroundTransparency = 1
	klHeader.Text = "KEYBINDS"
	klHeader.TextColor3 = TEXT_MAIN
	klHeader.Font = Enum.Font.GothamBold
	klHeader.TextSize = 11
	klHeader.TextXAlignment = Enum.TextXAlignment.Left
	klHeader.ZIndex = 21
	klHeader.Parent = keyListFrame

	local klSep = Instance.new("Frame")
	klSep.Size = UDim2.new(1, -16, 0, 1)
	klSep.Position = UDim2.new(0, 8, 0, 27)
	klSep.BackgroundColor3 = BORDER_COL
	klSep.BorderSizePixel = 0
	klSep.ZIndex = 21
	klSep.Parent = keyListFrame

	local klRowsHolder = Instance.new("Frame")
	klRowsHolder.Size = UDim2.new(1, -16, 0, 0)
	klRowsHolder.Position = UDim2.new(0, 8, 0, 31)
	klRowsHolder.BackgroundTransparency = 1
	klRowsHolder.ZIndex = 21
	klRowsHolder.Parent = keyListFrame

	local draggingKL = false
	local dragKLStart = Vector3.zero
	local klStartPos = UDim2.new()
	keyListFrame.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 then
			draggingKL = true
			dragKLStart = inp.Position
			klStartPos = keyListFrame.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(inp)
		if draggingKL and inp.UserInputType == Enum.UserInputType.MouseMovement then
			local delta = inp.Position - dragKLStart
			keyListFrame.Position = UDim2.new(klStartPos.X.Scale, klStartPos.X.Offset + delta.X, klStartPos.Y.Scale, klStartPos.Y.Offset + delta.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 then
			draggingKL = false
		end
	end)

	type KeybindEntry = {
		name: string,
		getBind: () -> Enum.KeyCode?,
		getState: () -> boolean,
		row: Frame,
		keyLbl: TextLabel,
		stateLbl: TextLabel,
	}
	local keybindEntries: { KeybindEntry } = {}

	local function refreshKeyList()
		local visibleCount = 0
		for _, entry in ipairs(keybindEntries) do
			local bind = entry.getBind()
			if bind ~= nil then
				local active = entry.getState()
				entry.row.Visible = true
				entry.row.Position = UDim2.new(0, 0, 0, visibleCount * 22)
				entry.keyLbl.Text = "[" .. bind.Name .. "]"
				entry.stateLbl.Text = active and "ON" or "OFF"
				entry.stateLbl.TextColor3 = active and COL_ON or TEXT_DIM
				entry.stateLbl.BackgroundColor3 = active and Color3.fromRGB(16, 42, 32) or BG_CONTROL
				visibleCount += 1
			else
				entry.row.Visible = false
			end
		end

		if visibleCount > 0 then
			local listH = visibleCount * 22
			klRowsHolder.Size = UDim2.new(1, -16, 0, listH)
			keyListFrame.Size = UDim2.new(0, 196, 0, 35 + listH)
			keyListFrame.Visible = true
		else
			keyListFrame.Visible = false
		end
	end

	-- ========================================================================
	-- ОСНОВНОЕ ОКНО МЕНЮ
	-- ========================================================================
	local window = Instance.new("Frame")
	window.Size = UDim2.new(0, 640, 0, 410)
	window.Position = UDim2.new(0.5, -320, 0.5, -205)
	window.BackgroundColor3 = BG_WINDOW
	window.BorderSizePixel = 0
	window.ClipsDescendants = true
	window.Parent = gui
	Instance.new("UICorner", window).CornerRadius = UDim.new(0, 8)
	Instance.new("UIStroke", window).Color = BORDER_COL

	local winScale = Instance.new("UIScale")
	winScale.Parent = window

	local sidebar = Instance.new("Frame")
	sidebar.Size = UDim2.new(0, 164, 1, 0)
	sidebar.BackgroundColor3 = BG_SIDEBAR
	sidebar.BorderSizePixel = 0
	sidebar.Parent = window

	local sideBorder = Instance.new("Frame")
	sideBorder.Size = UDim2.new(0, 1, 1, 0)
	sideBorder.Position = UDim2.new(1, -1, 0, 0)
	sideBorder.BackgroundColor3 = BORDER_COL
	sideBorder.BorderSizePixel = 0
	sideBorder.Parent = sidebar

	local logo = Instance.new("TextLabel")
	logo.Size = UDim2.new(1, -24, 0, 48)
	logo.Position = UDim2.new(0, 16, 0, 4)
	logo.BackgroundTransparency = 1
	logo.Text = "HomerHub"
	logo.TextColor3 = Color3.new(1, 1, 1)
	logo.Font = Enum.Font.GothamBlack
	logo.TextSize = 20
	logo.TextXAlignment = Enum.TextXAlignment.Left
	logo.Parent = sidebar

	local userFooter = Instance.new("Frame")
	userFooter.Size = UDim2.new(1, 0, 0, 44)
	userFooter.Position = UDim2.new(0, 0, 1, -44)
	userFooter.BackgroundTransparency = 1
	userFooter.Parent = sidebar

	local uLine = Instance.new("Frame")
	uLine.Size = UDim2.new(1, 0, 0, 1)
	uLine.BackgroundColor3 = BORDER_COL
	uLine.BorderSizePixel = 0
	uLine.Parent = userFooter

	local uName = Instance.new("TextLabel")
	uName.Size = UDim2.new(1, -24, 0, 18)
	uName.Position = UDim2.new(0, 14, 0, 6)
	uName.BackgroundTransparency = 1
	uName.Text = player.Name
	uName.TextColor3 = TEXT_MAIN
	uName.Font = Enum.Font.GothamBold
	uName.TextSize = 12
	uName.TextXAlignment = Enum.TextXAlignment.Left
	uName.Parent = userFooter

	local uSub = Instance.new("TextLabel")
	uSub.Size = UDim2.new(1, -24, 0, 14)
	uSub.Position = UDim2.new(0, 14, 0, 23)
	uSub.BackgroundTransparency = 1
	uSub.Text = "HomerHub · v1.3"
	uSub.TextColor3 = NL_BLUE
	uSub.Font = Enum.Font.GothamMedium
	uSub.TextSize = 11
	uSub.TextXAlignment = Enum.TextXAlignment.Left
	uSub.Parent = userFooter

	local topbar = Instance.new("Frame")
	topbar.Size = UDim2.new(1, -164, 0, 46)
	topbar.Position = UDim2.new(0, 164, 0, 0)
	topbar.BackgroundTransparency = 1
	topbar.Parent = window

	local topLine = Instance.new("Frame")
	topLine.Size = UDim2.new(1, 0, 0, 1)
	topLine.Position = UDim2.new(0, 0, 1, -1)
	topLine.BackgroundColor3 = BORDER_COL
	topLine.BorderSizePixel = 0
	topLine.Parent = topbar

	local topBadge = Instance.new("Frame")
	topBadge.Size = UDim2.new(0, 142, 0, 26)
	topBadge.Position = UDim2.new(0, 16, 0.5, -13)
	topBadge.BackgroundColor3 = BG_CARD
	topBadge.BorderSizePixel = 0
	topBadge.Parent = topbar
	Instance.new("UICorner", topBadge).CornerRadius = UDim.new(0, 5)
	Instance.new("UIStroke", topBadge).Color = BORDER_COL

	local topBadgeText = Instance.new("TextLabel")
	topBadgeText.Size = UDim2.new(1, 0, 1, 0)
	topBadgeText.BackgroundTransparency = 1
	topBadgeText.Text = "HomerHub · Modular"
	topBadgeText.TextColor3 = TEXT_MAIN
	topBadgeText.Font = Enum.Font.GothamMedium
	topBadgeText.TextSize = 12
	topBadgeText.Parent = topBadge

	local keyHint = Instance.new("TextLabel")
	keyHint.Size = UDim2.new(0, 150, 1, 0)
	keyHint.Position = UDim2.new(1, -166, 0, 0)
	keyHint.BackgroundTransparency = 1
	keyHint.Text = "Toggle UI: [Insert]"
	keyHint.TextColor3 = TEXT_DIM
	keyHint.Font = Enum.Font.GothamMedium
	keyHint.TextSize = 11
	keyHint.TextXAlignment = Enum.TextXAlignment.Right
	keyHint.Parent = topbar

	local contentArea = Instance.new("Frame")
	contentArea.Size = UDim2.new(1, -164, 1, -46)
	contentArea.Position = UDim2.new(0, 164, 0, 46)
	contentArea.BackgroundTransparency = 1
	contentArea.Parent = window

	-- Попап настройки бинда
	local bindPopup = Instance.new("Frame")
	bindPopup.Size = UDim2.new(0, 210, 0, 108)
	bindPopup.Position = UDim2.new(0.5, -105, 0.5, -54)
	bindPopup.BackgroundColor3 = Color3.fromRGB(13, 19, 30)
	bindPopup.BorderSizePixel = 0
	bindPopup.Visible = false
	bindPopup.ZIndex = 30
	bindPopup.Parent = window
	Instance.new("UICorner", bindPopup).CornerRadius = UDim.new(0, 7)
	Instance.new("UIStroke", bindPopup).Color = NL_BLUE

	local popupTitle = Instance.new("TextLabel")
	popupTitle.Size = UDim2.new(1, -24, 0, 28)
	popupTitle.Position = UDim2.new(0, 12, 0, 4)
	popupTitle.BackgroundTransparency = 1
	popupTitle.Text = "Keybind"
	popupTitle.TextColor3 = TEXT_MAIN
	popupTitle.Font = Enum.Font.GothamBold
	popupTitle.TextSize = 12
	popupTitle.TextXAlignment = Enum.TextXAlignment.Left
	popupTitle.ZIndex = 31
	popupTitle.Parent = bindPopup
	local popupClose = Instance.new("TextButton")
	popupClose.Size = UDim2.new(0, 22, 0, 22)
	popupClose.Position = UDim2.new(1, -28, 0, 6)
	popupClose.BackgroundTransparency = 1
	popupClose.Text = "×"
	popupClose.TextColor3 = TEXT_DIM
	popupClose.Font = Enum.Font.GothamBold
	popupClose.TextSize = 16
	popupClose.ZIndex = 31
	popupClose.Parent = bindPopup
	local popupKeyBtn = Instance.new("TextButton")
	popupKeyBtn.Size = UDim2.new(1, -24, 0, 28)
	popupKeyBtn.Position = UDim2.new(0, 12, 0, 38)
	popupKeyBtn.BackgroundColor3 = BG_CONTROL
	popupKeyBtn.Text = "Key: None"
	popupKeyBtn.TextColor3 = TEXT_MAIN
	popupKeyBtn.Font = Enum.Font.GothamMedium
	popupKeyBtn.TextSize = 12
	popupKeyBtn.ZIndex = 31
	popupKeyBtn.Parent = bindPopup
	Instance.new("UICorner", popupKeyBtn).CornerRadius = UDim.new(0, 5)
	Instance.new("UIStroke", popupKeyBtn).Color = BORDER_COL
	local popupClearBtn = Instance.new("TextButton")
	popupClearBtn.Size = UDim2.new(1, -24, 0, 24)
	popupClearBtn.Position = UDim2.new(0, 12, 0, 74)
	popupClearBtn.BackgroundColor3 = Color3.fromRGB(35, 22, 28)
	popupClearBtn.Text = "Clear Bind"
	popupClearBtn.TextColor3 = Color3.fromRGB(255, 105, 115)
	popupClearBtn.Font = Enum.Font.GothamMedium
	popupClearBtn.TextSize = 11
	popupClearBtn.ZIndex = 31
	popupClearBtn.Parent = bindPopup
	Instance.new("UICorner", popupClearBtn).CornerRadius = UDim.new(0, 5)
	local activeSetter: ((Enum.KeyCode?) -> ())? = nil
	local activeBadgeUpd: (() -> ())? = nil
	popupClose.MouseButton1Click:Connect(function()
	UI.ListeningBindCallback = nil
	bindPopup.Visible = false
	end)
	popupKeyBtn.MouseButton1Click:Connect(function()
	popupKeyBtn.Text = "Press any key..."
	popupKeyBtn.TextColor3 = NL_BLUE
	UI.ListeningBindCallback = function(newKey: Enum.KeyCode?)
	if activeSetter then activeSetter(newKey) end
	if activeBadgeUpd then activeBadgeUpd() end
	refreshKeyList()
	popupKeyBtn.Text = "Key: " .. (newKey and newKey.Name or "None")
	popupKeyBtn.TextColor3 = TEXT_MAIN
	end
	end)
	popupClearBtn.MouseButton1Click:Connect(function()
	UI.ListeningBindCallback = nil
	if activeSetter then activeSetter(nil) end
	if activeBadgeUpd then activeBadgeUpd() end
	refreshKeyList()
	popupKeyBtn.Text = "Key: None"
	popupKeyBtn.TextColor3 = TEXT_MAIN
	end)
	local activeTab = "Movement"
	local pages: { [string]: Frame } = {}
	local tabButtons: { [string]: { btn: TextButton, bar: Frame, lbl: TextLabel } } = {}
	local api = { gui = gui }
	function api.RefreshKeybinds()
	refreshKeyList()
	end
	function api.AddSection(yPos: number, titleText: string)
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -24, 0, 16)
	lbl.Position = UDim2.new(0, 16, 0, yPos)
	lbl.BackgroundTransparency = 1
	lbl.Text = titleText
	lbl.TextColor3 = TEXT_DIM
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 10
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = sidebar
	end
	function api.AddTab(id: string, displayText: string, yPos: number): Frame
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, -16, 0, 32)
	btn.Position = UDim2.new(0, 8, 0, yPos)
	btn.BackgroundColor3 = Color3.fromRGB(18, 28, 44)
	btn.BackgroundTransparency = (id == activeTab) and 0 or 1
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.Parent = sidebar
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(0, 3, 0, 18)
	bar.Position = UDim2.new(0, 0, 0.5, -9)
	bar.BackgroundColor3 = NL_BLUE
	bar.BackgroundTransparency = (id == activeTab) and 0 or 1
	bar.BorderSizePixel = 0
	bar.Parent = btn
	Instance.new("UICorner", bar).CornerRadius = UDim.new(1, 0)
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -20, 1, 0)
	lbl.Position = UDim2.new(0, 14, 0, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = displayText
	lbl.TextColor3 = (id == activeTab) and Color3.new(1, 1, 1) or TEXT_DIM
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 13
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = btn
	local page = Instance.new("Frame")
	page.Size = UDim2.new(1, -28, 1, -24)
	page.Position = UDim2.new(0, 14, 0, 12)
	page.BackgroundTransparency = 1
	page.Visible = (id == activeTab)
	page.Parent = contentArea
	pages[id] = page
	tabButtons[id] = { btn = btn, bar = bar, lbl = lbl }
	btn.MouseButton1Click:Connect(function()
	if activeTab == id then return end
	activeTab = id
	bindPopup.Visible = false
	for tabId, p in pages do p.Visible = (tabId == id) end
	for tabId, info in tabButtons do
	local sel = (tabId == id)
	TweenService:Create(info.btn, tweenFast, { BackgroundTransparency = sel and 0 or 1 }):Play()
	TweenService:Create(info.bar, tweenFast, { BackgroundTransparency = sel and 0 or 1 }):Play()
	TweenService:Create(info.lbl, tweenFast, { TextColor3 = sel and Color3.new(1, 1, 1) or TEXT_DIM }):Play()
	end
	end)
	return page
	end
	function api.AddGroupBox(page: Frame, titleText: string, colIndex: number, yPos: number, height: number): Frame
	local xOffset = (colIndex == 1) and 0 or 230
	local box = Instance.new("Frame")
	box.Size = UDim2.new(0, 218, 0, height)
	box.Position = UDim2.new(0, xOffset, 0, yPos)
	box.BackgroundColor3 = BG_CARD
	box.BorderSizePixel = 0
	box.Parent = page
	Instance.new("UICorner", box).CornerRadius = UDim.new(0, 6)
	Instance.new("UIStroke", box).Color = BORDER_COL
	local hdr = Instance.new("TextLabel")
	hdr.Size = UDim2.new(1, -20, 0, 28)
	hdr.Position = UDim2.new(0, 12, 0, 2)
	hdr.BackgroundTransparency = 1
	hdr.Text = titleText
	hdr.TextColor3 = TEXT_MAIN
	hdr.Font = Enum.Font.GothamBold
	hdr.TextSize = 12
	hdr.TextXAlignment = Enum.TextXAlignment.Left
	hdr.Parent = box
	local sep = Instance.new("Frame")
	sep.Size = UDim2.new(1, -20, 0, 1)
	sep.Position = UDim2.new(0, 10, 0, 30)
	sep.BackgroundColor3 = BORDER_COL
	sep.BorderSizePixel = 0
	sep.Parent = box
	return box
	end
	function api.AddToggle(
	parent: Frame,
	yPos: number,
	labelText: string,
	initial: boolean,
	onChange: (boolean) -> (),
	bindGetter: (() -> Enum.KeyCode?)?,
	bindSetter: ((Enum.KeyCode?) -> ())?,
	shortName: string?
	)
	local state = initial
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, -20, 0, 28)
	row.Position = UDim2.new(0, 10, 0, yPos)
	row.BackgroundTransparency = 1
	row.Parent = parent
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -76, 1, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = labelText
	lbl.TextColor3 = state and TEXT_MAIN or TEXT_DIM
	lbl.Font = Enum.Font.GothamMedium
	lbl.TextSize = 12
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = row
	local switch = Instance.new("TextButton")
	switch.Size = UDim2.new(0, 34, 0, 16)
	switch.Position = UDim2.new(1, -34, 0.5, -8)
	switch.BackgroundColor3 = state and Color3.fromRGB(16, 68, 120) or BG_CONTROL
	switch.Text = ""
	switch.AutoButtonColor = false
	switch.Parent = row
	Instance.new("UICorner", switch).CornerRadius = UDim.new(1, 0)
	local knob = Instance.new("Frame")
	knob.Size = UDim2.new(0, 12, 0, 12)
	knob.Position = state and UDim2.new(0, 20, 0.5, -6) or UDim2.new(0, 2, 0.5, -6)
	knob.BackgroundColor3 = state and NL_BLUE or Color3.fromRGB(115, 128, 150)
	knob.BorderSizePixel = 0
	knob.Parent = switch
	Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)
	local function setVisual(v: boolean)
	state = v
	TweenService:Create(lbl, tweenFast, { TextColor3 = state and TEXT_MAIN or TEXT_DIM }):Play()
	TweenService:Create(switch, tweenFast, { BackgroundColor3 = state and Color3.fromRGB(16, 68, 120) or BG_CONTROL }):Play()
	TweenService:Create(knob, tweenFast, {
	Position = state and UDim2.new(0, 20, 0.5, -6) or UDim2.new(0, 2, 0.5, -6),
	BackgroundColor3 = state and NL_BLUE or Color3.fromRGB(115, 128, 150)
	}):Play()
	refreshKeyList()
	end
	switch.MouseButton1Click:Connect(function()
	setVisual(not state)
	onChange(state)
	refreshKeyList()
	end)
	if bindGetter and bindSetter then
	local bindBadge = Instance.new("TextButton")
	bindBadge.Size = UDim2.new(0, 34, 0, 16)
	bindBadge.Position = UDim2.new(1, -74, 0.5, -8)
	bindBadge.BackgroundColor3 = BG_CONTROL
	bindBadge.TextColor3 = TEXT_DIM
	bindBadge.Font = Enum.Font.GothamBold
	bindBadge.TextSize = 9
	bindBadge.Parent = row
	Instance.new("UICorner", bindBadge).CornerRadius = UDim.new(0, 4)
	Instance.new("UIStroke", bindBadge).Color = BORDER_COL
	local function updateBadge()
	local k = bindGetter()
	bindBadge.Text = k and k.Name or "-"
	bindBadge.TextColor3 = k and NL_BLUE or TEXT_DIM
	end
	updateBadge()
	-- Регистрация строки в плавающей панели биндов
	local klRow = Instance.new("Frame")
	klRow.Size = UDim2.new(1, 0, 0, 20)
	klRow.BackgroundTransparency = 1
	klRow.Visible = false
	klRow.ZIndex = 22
	klRow.Parent = klRowsHolder
	local klName = Instance.new("TextLabel")
	klName.Size = UDim2.new(0, 88, 1, 0)
	klName.BackgroundTransparency = 1
	klName.Text = shortName or labelText:gsub("^Enable%s+", "")
	klName.TextColor3 = TEXT_MAIN
	klName.Font = Enum.Font.GothamMedium
	klName.TextSize = 11
	klName.TextXAlignment = Enum.TextXAlignment.Left
	klName.ZIndex = 22
	klName.Parent = klRow
	local klKey = Instance.new("TextLabel")
	klKey.Size = UDim2.new(0, 52, 1, 0)
	klKey.Position = UDim2.new(1, -88, 0, 0)
	klKey.BackgroundTransparency = 1
	klKey.Text = "-"
	klKey.TextColor3 = NL_BLUE
	klKey.Font = Enum.Font.GothamBold
	klKey.TextSize = 10
	klKey.TextXAlignment = Enum.TextXAlignment.Right
	klKey.ZIndex = 22
	klKey.Parent = klRow
	local klState = Instance.new("TextLabel")
	klState.Size = UDim2.new(0, 30, 0, 15)
	klState.Position = UDim2.new(1, -30, 0.5, -7)
	klState.BackgroundColor3 = BG_CONTROL
	klState.Text = "OFF"
	klState.TextColor3 = TEXT_DIM
	klState.Font = Enum.Font.GothamBold
	klState.TextSize = 9
	klState.ZIndex = 22
	klState.Parent = klRow
	Instance.new("UICorner", klState).CornerRadius = UDim.new(0, 4)
	table.insert(keybindEntries, {
	name = klName.Text,
	getBind = bindGetter,
	getState = function() return state end,
	row = klRow,
	keyLbl = klKey,
	stateLbl = klState,
	})
	refreshKeyList()
	bindBadge.MouseButton1Click:Connect(function()
	activeSetter = bindSetter
	activeBadgeUpd = updateBadge
	UI.ListeningBindCallback = nil
	popupTitle.Text = labelText .. " · Bind"
	local cur = bindGetter()
	popupKeyBtn.Text = "Key: " .. (cur and cur.Name or "None")
	popupKeyBtn.TextColor3 = TEXT_MAIN
	bindPopup.Visible = true
	end)
	end
	return setVisual
	end
	function api.AddSlider(parent: Frame, yPos: number, labelText: string, minV: number, maxV: number, initV: number, onChange: (number) -> ())
	local holder = Instance.new("Frame")
	holder.Size = UDim2.new(1, -20, 0, 38)
	holder.Position = UDim2.new(0, 10, 0, yPos)
	holder.BackgroundTransparency = 1
	holder.Parent = parent
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -44, 0, 16)
	lbl.BackgroundTransparency = 1
	lbl.Text = labelText
	lbl.TextColor3 = TEXT_DIM
	lbl.Font = Enum.Font.GothamMedium
	lbl.TextSize = 12
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = holder
	local valBox = Instance.new("TextLabel")
	valBox.Size = UDim2.new(0, 42, 0, 16)
	valBox.Position = UDim2.new(1, -42, 0, 0)
	valBox.BackgroundColor3 = BG_CONTROL
	valBox.Text = tostring(initV)
	valBox.TextColor3 = TEXT_MAIN
	valBox.Font = Enum.Font.GothamBold
	valBox.TextSize = 10
	valBox.Parent = holder
	Instance.new("UICorner", valBox).CornerRadius = UDim.new(0, 4)
	local track = Instance.new("TextButton")
	track.Size = UDim2.new(1, 0, 0, 4)
	track.Position = UDim2.new(0, 0, 0, 24)
	track.BackgroundColor3 = BG_CONTROL
	track.Text = ""
	track.AutoButtonColor = false
	track.Parent = holder
	Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)
	local r0 = math.clamp((initV - minV) / (maxV - minV), 0, 1)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.new(r0, 0, 1, 0)
	fill.BackgroundColor3 = NL_BLUE
	fill.BorderSizePixel = 0
	fill.Parent = track
	Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)
	local knob = Instance.new("Frame")
	knob.Size = UDim2.new(0, 10, 0, 10)
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Position = UDim2.new(r0, 0, 0.5, 0)
	knob.BackgroundColor3 = Color3.new(1, 1, 1)
	knob.BorderSizePixel = 0
	knob.Parent = track
	Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)
	local dragging = false
	local function apply(x: number)
	local w = track.AbsoluteSize.X
	if w <= 0 then return end
	local r = math.clamp((x - track.AbsolutePosition.X) / w, 0, 1)
	local v = math.round(minV + (maxV - minV) * r)
	fill.Size = UDim2.new(r, 0, 1, 0)
	knob.Position = UDim2.new(r, 0, 0.5, 0)
	valBox.Text = tostring(v)
	onChange(v)
	end
	track.InputBegan:Connect(function(inp)
	if inp.UserInputType == Enum.UserInputType.MouseButton1 then
	dragging = true
	TweenService:Create(knob, TweenInfo.new(0.1), { Size = UDim2.new(0, 13, 0, 13) }):Play()
	apply(inp.Position.X)
	end
	end)
	UserInputService.InputChanged:Connect(function(inp)
	if dragging and inp.UserInputType == Enum.UserInputType.MouseMovement then
	apply(inp.Position.X)
	end
	end)
	UserInputService.InputEnded:Connect(function(inp)
	if dragging and inp.UserInputType == Enum.UserInputType.MouseButton1 then
	dragging = false
	TweenService:Create(knob, TweenInfo.new(0.1), { Size = UDim2.new(0, 10, 0, 10) }):Play()
	end
	end)
	end
	local draggingWin = false
	local dragStart = Vector3.zero
	local winStart = UDim2.new()
	topbar.InputBegan:Connect(function(inp)
	if inp.UserInputType == Enum.UserInputType.MouseButton1 then
	draggingWin = true
	dragStart = inp.Position
	winStart = window.Position
	end
	end)
	UserInputService.InputChanged:Connect(function(inp)
	if draggingWin and inp.UserInputType == Enum.UserInputType.MouseMovement then
	local delta = inp.Position - dragStart
	window.Position = UDim2.new(winStart.X.Scale, winStart.X.Offset + delta.X, winStart.Y.Scale, winStart.Y.Offset + delta.Y)
	end
	end)
	UserInputService.InputEnded:Connect(function(inp)
	if inp.UserInputType == Enum.UserInputType.MouseButton1 then
	draggingWin = false
	end
	end)
	local menuOpen = true
	function api.ToggleMenu()
	menuOpen = not menuOpen
	modalCatcher.Visible = menuOpen
	if menuOpen then
	window.Visible = true
	TweenService:Create(winScale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	TweenService:Create(window, TweenInfo.new(0.18), { BackgroundTransparency = 0 }):Play()
	else
	bindPopup.Visible = false
	UI.ListeningBindCallback = nil
	local t = TweenService:Create(winScale, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.9 })
	TweenService:Create(window, TweenInfo.new(0.15), { BackgroundTransparency = 1 }):Play()
	t.Completed:Once(function()
	if not menuOpen then window.Visible = false end
	end)
	t:Play()
	end
	end
	return api
	end
	return UI