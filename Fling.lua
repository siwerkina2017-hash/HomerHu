--!strict
local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local Config = require(script.Parent:WaitForChild("Config"))

local Fling = {}

local preConn: RBXScriptConnection? = nil
local postConn: RBXScriptConnection? = nil
local noclipConn: RBXScriptConnection? = nil
local savedCollide: { [BasePart]: boolean } = {}
local anchorCF: CFrame? = nil
local anchorVel: Vector3 = Vector3.zero
local syncCallback: ((boolean) -> ())? = nil

local function getParts(): (BasePart?, Humanoid?)
	local char = player.Character
	if not char then return nil, nil end
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char:FindFirstChildOfClass("Humanoid")
	return hrp, hum
end

local function restoreCollisions()
	for part, orig in savedCollide do
		if part and part.Parent then
			part.CanCollide = orig
		end
	end
	table.clear(savedCollide)
end

function Fling.Cleanup()
	if preConn then preConn:Disconnect(); preConn = nil end
	if postConn then postConn:Disconnect(); postConn = nil end
	if noclipConn then noclipConn:Disconnect(); noclipConn = nil end
	anchorCF = nil
	restoreCollisions()
end

function Fling.BindUI(cb: (boolean) -> ())
	syncCallback = cb
end

function Fling.SetEnabled(state: boolean)
	if Config.Fling_Enabled == state then return end
	Config.Fling_Enabled = state
	if syncCallback then syncCallback(state) end

	local char = player.Character
	local hrp, hum = getParts()

	if state and char and hrp and hum then
		Fling.Cleanup()
		hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
		hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
		hum.AutoRotate = false

		-- Полный NoClip всех частей, чтобы не застревать в полу/стенах и не получать отдачу
		noclipConn = RunService.Stepped:Connect(function()
			local c = player.Character
			if not c then return end
			for _, inst in c:GetDescendants() do
				if inst:IsA("BasePart") then
					if savedCollide[inst] == nil then
						savedCollide[inst] = inst.CanCollide
					end
					if Config.Fling_NoClip then
						inst.CanCollide = false
					end
				end
			end
		end)

		-- До шага физики: фиксируем безопасную позицию и подаём вращательный импульс без выброса вверх
		preConn = RunService.Heartbeat:Connect(function()
			local root, humanoid = getParts()
			if not root or not humanoid or humanoid.Health <= 0 then
				Fling.SetEnabled(false)
				return
			end

			anchorCF = root.CFrame
			anchorVel = root.AssemblyLinearVelocity

			-- Ограничиваем вертикальную скорость, чтобы движок не засчитал смертельное падение
			local safeVel = Vector3.new(
				math.clamp(anchorVel.X, -250, 250),
				math.clamp(anchorVel.Y, -60, 60),
				math.clamp(anchorVel.Z, -250, 250)
			)

			local p = Config.Fling_Power
			root.AssemblyLinearVelocity = safeVel + Vector3.new(0, 0.1, 0)
			root.AssemblyAngularVelocity = Vector3.new(p, p, p)
		end)

		-- После шага физики: возвращаем координаты и гасим паразитный разгон от коллизий
		postConn = RunService.RenderStepped:Connect(function()
			local root = getParts()
			if not root or not anchorCF then return end
			root.CFrame = CFrame.new(anchorCF.Position) * root.CFrame.Rotation
			root.AssemblyLinearVelocity = Vector3.new(
				math.clamp(anchorVel.X, -250, 250),
				math.clamp(anchorVel.Y, -60, 60),
				math.clamp(anchorVel.Z, -250, 250)
			)
		end)
	else
		Fling.Cleanup()
		if hum then
			hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
			hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, true)
			if not Config.Fly_Enabled then
				hum.AutoRotate = true
			end
		end
		if hrp then
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.AssemblyAngularVelocity = Vector3.zero
		end
	end
end

return Fling
