--!strict
local Players          = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService     = game:GetService("TweenService")

local player = Players.LocalPlayer
local Config = require(script.Parent:WaitForChild("Config"))

local UI = {}

local BG_WINDOW   = Color3.fromRGB(10, 14, 22)
local BG_SIDEBAR  = Color3.fromRGB(7, 10, 17)
local BG_CARD     = Color3.fromRGB(15, 20, 31)
local BG_CARD_HDR = Color3.fromRGB(19, 25, 38)
local BG_CONTROL  = Color3.fromRGB(23, 31, 47)
local BORDER_COL  = Color3.fromRGB(29, 39, 58)
local TEXT_MAIN   = Color3.fromRGB(238, 243, 252)
local TEXT_DIM    = Color3.fromRGB(128, 142, 168)
local COL_ON      = Color3.fromRGB(58, 226, 120)

-- Настройки фонового видео с GitHub
local LOCAL_VIDEO_FILE = "HomerHub_bg.webm"
local REMOTE_VIDEO_URL = "https://" .. table.concat({ "raw", "githubusercontent", "com" }, ".") .. "/siwerkina2017-hash/HomerHu/main/bg.webm"
local VIDEO_VISIBILITY = 0.10 -- 0.10 = видео видно на 10% (еле заметно)

local tweenFast   = TweenInfo.new(0.16, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local tweenMed    = TweenInfo.new(0.24, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

UI.ListeningBindCallback = nil :: ((Enum.KeyCode?) -> ())?

local function ensureVideoAsset(): string?
	local getAsset = (getcustomasset or getsynasset) :: ((string) -> string)?
	local checkFile = isfile :: ((string) -> boolean)?
	local saveFile = writefile :: ((string, string) -> ())?

	if not getAsset or not checkFile then
		return nil
	end

	-- Если видео ещё не скачано в workspace — качаем с GitHub один раз
	if not checkFile(LOCAL_VIDEO_FILE) and saveFile then
		local ok, data = pcall(function()
			return game:HttpGet(REMOTE_VIDEO_URL, true)
		end)
		if ok and type(data) == "string" and #data > 1024 and not data:find("^404:") and not data:find("^<!DOCTYPE") then
			pcall(saveFile, LOCAL_VIDEO_FILE, data)
		end
	end

	if checkFile(LOCAL_VIDEO_FILE) then
		local ok, asset = pcall(getAsset, LOCAL_VIDEO_FILE)
		if ok and type(asset) == "string" and asset ~= "" then
			return asset
		end
	end

	return nil
end

function UI.Build()
	local pg = player:WaitForChild("PlayerGui")
	local old = pg:FindFirstChild("HOMERHUB_UI")
	if old then old:Destroy() end

	local accentColor = Config.GetAccentColor()
	local accentListeners: { (Color3) -> () } = {}

	local function onAccentChanged(fn: (Color3) -> ())
		table.insert(accentListeners, fn)
		fn(accentColor)
	end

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
	-- ПЛАВАЮЩАЯ ПАНЕЛЬ АКТИВНЫХ БИНДОВ
	-- ========================================================================
	local keyListFrame = Instance.new("Frame")
	keyListFrame.Name = "KeybindList"
	keyListFrame.Size = UDim2.new(0, 204, 0, 36)
	keyListFrame.Position = UDim2.new(0, 16, 0.5, -60)
	keyListFrame.BackgroundColor3 = BG_WINDOW
	keyListFrame.BackgroundTransparency = 0.06
	keyListFrame.BorderSizePixel = 0
	keyListFrame.Visible = false
	keyListFrame.ZIndex = 20
	keyListFrame.Parent = gui
	Instance.new("UICorner", keyListFrame).CornerRadius = UDim.new(0, 8)
	local klStroke = Instance.new("UIStroke", keyListFrame)
	klStroke.Color = BORDER_COL

	local klTopBar = Instance.new("Frame")
	klTopBar.Size = UDim2.new(1, 0, 0, 2)
	klTopBar.BorderSizePixel = 0
	klTopBar.ZIndex = 21
	klTopBar.Parent = keyListFrame
	Instance.new("UICorner", klTopBar).CornerRadius = UDim.new(0, 8)
	onAccentChanged(function(c) klTopBar.BackgroundColor3 = c end)

	local klHeader = Instance.new("TextLabel")
	klHeader.Size = UDim2.new(1, -20, 0, 24)
	klHeader.Position = UDim2.new(0, 11, 0, 4)
	klHeader.BackgroundTransparency = 1
	klHeader.Text = "ACTIVE KEYBINDS"
	klHeader.TextColor3 = TEXT_MAIN
	klHeader.Font = Enum.Font.GothamBold
	klHeader.TextSize = 10
	klHeader.TextXAlignment = Enum.TextXAlignment.Left
	klHeader.ZIndex = 21
	klHeader.Parent = keyListFrame

	local klSep = Instance.new("Frame")
	klSep.Size = UDim2.new(1, -18, 0, 1)
	klSep.Position = UDim2.new(0, 9, 0, 28)
	klSep.BackgroundColor3 = BORDER_COL
	klSep.BorderSizePixel = 0
	klSep.ZIndex = 21
	klSep.Parent = keyListFrame

	local klRowsHolder = Instance.new("Frame")
	klRowsHolder.Size = UDim2.new(1, -18, 0, 0)
	klRowsHolder.Position = UDim2.new(0, 9, 0, 33)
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
				entry.keyLbl.TextColor3 = accentColor
				entry.stateLbl.Text = active and "ON" or "OFF"
				entry.stateLbl.TextColor3 = active and COL_ON or TEXT_DIM
				entry.stateLbl.BackgroundColor3 = active and Color3.fromRGB(16, 44, 34) or BG_CONTROL
				visibleCount += 1
			else
				entry.row.Visible = false
			end
		end

		if visibleCount > 0 then
			local listH = visibleCount * 22
			klRowsHolder.Size = UDim2.new(1, -18, 0, listH)
			keyListFrame.Size = UDim2.new(0, 204, 0, 38 + listH)
			keyListFrame.Visible = true
		else
			keyListFrame.Visible = false
		end
	end
	onAccentChanged(function() refreshKeyList() end)

	-- ========================================================================
	-- ОСНОВНОЕ ОКНО МЕНЮ (680 x 440) + АСИНХРОННАЯ ЗАГРУЗКА ФОНОВОГО ВИДЕО
	-- ========================================================================
	local window = Instance.new("Frame")
	window.Size = UDim2.new(0, 680, 0, 440)
	window.Position = UDim2.new(0.5, -340, 0.5, -220)
	window.BackgroundColor3 = BG_WINDOW
	window.BorderSizePixel = 0
	window.ClipsDescendants = true
	window.Parent = gui
	Instance.new("UICorner", window).CornerRadius = UDim.new(0, 10)
	local winStroke = Instance.new("UIStroke", window)
	winStroke.Color = BORDER_COL
	winStroke.Thickness = 1.2

	local winScale = Instance.new("UIScale")
	winScale.Parent = window

	local bgVideo: VideoFrame? = nil
	local sidebarRef: Frame? = nil
	local topbarRef: Frame? = nil
	local keyHintRef: TextLabel? = nil
	local cardRefs: { Frame } = {}
	local cardHdrRefs: { Frame } = {}

	-- Загружаем видео в фоновом потоке, чтобы меню открывалось мгновенно без ожидания скачивания
	task.spawn(function()
		local asset = ensureVideoAsset()
		if not asset or not window.Parent then return end

		local vf = Instance.new("VideoFrame")
		vf.Name = "BgVideo"
		vf.Size = UDim2.new(1, 0, 1, 0)
		vf.BackgroundTransparency = 1
		vf.Video = asset
		vf.Looped = true
		vf.Volume = 0
		vf.ZIndex = 0
		vf.Parent = window
		vf:Play()
		bgVideo = vf

		local dimOverlay = Instance.new("Frame")
		dimOverlay.Name = "VideoDimmer"
		dimOverlay.Size = UDim2.new(1, 0, 1, 0)
		dimOverlay.BackgroundColor3 = BG_WINDOW
		dimOverlay.BackgroundTransparency = math.clamp(VIDEO_VISIBILITY, 0.03, 0.35)
		dimOverlay.BorderSizePixel = 0
		dimOverlay.ZIndex = 1
		dimOverlay.Parent = window

		if sidebarRef then sidebarRef.BackgroundTransparency = 0.25 end
		if keyHintRef then keyHintRef.BackgroundTransparency = 0.2 end
		for _, c in ipairs(cardRefs) do c.BackgroundTransparency = 0.16 end
		for _, h in ipairs(cardHdrRefs) do h.BackgroundTransparency = 0.14 end
	end)

	-- Верхняя неоновая полоска окна
	local winTopGlow = Instance.new("Frame")
	winTopGlow.Size = UDim2.new(1, 0, 0, 2)
	winTopGlow.BorderSizePixel = 0
	winTopGlow.ZIndex = 10
	winTopGlow.Parent = window
	onAccentChanged(function(c) winTopGlow.BackgroundColor3 = c end)

	-- Левая панель навигации
	local sidebar = Instance.new("Frame")
	sidebar.Size = UDim2.new(0, 172, 1, 0)
	sidebar.BackgroundColor3 = BG_SIDEBAR
	sidebar.BorderSizePixel = 0
	sidebar.ZIndex = 2
	sidebar.Parent = window
	sidebarRef = sidebar

	local sideBorder = Instance.new("Frame")
	sideBorder.Size = UDim2.new(0, 1, 1, 0)
	sideBorder.Position = UDim2.new(1, -1, 0, 0)
	sideBorder.BackgroundColor3 = BORDER_COL
	sideBorder.BorderSizePixel = 0
	sideBorder.Parent = sidebar

	local logo = Instance.new("TextLabel")
	logo.Size = UDim2.new(1, -24, 0, 30)
	logo.Position = UDim2.new(0, 16, 0, 12)
	logo.BackgroundTransparency = 1
	logo.Text = "HOMERHUB"
	logo.TextColor3 = Color3.new(1, 1, 1)
	logo.Font = Enum.Font.GothamBlack
	logo.TextSize = 19
	logo.TextXAlignment = Enum.TextXAlignment.Left
	logo.Parent = sidebar

	local logoSub = Instance.new("TextLabel")
	logoSub.Size = UDim2.new(1, -24, 0, 14)
	logoSub.Position = UDim2.new(0, 16, 0, 38)
	logoSub.BackgroundTransparency = 1
	logoSub.Text = "PREMIUM SUITE · V2.0"
	logoSub.Font = Enum.Font.GothamBold
	logoSub.TextSize = 9
	logoSub.TextXAlignment = Enum.TextXAlignment.Left
	logoSub.Parent = sidebar
	onAccentChanged(function(c) logoSub.TextColor3 = c end)
	local userFooter = Instance.new("Frame")
	userFooter.Size = UDim2.new(1, 0, 0, 48)
	userFooter.Position = UDim2.new(0, 0, 1, -48)
	userFooter.BackgroundTransparency = 1
	userFooter.Parent = sidebar
	local uLine = Instance.new("Frame")
	uLine.Size = UDim2.new(1, 0, 0, 1)
	uLine.BackgroundColor3 = BORDER_COL
	uLine.BorderSizePixel = 0
	uLine.Parent = userFooter
	local avatarBadge = Instance.new("Frame")
	avatarBadge.Size = UDim2.new(0, 26, 0, 26)
	avatarBadge.Position = UDim2.new(0, 14, 0.5, -13)
	avatarBadge.BackgroundColor3 = BG_CONTROL
	avatarBadge.Parent = userFooter
	Instance.new("UICorner", avatarBadge).CornerRadius = UDim.new(1, 0)
	local avStroke = Instance.new("UIStroke", avatarBadge)
	onAccentChanged(function(c) avStroke.Color = c end)
	local avLetter = Instance.new("TextLabel")
	avLetter.Size = UDim2.new(1, 0, 1, 0)
	avLetter.BackgroundTransparency = 1
	avLetter.Text = string.upper(string.sub(player.DisplayName, 1, 1))
	avLetter.TextColor3 = TEXT_MAIN
	avLetter.Font = Enum.Font.GothamBlack
	avLetter.TextSize = 12
	avLetter.Parent = avatarBadge
	local uName = Instance.new("TextLabel")
	uName.Size = UDim2.new(1, -54, 0, 16)
	uName.Position = UDim2.new(0, 48, 0, 8)
	uName.BackgroundTransparency = 1
	uName.Text = player.DisplayName
	uName.TextColor3 = TEXT_MAIN
	uName.Font = Enum.Font.GothamBold
	uName.TextSize = 12
	uName.TextXAlignment = Enum.TextXAlignment.Left
	uName.TextTruncate = Enum.TextTruncate.AtEnd
	uName.Parent = userFooter
	local uSub = Instance.new("TextLabel")
	uSub.Size = UDim2.new(1, -54, 0, 14)
	uSub.Position = UDim2.new(0, 48, 0, 24)
	uSub.BackgroundTransparency = 1
	uSub.Text = "Active Session"
	uSub.TextColor3 = COL_ON
	uSub.Font = Enum.Font.GothamMedium
	uSub.TextSize = 10
	uSub.TextXAlignment = Enum.TextXAlignment.Left
	uSub.Parent = userFooter
	-- Верхняя панель заголовка
	local topbar = Instance.new("Frame")
	topbar.Size = UDim2.new(1, -172, 0, 48)
	topbar.Position = UDim2.new(0, 172, 0, 0)
	topbar.BackgroundTransparency = 1
	topbar.ZIndex = 2
	topbar.Parent = window
	topbarRef = topbar
	local topLine = Instance.new("Frame")
	topLine.Size = UDim2.new(1, 0, 0, 1)
	topLine.Position = UDim2.new(0, 0, 1, -1)
	topLine.BackgroundColor3 = BORDER_COL
	topLine.BorderSizePixel = 0
	topLine.Parent = topbar
	local tabTitleLbl = Instance.new("TextLabel")
	tabTitleLbl.Size = UDim2.new(0, 220, 1, 0)
	tabTitleLbl.Position = UDim2.new(0, 18, 0, 0)
	tabTitleLbl.BackgroundTransparency = 1
	tabTitleLbl.Text = "Movement"
	tabTitleLbl.TextColor3 = TEXT_MAIN
	tabTitleLbl.Font = Enum.Font.GothamBold
	tabTitleLbl.TextSize = 15
	tabTitleLbl.TextXAlignment = Enum.TextXAlignment.Left
	tabTitleLbl.Parent = topbar
	local keyHint = Instance.new("TextLabel")
	keyHint.Size = UDim2.new(0, 160, 0, 24)
	keyHint.Position = UDim2.new(1, -176, 0.5, -12)
	keyHint.BackgroundColor3 = BG_CARD
	keyHint.Text = "Menu: [" .. Config.MenuKey.Name .. "]"
	keyHint.TextColor3 = TEXT_DIM
	keyHint.Font = Enum.Font.GothamBold
	keyHint.TextSize = 11
	keyHint.Parent = topbar
	Instance.new("UICorner", keyHint).CornerRadius = UDim.new(0, 6)
	Instance.new("UIStroke", keyHint).Color = BORDER_COL
	keyHintRef = keyHint
	local contentArea = Instance.new("Frame")
	contentArea.Size = UDim2.new(1, -172, 1, -48)
	contentArea.Position = UDim2.new(0, 172, 0, 48)
	contentArea.BackgroundTransparency = 1
	contentArea.ZIndex = 2
	contentArea.Parent = window
	-- Попап настройки бинда
	local bindPopup = Instance.new("Frame")
	bindPopup.Size = UDim2.new(0, 224, 0, 114)
	bindPopup.Position = UDim2.new(0.5, -112, 0.5, -57)
	bindPopup.BackgroundColor3 = Color3.fromRGB(13, 18, 29)
	bindPopup.BorderSizePixel = 0
	bindPopup.Visible = false
	bindPopup.ZIndex = 30
	bindPopup.Parent = window
	Instance.new("UICorner", bindPopup).CornerRadius = UDim.new(0, 8)
	local popupStroke = Instance.new("UIStroke", bindPopup)
	popupStroke.Thickness = 1.4
	onAccentChanged(function(c) popupStroke.Color = c end)
	local popupTitle = Instance.new("TextLabel")
	popupTitle.Size = UDim2.new(1, -36, 0, 28)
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
	popupKeyBtn.Size = UDim2.new(1, -24, 0, 30)
	popupKeyBtn.Position = UDim2.new(0, 12, 0, 38)
	popupKeyBtn.BackgroundColor3 = BG_CONTROL
	popupKeyBtn.Text = "Key: None"
	popupKeyBtn.TextColor3 = TEXT_MAIN
	popupKeyBtn.Font = Enum.Font.GothamBold
	popupKeyBtn.TextSize = 12
	popupKeyBtn.ZIndex = 31
	popupKeyBtn.Parent = bindPopup
	Instance.new("UICorner", popupKeyBtn).CornerRadius = UDim.new(0, 6)
	Instance.new("UIStroke", popupKeyBtn).Color = BORDER_COL
	local popupClearBtn = Instance.new("TextButton")
	popupClearBtn.Size = UDim2.new(1, -24, 0, 26)
	popupClearBtn.Position = UDim2.new(0, 12, 0, 76)
	popupClearBtn.BackgroundColor3 = Color3.fromRGB(38, 20, 27)
	popupClearBtn.Text = "Clear Bind"
	popupClearBtn.TextColor3 = Color3.fromRGB(255, 105, 115)
	popupClearBtn.Font = Enum.Font.GothamBold
	popupClearBtn.TextSize = 11
	popupClearBtn.ZIndex = 31
	popupClearBtn.Parent = bindPopup
	Instance.new("UICorner", popupClearBtn).CornerRadius = UDim.new(0, 6)
	local activeSetter: ((Enum.KeyCode?) -> ())? = nil
	local activeBadgeUpd: (() -> ())? = nil
	popupClose.MouseButton1Click:Connect(function()
	UI.ListeningBindCallback = nil
	bindPopup.Visible = false
	end)
	popupKeyBtn.MouseButton1Click:Connect(function()
	popupKeyBtn.Text = "Press any key..."
	popupKeyBtn.TextColor3 = accentColor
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
	local pages: { [string]: ScrollingFrame } = {}
	local tabButtons: { [string]: { btn: TextButton, bar: Frame, lbl: TextLabel, title: string } } = {}
	local api = { gui = gui }
	function api.SetAccent(newColor: Color3)
	accentColor = newColor
	for _, fn in ipairs(accentListeners) do
	fn(newColor)
	end
	end
	function api.RefreshKeybinds()
	refreshKeyList()
	end
	function api.AddSection(yPos: number, titleText: string)
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -28, 0, 16)
	lbl.Position = UDim2.new(0, 16, 0, yPos)
	lbl.BackgroundTransparency = 1
	lbl.Text = titleText
	lbl.TextColor3 = TEXT_DIM
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 10
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = sidebar
	end
	function api.AddTab(id: string, displayText: string, yPos: number): { col1: Frame, col2: Frame }
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, -18, 0, 34)
	btn.Position = UDim2.new(0, 9, 0, yPos)
	btn.BackgroundColor3 = Color3.fromRGB(18, 26, 41)
	btn.BackgroundTransparency = (id == activeTab) and 0 or 1
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.Parent = sidebar
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 7)
	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(0, 3, 0, 18)
	bar.Position = UDim2.new(0, 0, 0.5, -9)
	bar.BackgroundColor3 = accentColor
	bar.BackgroundTransparency = (id == activeTab) and 0 or 1
	bar.BorderSizePixel = 0
	bar.Parent = btn
	Instance.new("UICorner", bar).CornerRadius = UDim.new(1, 0)
	onAccentChanged(function(c) bar.BackgroundColor3 = c end)
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -22, 1, 0)
	lbl.Position = UDim2.new(0, 14, 0, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = displayText
	lbl.TextColor3 = (id == activeTab) and Color3.new(1, 1, 1) or TEXT_DIM
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 13
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = btn
	local page = Instance.new("ScrollingFrame")
	page.Size = UDim2.new(1, -16, 1, -16)
	page.Position = UDim2.new(0, 8, 0, 8)
	page.BackgroundTransparency = 1
	page.BorderSizePixel = 0
	page.ScrollBarThickness = 3
	page.ScrollBarImageColor3 = BORDER_COL
	page.CanvasSize = UDim2.new(0, 0, 0, 0)
	page.AutomaticCanvasSize = Enum.AutomaticSize.Y
	page.Visible = (id == activeTab)
	page.Parent = contentArea
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 6)
	pad.PaddingBottom = UDim.new(0, 10)
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = page
	local col1 = Instance.new("Frame")
	col1.Name = "Col1"
	col1.Size = UDim2.new(0.5, -6, 0, 0)
	col1.AutomaticSize = Enum.AutomaticSize.Y
	col1.BackgroundTransparency = 1
	col1.Parent = page
	local l1 = Instance.new("UIListLayout")
	l1.Padding = UDim.new(0, 10)
	l1.SortOrder = Enum.SortOrder.LayoutOrder
	l1.Parent = col1
	local col2 = Instance.new("Frame")
	col2.Name = "Col2"
	col2.Size = UDim2.new(0.5, -6, 0, 0)
	col2.Position = UDim2.new(0.5, 6, 0, 0)
	col2.AutomaticSize = Enum.AutomaticSize.Y
	col2.BackgroundTransparency = 1
	col2.Parent = page
	local l2 = Instance.new("UIListLayout")
	l2.Padding = UDim.new(0, 10)
	l2.SortOrder = Enum.SortOrder.LayoutOrder
	l2.Parent = col2
	pages[id] = page
	tabButtons[id] = { btn = btn, bar = bar, lbl = lbl, title = displayText }
	btn.MouseEnter:Connect(function()
	if activeTab ~= id then
	TweenService:Create(btn, tweenFast, { BackgroundTransparency = 0.55 }):Play()
	end
	end)
	btn.MouseLeave:Connect(function()
	if activeTab ~= id then
	TweenService:Create(btn, tweenFast, { BackgroundTransparency = 1 }):Play()
	end
	end)
	btn.MouseButton1Click:Connect(function()
	if activeTab == id then return end
	activeTab = id
	tabTitleLbl.Text = displayText
	bindPopup.Visible = false
	for tabId, p in pages do p.Visible = (tabId == id) end
	for tabId, info in tabButtons do
	local sel = (tabId == id)
	TweenService:Create(info.btn, tweenFast, { BackgroundTransparency = sel and 0 or 1 }):Play()
	TweenService:Create(info.bar, tweenFast, { BackgroundTransparency = sel and 0 or 1 }):Play()
	TweenService:Create(info.lbl, tweenFast, { TextColor3 = sel and Color3.new(1, 1, 1) or TEXT_DIM }):Play()
	end
	end)
	return { col1 = col1, col2 = col2 }
	end
	function api.AddCard(column: Frame, titleText: string): Frame
	local box = Instance.new("Frame")
	box.Size = UDim2.new(1, 0, 0, 0)
	box.AutomaticSize = Enum.AutomaticSize.Y
	box.BackgroundColor3 = BG_CARD
	box.BackgroundTransparency = bgVideo and 0.16 or 0
	box.BorderSizePixel = 0
	box.Parent = column
	Instance.new("UICorner", box).CornerRadius = UDim.new(0, 8)
	Instance.new("UIStroke", box).Color = BORDER_COL
	table.insert(cardRefs, box)
	local hdr = Instance.new("Frame")
	hdr.Size = UDim2.new(1, 0, 0, 32)
	hdr.BackgroundColor3 = BG_CARD_HDR
	hdr.BackgroundTransparency = bgVideo and 0.14 or 0
	hdr.BorderSizePixel = 0
	hdr.Parent = box
	Instance.new("UICorner", hdr).CornerRadius = UDim.new(0, 8)
	table.insert(cardHdrRefs, hdr)
	local hdrCover = Instance.new("Frame")
	hdrCover.Size = UDim2.new(1, 0, 0, 8)
	hdrCover.Position = UDim2.new(0, 0, 1, -8)
	hdrCover.BackgroundColor3 = BG_CARD_HDR
	hdrCover.BackgroundTransparency = bgVideo and 0.14 or 0
	hdrCover.BorderSizePixel = 0
	hdrCover.Parent = hdr
	table.insert(cardHdrRefs, hdrCover)
	local hdrDot = Instance.new("Frame")
	hdrDot.Size = UDim2.new(0, 6, 0, 6)
	hdrDot.Position = UDim2.new(0, 12, 0.5, -3)
	hdrDot.BorderSizePixel = 0
	hdrDot.Parent = hdr
	Instance.new("UICorner", hdrDot).CornerRadius = UDim.new(1, 0)
	onAccentChanged(function(c) hdrDot.BackgroundColor3 = c end)
	local hdrTitle = Instance.new("TextLabel")
	hdrTitle.Size = UDim2.new(1, -30, 1, 0)
	hdrTitle.Position = UDim2.new(0, 24, 0, 0)
	hdrTitle.BackgroundTransparency = 1
	hdrTitle.Text = titleText
	hdrTitle.TextColor3 = TEXT_MAIN
	hdrTitle.Font = Enum.Font.GothamBold
	hdrTitle.TextSize = 12
	hdrTitle.TextXAlignment = Enum.TextXAlignment.Left
	hdrTitle.Parent = hdr
	local sep = Instance.new("Frame")
	sep.Size = UDim2.new(1, 0, 0, 1)
	sep.Position = UDim2.new(0, 0, 1, 0)
	sep.BackgroundColor3 = BORDER_COL
	sep.BorderSizePixel = 0
	sep.Parent = hdr
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.Size = UDim2.new(1, 0, 0, 0)
	body.Position = UDim2.new(0, 0, 0, 33)
	body.AutomaticSize = Enum.AutomaticSize.Y
	body.BackgroundTransparency = 1
	body.Parent = box
	local bPad = Instance.new("UIPadding")
	bPad.PaddingTop = UDim.new(0, 8)
	bPad.PaddingBottom = UDim.new(0, 10)
	bPad.PaddingLeft = UDim.new(0, 12)
	bPad.PaddingRight = UDim.new(0, 12)
	bPad.Parent = body
	local bLayout = Instance.new("UIListLayout")
	bLayout.Padding = UDim.new(0, 8)
	bLayout.SortOrder = Enum.SortOrder.LayoutOrder
	bLayout.Parent = body
	return body
	end
	function api.AddToggle(
	parent: Frame,
	labelText: string,
	initial: boolean,
	onChange: (boolean) -> (),
	bindGetter: (() -> Enum.KeyCode?)?,
	bindSetter: ((Enum.KeyCode?) -> ())?,
	shortName: string?
	)
	local state = initial
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 24)
	row.BackgroundTransparency = 1
	row.Parent = parent
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -80, 1, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = labelText
	lbl.TextColor3 = state and TEXT_MAIN or TEXT_DIM
	lbl.Font = Enum.Font.GothamMedium
	lbl.TextSize = 12
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = row
	local switch = Instance.new("TextButton")
	switch.Size = UDim2.new(0, 36, 0, 18)
	switch.Position = UDim2.new(1, -36, 0.5, -9)
	switch.BackgroundColor3 = state and accentColor or BG_CONTROL
	switch.Text = ""
	switch.AutoButtonColor = false
	switch.Parent = row
	Instance.new("UICorner", switch).CornerRadius = UDim.new(1, 0)
	local knob = Instance.new("Frame")
	knob.Size = UDim2.new(0, 14, 0, 14)
	knob.Position = state and UDim2.new(0, 20, 0.5, -7) or UDim2.new(0, 2, 0.5, -7)
	knob.BackgroundColor3 = state and Color3.new(1, 1, 1) or Color3.fromRGB(130, 144, 170)
	knob.BorderSizePixel = 0
	knob.Parent = switch
	Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)
	onAccentChanged(function(c)
	if state then
	switch.BackgroundColor3 = c
	end
	end)
	local function setVisual(v: boolean)
	state = v
	TweenService:Create(lbl, tweenFast, { TextColor3 = state and TEXT_MAIN or TEXT_DIM }):Play()
	TweenService:Create(switch, tweenFast, { BackgroundColor3 = state and accentColor or BG_CONTROL }):Play()
	TweenService:Create(knob, tweenFast, {
	Position = state and UDim2.new(0, 20, 0.5, -7) or UDim2.new(0, 2, 0.5, -7),
	BackgroundColor3 = state and Color3.new(1, 1, 1) or Color3.fromRGB(130, 144, 170)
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
	bindBadge.Size = UDim2.new(0, 36, 0, 18)
	bindBadge.Position = UDim2.new(1, -78, 0.5, -9)
	bindBadge.BackgroundColor3 = BG_CONTROL
	bindBadge.TextColor3 = TEXT_DIM
	bindBadge.Font = Enum.Font.GothamBold
	bindBadge.TextSize = 9
	bindBadge.Parent = row
	Instance.new("UICorner", bindBadge).CornerRadius = UDim.new(0, 5)
	Instance.new("UIStroke", bindBadge).Color = BORDER_COL
	local function updateBadge()
	local k = bindGetter()
	bindBadge.Text = k and k.Name or "-"
	bindBadge.TextColor3 = k and accentColor or TEXT_DIM
	end
	updateBadge()
	onAccentChanged(function() updateBadge() end)
	local klRow = Instance.new("Frame")
	klRow.Size = UDim2.new(1, 0, 0, 20)
	klRow.BackgroundTransparency = 1
	klRow.Visible = false
	klRow.ZIndex = 22
	klRow.Parent = klRowsHolder
	local klName = Instance.new("TextLabel")
	klName.Size = UDim2.new(0, 96, 1, 0)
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
	klKey.TextColor3 = accentColor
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
	function api.AddSlider(parent: Frame, labelText: string, minV: number, maxV: number, initV: number, onChange: (number) -> ())
	local holder = Instance.new("Frame")
	holder.Size = UDim2.new(1, 0, 0, 36)
	holder.BackgroundTransparency = 1
	holder.Parent = parent
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -48, 0, 16)
	lbl.BackgroundTransparency = 1
	lbl.Text = labelText
	lbl.TextColor3 = TEXT_DIM
	lbl.Font = Enum.Font.GothamMedium
	lbl.TextSize = 12
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = holder
	local valBox = Instance.new("TextLabel")
	valBox.Size = UDim2.new(0, 44, 0, 17)
	valBox.Position = UDim2.new(1, -44, 0, 0)
	valBox.BackgroundColor3 = BG_CONTROL
	valBox.Text = tostring(initV)
	valBox.TextColor3 = TEXT_MAIN
	valBox.Font = Enum.Font.GothamBold
	valBox.TextSize = 10
	valBox.Parent = holder
	Instance.new("UICorner", valBox).CornerRadius = UDim.new(0, 5)
	Instance.new("UIStroke", valBox).Color = BORDER_COL
	local track = Instance.new("TextButton")
	track.Size = UDim2.new(1, 0, 0, 5)
	track.Position = UDim2.new(0, 0, 0, 24)
	track.BackgroundColor3 = BG_CONTROL
	track.Text = ""
	track.AutoButtonColor = false
	track.Parent = holder
	Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)
	local r0 = math.clamp((initV - minV) / (maxV - minV), 0, 1)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.new(r0, 0, 1, 0)
	fill.BackgroundColor3 = accentColor
	fill.BorderSizePixel = 0
	fill.Parent = track
	Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)
	onAccentChanged(function(c) fill.BackgroundColor3 = c end)
	local knob = Instance.new("Frame")
	knob.Size = UDim2.new(0, 11, 0, 11)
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
	TweenService:Create(knob, TweenInfo.new(0.1), { Size = UDim2.new(0, 14, 0, 14) }):Play()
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
	TweenService:Create(knob, TweenInfo.new(0.1), { Size = UDim2.new(0, 11, 0, 11) }):Play()
	end
	end)
	end
	function api.AddSelector(parent: Frame, labelText: string, options: { string }, initial: string, onChange: (string) -> ())
	local selected = initial
	local holder = Instance.new("Frame")
	holder.Size = UDim2.new(1, 0, 0, 44)
	holder.BackgroundTransparency = 1
	holder.Parent = parent
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, 0, 0, 16)
	lbl.BackgroundTransparency = 1
	lbl.Text = labelText
	lbl.TextColor3 = TEXT_DIM
	lbl.Font = Enum.Font.GothamMedium
	lbl.TextSize = 11
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = holder
	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(1, 0, 0, 24)
	bar.Position = UDim2.new(0, 0, 0, 19)
	bar.BackgroundColor3 = BG_CONTROL
	bar.BorderSizePixel = 0
	bar.Parent = holder
	Instance.new("UICorner", bar).CornerRadius = UDim.new(0, 6)
	Instance.new("UIStroke", bar).Color = BORDER_COL
	local buttons: { [string]: TextButton } = {}
	local count = #options
	for i, opt in ipairs(options) do
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1 / count, -4, 1, -4)
	b.Position = UDim2.new((i - 1) / count, 2, 0, 2)
	b.BackgroundColor3 = (opt == selected) and accentColor or BG_CONTROL
	b.Text = opt
	b.TextColor3 = (opt == selected) and Color3.new(1, 1, 1) or TEXT_DIM
	b.Font = Enum.Font.GothamBold
	b.TextSize = 10
	b.AutoButtonColor = false
	b.Parent = bar
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 5)
	buttons[opt] = b
	b.MouseButton1Click:Connect(function()
	if selected == opt then return end
	selected = opt
	for name, btn in buttons do
	local act = (name == selected)
	TweenService:Create(btn, tweenFast, {
	BackgroundColor3 = act and accentColor or BG_CONTROL,
	TextColor3 = act and Color3.new(1, 1, 1) or TEXT_DIM
	}):Play()
	end
	onChange(opt)
	end)
	end
	onAccentChanged(function(c)
	for name, btn in buttons do
	if name == selected then
	btn.BackgroundColor3 = c
	end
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
	if bgVideo then bgVideo:Play() end
	TweenService:Create(winScale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	TweenService:Create(window, tweenMed, { BackgroundTransparency = 0 }):Play()
	else
	bindPopup.Visible = false
	UI.ListeningBindCallback = nil
	local t = TweenService:Create(winScale, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.92 })
	TweenService:Create(window, TweenInfo.new(0.15), { BackgroundTransparency = 1 }):Play()
	t.Completed:Once(function()
	if not menuOpen then
	window.Visible = false
	if bgVideo then bgVideo:Pause() end
	end
	end)
	t:Play()
	end
	end
	return api
	end
	return UI