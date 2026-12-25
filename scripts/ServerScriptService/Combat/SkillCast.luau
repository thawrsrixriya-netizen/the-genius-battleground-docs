--!strict
-- Shared by skills: holds the user still and waits through a wind-up that any hit cancels. Server only.

local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local AttackPose = require(ServerScriptService.Combat.AttackPose)
local MoveSpeed = require(ServerScriptService.Combat.MoveSpeed)
local Ragdoll = require(ServerScriptService.Combat.Ragdoll)
local Stun = require(ServerScriptService.Combat.Stun)

-- Functions given to it run when the skill is over, also after an error
export type Defer = (() -> ()) -> ()

local SkillCast = {}

function SkillCast.IsAlive(character: Model): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil
		and humanoid.Health > 0
		and character:IsDescendantOf(Workspace)
		and character:FindFirstChild("HumanoidRootPart") ~= nil
end

-- Waits until the time is over. Returns false as soon as the condition is no longer true.
function SkillCast.WaitWhile(seconds: number, condition: () -> boolean): boolean
	local endsAt = os.clock() + seconds
	while os.clock() < endsAt do
		if not condition() then
			return false
		end
		RunService.Heartbeat:Wait()
	end
	return condition()
end

-- The user can neither move, turn nor jump. In the air they fall straight down, as gravity is left alone. Ends through defer.
-- Returns where the user faces, as a rotation, and the Attachment that holds the LinearVelocity and AlignOrientation, for a
-- skill that moves or turns its user. look makes the user face another way than now. Constraints also work on players, who simulate their own body.
function SkillCast.Freeze(character: Model, defer: Defer, look: Vector3?): (CFrame, Attachment)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart
	local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid

	-- Just after a dash the client knows better where it faces
	local flat = (look or (AttackPose.Get(character) or root.CFrame).LookVector) * Vector3.new(1, 0, 1)
	local facing = CFrame.lookAlong(Vector3.zero, if flat.Magnitude > 0.01 then flat else -Vector3.zAxis)
	MoveSpeed.Set(humanoid, "Skill", 0)

	local attachment = Instance.new("Attachment")
	attachment.Name = "SkillFreeze"
	local stop = Instance.new("LinearVelocity")
	stop.Attachment0 = attachment
	stop.RelativeTo = Enum.ActuatorRelativeTo.World
	stop.ForceLimitsEnabled = false
	-- Only stops horizontal movement
	stop.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	stop.PrimaryTangentAxis = Vector3.xAxis
	stop.SecondaryTangentAxis = Vector3.zAxis
	stop.PlaneVelocity = Vector2.zero
	stop.Parent = attachment
	local turn = Instance.new("AlignOrientation")
	turn.Mode = Enum.OrientationAlignmentMode.OneAttachment
	turn.Attachment0 = attachment
	turn.RigidityEnabled = true
	turn.CFrame = facing.Rotation
	turn.Parent = attachment
	attachment.Parent = root

	defer(function()
		attachment:Destroy()
		MoveSpeed.Set(humanoid, "Skill", nil)
	end)
	return facing, attachment
end

-- Waits for the wind-up. Returns false as soon as the user loses health, is stunned, is knocked down or dies.
function SkillCast.WindUp(character: Model, seconds: number): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
	local lastHealth = humanoid.Health
	return SkillCast.WaitWhile(seconds, function()
		local wasHit = humanoid.Health < lastHealth
		lastHealth = humanoid.Health
		return not wasHit
			and SkillCast.IsAlive(character)
			and not Stun.IsStunned(character)
			and not Ragdoll.IsDown(character)
	end)
end

return SkillCast
