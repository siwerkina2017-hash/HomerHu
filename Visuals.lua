--!strict
local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local Config = require(script.Parent:WaitForChild("Config"))
local MM2    = require(script.Parent:WaitForChild("MM2"))

local Visuals = {}

local R15_LINKS: { { string } } = {
	{"Head", "UpperTorso"}, {"UpperTorso", "LowerTorso"},
	{"UpperTorso", "LeftUpperArm"}, {"LeftUpperArm", "LeftLowerArm"}, {"LeftLowerArm", "LeftHand"},
	{"UpperTorso", "RightUpperArm"}, {"RightUpperArm", "RightLowerArm"}, {"RightLowerArm", "RightHand"},
	{"LowerTorso", "LeftUpperLeg"}, {"LeftUpperLeg", "LeftLowerLeg"}, {"LeftLowerLeg", "LeftFoot"},
	{"LowerTorso", "RightUpperLeg"}, {"RightUpperLeg", "RightLowerLeg"}, {"RightLowerLeg", "RightFoot"},
}

local R6_LINKS: { { string } } = {
	{"Head", "Torso"},
	{"Torso", "Left Arm"}, {"Torso", "Right Arm"},
	{"Torso", "Left Leg"}, {"Torso", "Right Leg"},
}

type CharCache = {
	char: Model,
	hrp: BasePart,
	head: BasePart,
	hum: Humanoid,
	jointPairs: { { BasePart } },
}

type ESPVisual = {
	container: Frame,
	box: Frame,
	boxStroke: UIStroke,
	hpBg: Frame,
	hpFill: Frame,
	nameTag: TextLabel,
	tracer: Frame,
	bones: { Frame },
	highlight: Highlight,
	charCache: CharCache?,
}

local visuals: { [Player]: ESPVisual } = {}
local espLayer: Folder? = nil
local renderConn: RBXScriptConnection? = nil

local gunHighlight: Highlight? = nil
local gunLabel: TextLabel? = nil
local lastTextTick = 0.0

local function getMyHrp(): BasePart?
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function destroyVisual(p: Player)
	local v = visuals[p]
	if v then
		v.container:Destroy()
		v.highlight:Destroy()
		visuals[p] = nil
	end
end

local function getCharCache(vis: ESPVisual, char: Model): CharCache?
	if vis.charCache and vis.charCache.char == char and vis.charCache.hrp.Parent == char then
		return vis.charCache
	end

	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local head = char:FindFirstChild("Head") :: BasePart?
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hrp or not head or not hum then
		vis.charCache = nil
		return nil
	end

	local links = (hum.RigType == Enum.HumanoidRigType.R15) and R15_LINKS or R6_LINKS
	local jointPairs: { { BasePart } } = {}
	for _, pair in ipairs(links) do
		local pA = char:FindFirstChild(pair[1]) :: BasePart?
		local pB = char:FindFirstChild(pair[2]) :: BasePart?
		if pA and pB then
			table.insert(jointPairs, { pA, pB })
		end
	end

	local cache: CharCache = {
		char = char,
		hrp = hrp,
		head = head,
		hum = hum,
		jointPairs = jointPairs,
	}
	vis.charCache = cache
	return cache
end

