--!strict
local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local Config = require(script.Parent:WaitForChild("Config"))

local Flight = {}

local moveConn: RBXScriptConnection? = nil
local linearVel: LinearVelocity? = nil
local alignOri: AlignOrientation? = nil
local flyAtt: Attachment? = nil
local syncCallback: ((boolean) -> ())? = nil

local function getParts(): (BasePart?, Humanoid?)
	local char = player.Character
	if not char then return nil, nil end
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char:FindFirstChildOfClass("Humanoid")
	return hrp, hum
end

local function getDirection(): Vector3
	local dir = Vector3.zero
	local cf = camera.CFrame
	if UserInputService:IsKeyDown(Enum.KeyCode.W) then dir += cf.LookVector end
	if UserInputService:IsKeyDown(Enum.KeyCode.S) then dir -= cf.LookVector end
	if UserInputService:IsKeyDown(Enum.KeyCode.D) then dir += cf.RightVector end
	if UserInputService:IsKeyDown(Enum.KeyCode.A) then dir -= cf.RightVector end
	if UserInputService:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.yAxis end
	if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then dir -= Vector3.yAxis end
	return dir.Magnitude > 0 and dir.Unit or Vector3.zero
end

function Flight.Cleanup()
	if moveConn then moveConn:Disconnect(); moveConn = nil end
	if linearVel then linearVel:Destroy(); linearVel = nil end
	if alignOri then alignOri:Destroy(); alignOri = nil end
	if flyAtt then flyAtt:Destroy(); flyAtt = nil end
end

function Flight.BindUI(cb: (boolean) -> ())
	syncCallback = cb
end

function Flight.SetEnabled(state: boolean)
	if Config.Fly_Enabled == state then return end
	Config.Fly_Enabled = state
	if syncCallback then syncCallback(state) end

	local hrp, hum = getParts()
	if state and hrp and hum then
		Flight.Cleanup()
		hum.AutoRotate = false
		hum.PlatformStand = true

		local att = Instance.new("Attachment")
		att.Name = "HomerFlyAtt"
		att.Parent = hrp
		flyAtt = att

		local lv = Instance.new("LinearVelocity")
		lv.Name = "HomerFlyVel"
		lv.Attachment0 = att
		lv.RelativeTo = Enum.ActuatorRelativeTo.World
		lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
		lv.ForceLimitsEnabled = true
		lv.ForceLimitMode = Enum.ForceLimitMode.Magnitude
		lv.MaxForce = 1e6
		lv.VectorVelocity = Vector3.zero
		lv.Parent = hrp
		linearVel = lv

		local ao = Instance.new("AlignOrientation")
		ao.Name = "HomerFlyOri"
		ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
		ao.Attachment0 = att
		ao.RigidityEnabled = true
		ao.Responsiveness = 200
		ao.CFrame = camera.CFrame.Rotation
		ao.Parent = hrp
		alignOri = ao

		moveConn = RunService.Heartbeat:Connect(function()
			local root, humanoid = getParts()
			if not root or not humanoid or humanoid.Health <= 0 or not linearVel then
				Flight.SetEnabled(false)
				return
			end

			local speed = tonumber(Config.Speed) or 60
			local targetVel = getDirection() * speed

			linearVel.MaxForce = 1e6
			linearVel.VectorVelocity = targetVel
			root.AssemblyLinearVelocity = targetVel

			if alignOri then
				alignOri.CFrame = camera.CFrame.Rotation
			end
		end)
	else
		Flight.Cleanup()
		if hrp then
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.AssemblyAngularVelocity = Vector3.zero
			local pos = hrp.Position
			local flatLook = Vector3.new(camera.CFrame.LookVector.X, 0, camera.CFrame.LookVector.Z)
			hrp.CFrame = flatLook.Magnitude > 0.01 and CFrame.lookAt(pos, pos + flatLook) or CFrame.new(pos)
		end
		if hum then
			hum.PlatformStand = false
			hum.AutoRotate = true
			hum:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end
end

return Flight
