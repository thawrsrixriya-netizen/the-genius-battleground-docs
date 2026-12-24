--!strict
-- Launches a character away: limp, stunned and lying down for a while. Server only. Shared by every attack that knocks back.
-- Strength and times are in CombatConfig.Punch.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CombatConfig = require(ReplicatedStorage.Shared.CombatConfig)
local Ragdoll = require(ServerScriptService.Combat.Ragdoll)
local Stun = require(ServerScriptService.Combat.Stun)

local config = CombatConfig.Punch

local Knockback = {}

local function push(target: Model, direction: Vector3)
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
	velocity.VectorVelocity = direction * config.KnockbackSpeed + Vector3.yAxis * config.KnockbackLift
	velocity.Parent = attachment

	-- Tips the body over, away from the attacker
	local spin = Instance.new("AngularVelocity")
	spin.Attachment0 = attachment
	spin.RelativeTo = Enum.ActuatorRelativeTo.World
	spin.MaxTorque = math.huge
	spin.AngularVelocity = Vector3.yAxis:Cross(direction) * config.KnockbackSpin
	spin.Parent = attachment
	Debris:AddItem(attachment, config.KnockbackTime)
end

-- direction is a horizontal unit vector, away from the attacker. Check Ragdoll.IsGettingUp(target) before calling.
function Knockback.Launch(target: Model, direction: Vector3)
	Stun.Apply(target, config.KnockdownTime)
	Ragdoll.Knockdown(target, config.KnockdownTime)
	push(target, direction)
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