local function getOrCreateVisual(p: Player): ESPVisual
	if visuals[p] then return visuals[p] end

	local container = Instance.new("Frame")
	container.Size = UDim2.new(1, 0, 1, 0)
	container.BackgroundTransparency = 1
	container.Visible = false
	container.Parent = espLayer

	local box = Instance.new("Frame")
	box.BackgroundTransparency = 1
	box.BorderSizePixel = 0
	box.Parent = container

	local boxStroke = Instance.new("UIStroke")
	boxStroke.Thickness = 1.5
	boxStroke.Color = Config.GetAccentColor()
	boxStroke.Parent = box

	local hpBg = Instance.new("Frame")
	hpBg.BackgroundColor3 = Color3.fromRGB(12, 14, 18)
	hpBg.BackgroundTransparency = 0.25
	hpBg.BorderSizePixel = 0
	hpBg.Parent = container

	local hpFill = Instance.new("Frame")
	hpFill.AnchorPoint = Vector2.new(0, 1)
	hpFill.Position = UDim2.new(0, 0, 1, 0)
	hpFill.Size = UDim2.new(1, 0, 1, 0)
	hpFill.BackgroundColor3 = Color3.fromRGB(70, 235, 115)
	hpFill.BorderSizePixel = 0
	hpFill.Parent = hpBg

	local nameTag = Instance.new("TextLabel")
	nameTag.Size = UDim2.new(0, 260, 0, 16)
	nameTag.AnchorPoint = Vector2.new(0.5, 1)
	nameTag.BackgroundTransparency = 1
	nameTag.TextColor3 = Color3.new(1, 1, 1)
	nameTag.TextStrokeTransparency = 0.35
	nameTag.Font = Enum.Font.GothamBold
	nameTag.TextSize = 11
	nameTag.Parent = container

	local tracer = Instance.new("Frame")
	tracer.AnchorPoint = Vector2.new(0.5, 0.5)
	tracer.BorderSizePixel = 0
	tracer.Visible = false
	tracer.Parent = container

	local bones: { Frame } = {}
	for i = 1, 14 do
		local line = Instance.new("Frame")
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.BorderSizePixel = 0
		line.BackgroundColor3 = Config.GetAccentColor()
		line.Visible = false
		line.Parent = container
		bones[i] = line
	end

	local hl = Instance.new("Highlight")
	hl.Name = "MM2_RoleHighlight"
	hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	hl.FillTransparency = 0.55
	hl.OutlineTransparency = 0.0
	hl.Enabled = false
	hl.Parent = espLayer

	local vis: ESPVisual = {
		container = container,
		box = box,
		boxStroke = boxStroke,
		hpBg = hpBg,
		hpFill = hpFill,
		nameTag = nameTag,
		tracer = tracer,
		bones = bones,
		highlight = hl,
		charCache = nil,
	}
	visuals[p] = vis
	return vis
end

local function drawLine2D(line: Frame, v1: Vector2, v2: Vector2, col: Color3, thickness: number)
	local dx = v2.X - v1.X
	local dy = v2.Y - v1.Y
	local len = math.sqrt(dx * dx + dy * dy)
	if len < 1 then
		if line.Visible then line.Visible = false end
		return
	end
	line.Position = UDim2.fromOffset((v1.X + v2.X) * 0.5, (v1.Y + v2.Y) * 0.5)
	line.Size = UDim2.fromOffset(len, thickness)
	line.Rotation = math.deg(math.atan2(dy, dx))
	line.BackgroundColor3 = col
	if not line.Visible then line.Visible = true end
end

local function drawBone(line: Frame, a: Vector3, b: Vector3, col: Color3)
	local p1, vis1 = camera:WorldToViewportPoint(a)
	local p2, vis2 = camera:WorldToViewportPoint(b)
	if not vis1 or not vis2 or p1.Z <= 0 or p2.Z <= 0 then
		if line.Visible then line.Visible = false end
		return
	end
	drawLine2D(line, Vector2.new(p1.X, p1.Y), Vector2.new(p2.X, p2.Y), col, 1.5)
end

local function getTracerStart(myHrp: BasePart?): Vector2
	local vpSize = camera.ViewportSize
	local mode = Config.MM2_TracerOrigin
	if mode == "Crosshair" then
		return Vector2.new(vpSize.X * 0.5, vpSize.Y * 0.5)
	elseif mode == "Character" and myHrp then
		local p2d, onScr = camera:WorldToViewportPoint(myHrp.Position)
		if onScr and p2d.Z > 0 then
			return Vector2.new(p2d.X, p2d.Y)
		end
	end
	return Vector2.new(vpSize.X * 0.5, vpSize.Y)
end

