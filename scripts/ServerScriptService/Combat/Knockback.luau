--!strict
-- Launches a character away, slams it down or throws it up: limp, stunned and lying for a while. Server only. Shared by every attack that knocks down.
-- Strength and times are in CombatConfig.Punch.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CombatConfig = require(ReplicatedStorage.Shared.CombatConfig)
local Ragdoll = require(ServerScriptService.Combat.Ragdoll)
local Stun = require(ServerScriptService.Combat.Stun)

local config = CombatConfig.Punch

local Knockback = {}

-- speed: studs per second. spinSpeed: radians per second, tips the body over in direction. duration: seconds.
local function push(target: Model, direction: Vector3, speed: Vector3, spinSpeed: number, duration: number)
	local root = target:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	local attachment = Instance.new("Attachment")
	attachment.Name = "KnockbackAttachment"
	attachment.Parent = root

	-- A short constraint instead of a velocity change: it also works on players, who simulate their own body
	local velocity = Instance.new("LinearVelocity")
	velocity.Attachment0 = attachment
	velocity.RelativeTo = Enum.ActuatorRelativeTo.World
	velocity.MaxForce = math.huge
	velocity.VectorVelocity = speed
	velocity.Parent = attachment

	-- Tips the body over, away from the attacker
	local spin = Instance.new("AngularVelocity")
	spin.Attachment0 = attachment
	spin.RelativeTo = Enum.ActuatorRelativeTo.World
	spin.MaxTorque = math.huge
	spin.AngularVelocity = Vector3.yAxis:Cross(direction) * spinSpeed
	spin.Parent = attachment
	Debris:AddItem(attachment, duration)
end

-- direction is a horizontal unit vector, away from the attacker. Check Ragdoll.IsGettingUp(target) before calling.
function Knockback.Launch(target: Model, direction: Vector3)
	Stun.Apply(target, config.KnockdownTime)
	Ragdoll.Knockdown(target, config.KnockdownTime)
	local speed = direction * config.KnockbackSpeed + Vector3.yAxis * config.KnockbackLift
	push(target, direction, speed, config.KnockbackSpin, config.KnockbackTime)
end

-- Drives the target into the ground where it stands and keeps it down longer. Same rules as Launch.
function Knockback.Slam(target: Model, direction: Vector3)
	local slam = config.Slam
	Stun.Apply(target, slam.KnockdownTime)
	Ragdoll.Knockdown(target, slam.KnockdownTime)
	local speed = direction * slam.PushSpeed - Vector3.yAxis * slam.DownSpeed
	push(target, direction, speed, slam.Spin, slam.PushTime)
end

-- Throws the target almost straight up. KnockdownTime includes the flight. Same rules as Launch.
function Knockback.Uppercut(target: Model, direction: Vector3)
	local uppercut = config.Uppercut
	Stun.Apply(target, uppercut.KnockdownTime)
	Ragdoll.Knockdown(target, uppercut.KnockdownTime)
	local speed = direction * uppercut.PushSpeed + Vector3.yAxis * uppercut.UpSpeed
	push(target, direction, speed, uppercut.Spin, uppercut.PushTime)
end

-- Ends a launch early: stops the push and the stun and puts the target on its feet.
function Knockback.Recover(target: Model)
	local root = target:FindFirstChild("HumanoidRootPart")
	local attachment = root and root:FindFirstChild("KnockbackAttachment")
	if attachment then
		attachment:Destroy()
	end
	Ragdoll.GetUp(target)
	Stun.Clear(target)
end

return Knockback
