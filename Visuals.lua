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
}

local visuals: { [Player]: ESPVisual } = {}
local espLayer: Folder? = nil
local renderConn: RBXScriptConnection? = nil

local gunHighlight: Highlight? = nil
local gunLabel: TextLabel? = nil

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
	}
	visuals[p] = vis
	return vis
end

local function drawLine2D(line: Frame, v1: Vector2, v2: Vector2, col: Color3, thickness: number)
	local diff = v2 - v1
	local len = diff.Magnitude
	if len < 1 then
		line.Visible = false
		return
	end
	line.Position = UDim2.fromOffset((v1.X + v2.X) * 0.5, (v1.Y + v2.Y) * 0.5)
	line.Size = UDim2.fromOffset(len, thickness)
	line.Rotation = math.deg(math.atan2(diff.Y, diff.X))
	line.BackgroundColor3 = col
	line.Visible = true
end

local function drawBone(line: Frame, a: Vector3, b: Vector3, col: Color3)
	local p1, vis1 = camera:WorldToViewportPoint(a)
	local p2, vis2 = camera:WorldToViewportPoint(b)
	if not vis1 or not vis2 or p1.Z <= 0 or p2.Z <= 0 then
		line.Visible = false
		return
	end
	drawLine2D(line, Vector2.new(p1.X, p1.Y), Vector2.new(p2.X, p2.Y), col, 1.5)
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
		local myHrp = getMyHrp()

		-- 1. Подсветка упавшего пистолета (GunDrop)
		if gunHighlight and gunLabel then
			local drop = (mm2On and Config.MM2_GunDrop_ESP) and MM2.FindGunDrop() or nil
			if drop then
				gunHighlight.Adornee = drop
				gunHighlight.Enabled = true
				local pos2D, onScr = camera:WorldToViewportPoint(drop.Position + Vector3.new(0, 1.2, 0))
				if onScr and pos2D.Z > 0 then
					local d = myHrp and math.floor((drop.Position - myHrp.Position).Magnitude) or 0
					gunLabel.Position = UDim2.fromOffset(pos2D.X, pos2D.Y)
					gunLabel.Text = string.format("[GUN DROP] %dm", d)
					gunLabel.Visible = true
				else
					gunLabel.Visible = false
				end
			else
				gunHighlight.Enabled = false
				gunLabel.Visible = false
			end
		end

		if not generalOn and not mm2On then
			for _, v in visuals do
				v.container.Visible = false
				v.highlight.Enabled = false
			end
			return
		end

		local baseAccent = Config.GetAccentColor()
		local vpSize = camera.ViewportSize
		local screenBottom = Vector2.new(vpSize.X * 0.5, vpSize.Y)

		for _, target in Players:GetPlayers() do
			if target == player then continue end
			local vis = getOrCreateVisual(target)
			local char = target.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			local head = char and char:FindFirstChild("Head") :: BasePart?
			local hum = char and char:FindFirstChildOfClass("Humanoid")

			if not char or not hrp or not head or not hum or hum.Health <= 0 then
				vis.container.Visible = false
				vis.highlight.Enabled = false
				continue
			end

			local dist = myHrp and (hrp.Position - myHrp.Position).Magnitude or 0
			if dist > Config.ESP_MaxDist then
				vis.container.Visible = false
				vis.highlight.Enabled = false
				continue
			end

			local roleInfo = mm2On and MM2.GetRole(target) or nil
			local showByMM2 = roleInfo ~= nil and MM2.ShouldRender(roleInfo)

			if showByMM2 and roleInfo and Config.MM2_Highlight then
				vis.highlight.Adornee = char
				vis.highlight.FillColor = roleInfo.color
				vis.highlight.OutlineColor = roleInfo.color
				vis.highlight.FillTransparency = math.clamp(Config.MM2_ChamsAlpha / 100, 0, 1)
				vis.highlight.Enabled = true
			else
				vis.highlight.Enabled = false
			end

			if not generalOn and not showByMM2 then
				vis.container.Visible = false
				continue
			end

			local top2D, onTop = camera:WorldToViewportPoint(head.Position + Vector3.new(0, 0.65, 0))
			local bot2D, onBot = camera:WorldToViewportPoint(hrp.Position - Vector3.new(0, 3.0, 0))
			if (not onTop and not onBot) or top2D.Z <= 0 then
				vis.container.Visible = false
				continue
			end

			local drawColor = (showByMM2 and roleInfo) and roleInfo.color or baseAccent

			vis.container.Visible = true
			local h = math.max(math.abs(bot2D.Y - top2D.Y), 10)
			local w = h * 0.58
			local leftX = top2D.X - w * 0.5
			local topY = top2D.Y

			local showBox = (generalOn and Config.ESP_Box) or (showByMM2 and Config.MM2_RoleBox)
			vis.box.Visible = showBox
			if showBox then
				vis.box.Position = UDim2.fromOffset(leftX, topY)
				vis.box.Size = UDim2.fromOffset(w, h)
				vis.boxStroke.Color = drawColor
			end

			vis.hpBg.Visible = generalOn and Config.ESP_Health
			if vis.hpBg.Visible then
				local hpFrac = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
				vis.hpBg.Position = UDim2.fromOffset(leftX - 6, topY)
				vis.hpBg.Size = UDim2.fromOffset(3, h)
				vis.hpFill.Size = UDim2.new(1, 0, hpFrac, 0)
				vis.hpFill.BackgroundColor3 = Color3.fromHSV(hpFrac * 0.33, 0.85, 0.95)
			end

			local showNames = (generalOn and Config.ESP_Names) or (showByMM2 and Config.MM2_RoleNames)
			vis.nameTag.Visible = showNames
			if showNames then
				vis.nameTag.Position = UDim2.fromOffset(top2D.X, topY - 3)
				if showByMM2 and roleInfo then
					vis.nameTag.TextColor3 = roleInfo.color
					vis.nameTag.Text = string.format("[%s] %s [%dm]", roleInfo.role, target.DisplayName, math.floor(dist))
				else
					vis.nameTag.TextColor3 = Color3.new(1, 1, 1)
					vis.nameTag.Text = string.format("%s [%dm]", target.DisplayName, math.floor(dist))
				end
			end

			-- Линии (Tracers) до Murderer и Sheriff/Hero
			if showByMM2 and roleInfo and Config.MM2_Tracers and roleInfo.role ~= "INNOCENT" then
				drawLine2D(vis.tracer, screenBottom, Vector2.new(bot2D.X, bot2D.Y), roleInfo.color, 1.3)
				else
				vis.tracer.Visible = false
				end
				if generalOn and Config.ESP_Skeleton then
				local links = (hum.RigType == Enum.HumanoidRigType.R15) and R15_LINKS or R6_LINKS
				for i, bone in ipairs(vis.bones) do
				local pair = links[i]
				if pair then
				local pA = char:FindFirstChild(pair[1]) :: BasePart?
				local pB = char:FindFirstChild(pair[2]) :: BasePart?
				if pA and pB then
				drawBone(bone, pA.Position, pB.Position, drawColor)
				else
				bone.Visible = false
				end
				else
				bone.Visible = false
				end
				end
				else
				for _, bone in ipairs(vis.bones) do bone.Visible = false end
				end
				end
				end)
				end
				return Visuals