--!strict
local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local Config = require(script.Parent:WaitForChild("Config"))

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
	bones: { Frame },
}

local visuals: { [Player]: ESPVisual } = {}
local espLayer: Folder? = nil
local renderConn: RBXScriptConnection? = nil

local function getMyHrp(): BasePart?
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function destroyVisual(p: Player)
	local v = visuals[p]
	if v then
		v.container:Destroy()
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
	nameTag.Size = UDim2.new(0, 180, 0, 16)
	nameTag.AnchorPoint = Vector2.new(0.5, 1)
	nameTag.BackgroundTransparency = 1
	nameTag.TextColor3 = Color3.new(1, 1, 1)
	nameTag.TextStrokeTransparency = 0.35
	nameTag.Font = Enum.Font.GothamBold
	nameTag.TextSize = 11
	nameTag.Parent = container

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

	local vis: ESPVisual = {
		container = container,
		box = box,
		boxStroke = boxStroke,
		hpBg = hpBg,
		hpFill = hpFill,
		nameTag = nameTag,
		bones = bones,
	}
	visuals[p] = vis
	return vis
end

local function drawBone(line: Frame, a: Vector3, b: Vector3, col: Color3)
	local p1, vis1 = camera:WorldToViewportPoint(a)
	local p2, vis2 = camera:WorldToViewportPoint(b)
	if not vis1 or not vis2 or p1.Z <= 0 or p2.Z <= 0 then
		line.Visible = false
		return
	end
	local v1 = Vector2.new(p1.X, p1.Y)
	local v2 = Vector2.new(p2.X, p2.Y)
	local diff = v2 - v1
	local len = diff.Magnitude
	if len < 1 then
		line.Visible = false
		return
	end
	line.Position = UDim2.fromOffset((v1.X + v2.X) * 0.5, (v1.Y + v2.Y) * 0.5)
	line.Size = UDim2.fromOffset(len, 1.5)
	line.Rotation = math.deg(math.atan2(diff.Y, diff.X))
	line.BackgroundColor3 = col
	line.Visible = true
end

function Visuals.Init(parentGui: ScreenGui)
	if renderConn then renderConn:Disconnect() end
	local layer = Instance.new("Folder")
	layer.Name = "ESP_OVERLAY"
	layer.Parent = parentGui
	espLayer = layer

	Players.PlayerRemoving:Connect(destroyVisual)

	renderConn = RunService.RenderStepped:Connect(function()
		if not Config.ESP_Enabled then
			for _, v in visuals do v.container.Visible = false end
			return
		end

		local myHrp = getMyHrp()
		local accent = Config.GetAccentColor()

		for _, target in Players:GetPlayers() do
			if target == player then continue end
			local vis = getOrCreateVisual(target)
			local char = target.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			local head = char and char:FindFirstChild("Head") :: BasePart?
			local hum = char and char:FindFirstChildOfClass("Humanoid")

			if not char or not hrp or not head or not hum or hum.Health <= 0 then
				vis.container.Visible = false
				continue
			end

			local dist = myHrp and (hrp.Position - myHrp.Position).Magnitude or 0
			if dist > Config.ESP_MaxDist then
				vis.container.Visible = false
				continue
			end

			local top2D, onTop = camera:WorldToViewportPoint(head.Position + Vector3.new(0, 0.65, 0))
			local bot2D, onBot = camera:WorldToViewportPoint(hrp.Position - Vector3.new(0, 3.0, 0))
			if (not onTop and not onBot) or top2D.Z <= 0 then
				vis.container.Visible = false
				continue
			end

			vis.container.Visible = true
			local h = math.max(math.abs(bot2D.Y - top2D.Y), 10)
			local w = h * 0.58
			local leftX = top2D.X - w * 0.5
			local topY = top2D.Y

			vis.box.Visible = Config.ESP_Box
			if Config.ESP_Box then
				vis.box.Position = UDim2.fromOffset(leftX, topY)
				vis.box.Size = UDim2.fromOffset(w, h)
				vis.boxStroke.Color = accent
			end

			vis.hpBg.Visible = Config.ESP_Health
			if Config.ESP_Health then
				local hpFrac = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
				vis.hpBg.Position = UDim2.fromOffset(leftX - 6, topY)
				vis.hpBg.Size = UDim2.fromOffset(3, h)
				vis.hpFill.Size = UDim2.new(1, 0, hpFrac, 0)
				vis.hpFill.BackgroundColor3 = Color3.fromHSV(hpFrac * 0.33, 0.85, 0.95)
			end

			vis.nameTag.Visible = Config.ESP_Names
			if Config.ESP_Names then
				vis.nameTag.Position = UDim2.fromOffset(top2D.X, topY - 3)
				vis.nameTag.Text = string.format("%s [%dm]", target.DisplayName, math.floor(dist))
			end

			if Config.ESP_Skeleton then
				local links = (hum.RigType == Enum.HumanoidRigType.R15) and R15_LINKS or R6_LINKS
				for i, bone in ipairs(vis.bones) do
					local pair = links[i]
					if pair then
						local pA = char:FindFirstChild(pair[1]) :: BasePart?
						local pB = char:FindFirstChild(pair[2]) :: BasePart?
						if pA and pB then
							drawBone(bone, pA.Position, pB.Position, accent)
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
