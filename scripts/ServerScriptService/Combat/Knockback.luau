--!strict
-- Launches a character away, slams it down or throws it up: limp, stunned and lying for a while. Server only. Shared by every attack that knocks down.
-- Strength and times are in CombatConfig.Punch, except for Throw, which gets them from the skill.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CombatConfig = require(ReplicatedStorage.Shared.CombatConfig)
local Ragdoll = require(ServerScriptService.Combat.Ragdoll)
local Stun = require(ServerScriptService.Combat.Stun)

local config = CombatConfig.Punch
local impactRemote = ReplicatedStorage.Remotes.GroundImpact :: RemoteEvent
local THROW_BRAKE_TIME = 0.06 -- seconds Knockback.Throw holds endSpeed, so that it reaches every screen

local Knockback = {}

-- speed: studs per second. spinSpeed: radians per second, tips the body over in direction. duration: seconds.
-- Does nothing to a character with the attribute SuperArmor.
local function push(target: Model, direction: Vector3, speed: Vector3, spinSpeed: number, duration: number): LinearVelocity?
	local root = target:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or target:GetAttribute("SuperArmor") then
		return nil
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
	return velocity
end

-- direction is a horizontal unit vector, away from the attacker. Check Ragdoll.IsGettingUp(target) before calling.
function Knockback.Launch(target: Model, direction: Vector3)
	Stun.Apply(target, config.KnockdownTime)
	Ragdoll.Knockdown(target, config.KnockdownTime)
	local speed = direction * config.KnockbackSpeed + Vector3.yAxis * config.KnockbackLift
	if push(target, direction, speed, config.KnockbackSpin, config.KnockbackTime) then
		impactRemote:FireAllClients("Knockback", target) -- rocks and dust where it lands, looks only
	end
end

-- Drives the target into the ground where it stands and keeps it down longer. Also works on a target that is already
-- lying (KnockdownTime starts again) or getting up.
function Knockback.Slam(target: Model, direction: Vector3)
	local slam = config.Slam
	local root = target:FindFirstChild("HumanoidRootPart")
	local old = root and root:FindFirstChild("KnockbackAttachment")
	if old then
		old:Destroy() -- two pushes at once would fight each other
	end
	-- The spin lays a standing body flat; a lying one would be tipped up again
	local spin = if Ragdoll.IsDown(target) then 0 else slam.Spin
	Stun.Apply(target, slam.KnockdownTime)
	Ragdoll.Knockdown(target, slam.KnockdownTime)
	local speed = direction * slam.PushSpeed - Vector3.yAxis * slam.DownSpeed
	if push(target, direction, speed, spin, slam.PushTime) then
		impactRemote:FireAllClients("Slam", target) -- rocks and dust once it reaches the ground, looks only
	end
end

-- Throws the target almost straight up. KnockdownTime includes the flight. Same rules as Launch.
function Knockback.Uppercut(target: Model, direction: Vector3)
	local uppercut = config.Uppercut
	Stun.Apply(target, uppercut.KnockdownTime)
	Ragdoll.Knockdown(target, uppercut.KnockdownTime)
	if Ragdoll.IsDown(target) then
		target:SetAttribute("Uppercut", true) -- until it gets up, for skills that can hit it in the air
		target:GetAttributeChangedSignal("KnockedDown"):Once(function()
			target:SetAttribute("Uppercut", nil)
		end)
	end
	local speed = direction * uppercut.PushSpeed + Vector3.yAxis * uppercut.UpSpeed
	if push(target, direction, speed, uppercut.Spin, uppercut.PushTime) then
		impactRemote:FireAllClients("Uppercut", target) -- rocks and dust when it falls back to the ground, looks only
	end
end

-- For skills: throws the target with any velocity (studs per second) and slows it to endVelocity before letting go.
-- Works on a target that is already lying, too. KnockdownTime counts from now, flight included.
function Knockback.Throw(
	target: Model,
	speed: Vector3,
	endSpeed: Vector3,
	pushTime: number,
	spin: number,
	knockdownTime: number
)
	local root = target:FindFirstChild("HumanoidRootPart")
	local old = root and root:FindFirstChild("KnockbackAttachment")
	if old then
		old:Destroy() -- two pushes at once would fight each other
	end
	Stun.Apply(target, knockdownTime)
	Ragdoll.Knockdown(target, knockdownTime)
	local flat = speed * Vector3.new(1, 0, 1)
	local direction = if flat.Magnitude > 0.01 then flat.Unit else Vector3.zero
	local velocity = push(target, direction, speed, spin, pushTime + THROW_BRAKE_TIME)
	if velocity then
		task.delay(pushTime, function()
			velocity.VectorVelocity = endSpeed
		end)
	end
end

-- Brings a standing target in the air down at once. height: studs to fall, speed: studs per second.
function Knockback.Drop(target: Model, height: number, speed: number)
	push(target, Vector3.zero, -Vector3.yAxis * speed, 0, height / speed)
end

-- Ends a launch early: stops the push and the stun and puts the target on its feet.
-- isUnprotected: see Ragdoll.GetUp.
function Knockback.Recover(target: Model, isUnprotected: boolean?)
	local root = target:FindFirstChild("HumanoidRootPart")
	local attachment = root and root:FindFirstChild("KnockbackAttachment")
	if attachment then
		attachment:Destroy()
	end
	Ragdoll.GetUp(target, isUnprotected)
	Stun.Clear(target)
end

return Knockback