function Visuals.Init(parentGui: ScreenGui)
	if renderConn then renderConn:Disconnect() end
	local layer = Instance.new("Folder")
	layer.Name = "ESP_OVERLAY"
	layer.Parent = parentGui
	espLayer = layer

	local gHl = Instance.new("Highlight")
	gHl.Name = "MM2_GunDrop_HL"
	gHl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	gHl.FillColor = Color3.fromRGB(255, 210, 50)
	gHl.OutlineColor = Color3.new(1, 1, 1)
	gHl.FillTransparency = 0.25
	gHl.OutlineTransparency = 0
	gHl.Enabled = false
	gHl.Parent = layer
	gunHighlight = gHl

	local gLbl = Instance.new("TextLabel")
	gLbl.Size = UDim2.new(0, 180, 0, 18)
	gLbl.AnchorPoint = Vector2.new(0.5, 0.5)
	gLbl.BackgroundTransparency = 1
	gLbl.TextColor3 = Color3.fromRGB(255, 215, 60)
	gLbl.TextStrokeTransparency = 0.25
	gLbl.Font = Enum.Font.GothamBlack
	gLbl.TextSize = 12
	gLbl.Visible = false
	gLbl.Parent = layer
	gunLabel = gLbl

	Players.PlayerRemoving:Connect(destroyVisual)

	renderConn = RunService.RenderStepped:Connect(function()
		local generalOn = Config.ESP_Enabled
		local mm2On = Config.MM2_ESP_Enabled

		if not generalOn and not mm2On then
			for _, v in visuals do
				if v.container.Visible then v.container.Visible = false end
				if v.highlight.Enabled then v.highlight.Enabled = false end
			end
			if gunHighlight and gunHighlight.Enabled then gunHighlight.Enabled = false end
			if gunLabel and gunLabel.Visible then gunLabel.Visible = false end
			return
		end

		local now = tick()
		local updateText = (now - lastTextTick) >= 0.15
		if updateText then lastTextTick = now end

		local myHrp = getMyHrp()

		-- 1. GunDrop
		if gunHighlight and gunLabel then
			local drop = (mm2On and Config.MM2_GunDrop_ESP) and MM2.FindGunDrop() or nil
			if drop then
				gunHighlight.Adornee = drop
				if not gunHighlight.Enabled then gunHighlight.Enabled = true end
				local pos2D, onScr = camera:WorldToViewportPoint(drop.Position + Vector3.new(0, 1.2, 0))
				if onScr and pos2D.Z > 0 then
					gunLabel.Position = UDim2.fromOffset(pos2D.X, pos2D.Y)
					if updateText then
						local d = myHrp and math.floor((drop.Position - myHrp.Position).Magnitude) or 0
						gunLabel.Text = string.format("[GUN DROP] %dm", d)
					end
					if not gunLabel.Visible then gunLabel.Visible = true end
				elseif gunLabel.Visible then
					gunLabel.Visible = false
				end
			else
				if gunHighlight.Enabled then gunHighlight.Enabled = false end
				if gunLabel.Visible then gunLabel.Visible = false end
			end
		end

		local baseAccent = Config.GetAccentColor()
		local tracerStart = getTracerStart(myHrp)

		for _, target in Players:GetPlayers() do
			if target == player then continue end
			local vis = getOrCreateVisual(target)
			local char = target.Character
			local cCache = char and getCharCache(vis, char) or nil

			if not cCache or cCache.hum.Health <= 0 then
				if vis.container.Visible then vis.container.Visible = false end
				if vis.highlight.Enabled then vis.highlight.Enabled = false end
				continue
			end

			local dist = myHrp and (cCache.hrp.Position - myHrp.Position).Magnitude or 0
			if dist > Config.ESP_MaxDist then
				if vis.container.Visible then vis.container.Visible = false end
				if vis.highlight.Enabled then vis.highlight.Enabled = false end
				continue
			end

			local roleInfo = mm2On and MM2.GetRole(target) or nil
			local showByMM2 = roleInfo ~= nil and MM2.ShouldRender(roleInfo)

			if showByMM2 and roleInfo and Config.MM2_Highlight then
				if vis.highlight.Adornee ~= cCache.char then vis.highlight.Adornee = cCache.char end
				vis.highlight.FillColor = roleInfo.color
vis.highlight.OutlineColor = roleInfo.color
vis.highlight.FillTransparency = math.clamp(Config.MM2_ChamsAlpha / 100, 0, 1)
if not vis.highlight.Enabled then vis.highlight.Enabled = true end
elseif vis.highlight.Enabled then
vis.highlight.Enabled = false
end
if not generalOn and not showByMM2 then
if vis.container.Visible then vis.container.Visible = false end
continue
end
local top2D, onTop = camera:WorldToViewportPoint(cCache.head.Position + Vector3.new(0, 0.65, 0))
local bot2D, onBot = camera:WorldToViewportPoint(cCache.hrp.Position - Vector3.new(0, 3.0, 0))
if (not onTop and not onBot) or top2D.Z <= 0 then
if vis.container.Visible then vis.container.Visible = false end
continue
end
local drawColor = (showByMM2 and roleInfo) and roleInfo.color or baseAccent
if not vis.container.Visible then vis.container.Visible = true end
local h = math.max(math.abs(bot2D.Y - top2D.Y), 10)
local w = h * 0.58
local leftX = top2D.X - w * 0.5
local topY = top2D.Y
local showBox = (generalOn and Config.ESP_Box) or (showByMM2 and Config.MM2_RoleBox)
if vis.box.Visible ~= showBox then vis.box.Visible = showBox end
if showBox then
vis.box.Position = UDim2.fromOffset(leftX, topY)
vis.box.Size = UDim2.fromOffset(w, h)
vis.boxStroke.Color = drawColor
end
local showHp = generalOn and Config.ESP_Health
if vis.hpBg.Visible ~= showHp then vis.hpBg.Visible = showHp end
if showHp then
local hpFrac = math.clamp(cCache.hum.Health / math.max(cCache.hum.MaxHealth, 1), 0, 1)
vis.hpBg.Position = UDim2.fromOffset(leftX - 6, topY)
vis.hpBg.Size = UDim2.fromOffset(3, h)
vis.hpFill.Size = UDim2.new(1, 0, hpFrac, 0)
if updateText then
vis.hpFill.BackgroundColor3 = Color3.fromHSV(hpFrac * 0.33, 0.85, 0.95)
end
end
local showNames = (generalOn and Config.ESP_Names) or (showByMM2 and Config.MM2_RoleNames)
if vis.nameTag.Visible ~= showNames then vis.nameTag.Visible = showNames end
if showNames then
vis.nameTag.Position = UDim2.fromOffset(top2D.X, topY - 3)
if updateText then
if showByMM2 and roleInfo then
vis.nameTag.TextColor3 = roleInfo.color
vis.nameTag.Text = string.format("[%s] %s [%dm]", roleInfo.role, target.DisplayName, math.floor(dist))
else
vis.nameTag.TextColor3 = Color3.new(1, 1, 1)
vis.nameTag.Text = string.format("%s [%dm]", target.DisplayName, math.floor(dist))
end
end
end
if showByMM2 and roleInfo and Config.MM2_Tracers and roleInfo.role ~= "INNOCENT" then
local targetEnd = (Config.MM2_TracerOrigin == "Crosshair")
and Vector2.new((top2D.X + bot2D.X) * 0.5, (top2D.Y + bot2D.Y) * 0.5)
or Vector2.new(bot2D.X, bot2D.Y)
drawLine2D(vis.tracer, tracerStart, targetEnd, roleInfo.color, 1.3)
elseif vis.tracer.Visible then
vis.tracer.Visible = false
end
if generalOn and Config.ESP_Skeleton then
local pairsList = cCache.jointPairs
for i = 1, 14 do
local bone = vis.bones[i]
local pair = pairsList[i]
if pair and pair[1].Parent and pair[2].Parent then
drawBone(bone, pair[1].Position, pair[2].Position, drawColor)
elseif bone.Visible then
bone.Visible = false
end
end
else
for i = 1, 14 do
if vis.bones[i].Visible then vis.bones[i].Visible = false end
end
end
end
end)
end
return Visuals