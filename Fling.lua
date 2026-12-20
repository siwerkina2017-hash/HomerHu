--!strict
local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local Config = require(script.Parent:WaitForChild("Config"))

local Fling = {}

local hbConn: RBXScriptConnection? = nil
local rsConn: RBXScriptConnection? = nil
local stepConn: RBXScriptConnection? = nil
local savedCollide: { [BasePart]: boolean } = {}
local safeCF: CFrame? = nil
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
	if hbConn then hbConn:Disconnect(); hbConn = nil end
	if rsConn then rsConn:Disconnect(); rsConn = nil end
	if stepConn then stepConn:Disconnect(); stepConn = nil end
	safeCF = nil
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
		safeCF = hrp.CFrame

		-- Отключение коллизий тела (кроме HumanoidRootPart, который передаёт импульс касания)
		stepConn = RunService.Stepped:Connect(function()
			local c = player.Character
			if not c then return end
			for _, inst in c:GetDescendants() do
				if inst:IsA("BasePart") then
					if savedCollide[inst] == nil then
						savedCollide[inst] = inst.CanCollide
					end
					if Config.Fling_NoClip then
						if inst.Name == "HumanoidRootPart" then
							inst.CanCollide = true
						else
							inst.CanCollide = false
						end
					end
				end
			end
		end)

		-- Подача вращательного импульса с мгновенным возвратом координат
		hbConn = RunService.Heartbeat:Connect(function()
			local root, humanoid = getParts()
			if not root or not humanoid or humanoid.Health <= 0 then
				Fling.SetEnabled(false)
				return
			end

			-- Если включён полёт, берём текущую позицию полёта как опорную; иначе — последнюю безопасную
			local currentPos = root.Position
			if safeCF then
				local drift = (currentPos - safeCF.Position).Magnitude
				-- Защита от выброса: если физика откинула дальше 25 стадов за кадр — возвращаем на место
				if drift > 25 then
					root.CFrame = safeCF
					currentPos = safeCF.Position
				end
			end
			safeCF = CFrame.new(currentPos) * root.CFrame.Rotation

			-- Гасим линейный разгон (иначе при касании унесёт в небо)
			local curVel = root.AssemblyLinearVelocity
			if curVel.Magnitude > 120 then
				root.AssemblyLinearVelocity = Vector3.zero
			else
				root.AssemblyLinearVelocity = Vector3.new(curVel.X, math.clamp(curVel.Y, -35, 35), curVel.Z)
			end

			-- Подаём вращение только по оси Y + небольшой наклон (меньше паразитного подброса вверх)
			local p = Config.Fling_Power
			root.AssemblyAngularVelocity = Vector3.new(p * 0.25, p, p * 0.25)
		end)

		-- Визуальная стабилизация и страховка позиции перед рендером кадра
		rsConn = RunService.RenderStepped:Connect(function()
			local root = getParts()
			if not root or not safeCF then return end
			if root.AssemblyLinearVelocity.Magnitude > 120 then
				root.AssemblyLinearVelocity = Vector3.zero
				root.CFrame = safeCF
			end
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
			if safeCF then
				hrp.CFrame = CFrame.new(hrp.Position)
			end
		end
	end
end

return Fling
