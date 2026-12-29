--!strict
-- The body during a normal punch, or a backhand: a swipe with the right hand. Looks only, on every client, for players and dummies.
-- SwipeEffect starts a swipe and draws the claw marks, BackhandEffect does it for the backhand. MovementAnimation and TGBStandingIdle, which write the same joints,
-- each call Restore before and Update after they write. So the swipe lies on top of both, in whatever order they run:
-- legs and left arm go on walking or standing, only the right arm, the torso and the head change.
-- The values to change are the attributes in ReplicatedStorage.Effects.Swipe.
-- The movements of the slam (SlamPose), the uppercut (UppercutPose) and the start of lightning mode (ModePose) lie on top of this one:
-- Restore and Update include them, the pose of a dash (DashPose) below this one, and the soft start and end of a dash (DashBlend) on top of all.
-- A punch with an AnimationId in ReplicatedStorage.Animations.Punch plays that animation instead.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DashBlend = require(ReplicatedStorage:WaitForChild("Client"):WaitForChild("DashBlend"))
local DashPose = require(ReplicatedStorage:WaitForChild("Client"):WaitForChild("DashPose"))
local ModePose = require(ReplicatedStorage:WaitForChild("Client"):WaitForChild("ModePose"))
local SlamPose = require(ReplicatedStorage:WaitForChild("Client"):WaitForChild("SlamPose"))
local UppercutPose = require(ReplicatedStorage:WaitForChild("Client"):WaitForChild("UppercutPose"))
local settings = ReplicatedStorage:WaitForChild("Effects"):WaitForChild("Swipe")
local animations = ReplicatedStorage:WaitForChild("Animations"):WaitForChild("Punch")

local CANCEL_TIME = 0.07 -- seconds back to normal when something interrupts the swipe
-- Any of these on the character ends the swipe
local INTERRUPTS = { "Stunned", "KnockedDown", "Grabbed", "Blocking", "UsingSkill", "Vanished" }
local JOINTS = { "RootJoint", "Neck", "Right Shoulder", "Left Hip", "Right Hip" }
local LEG_LENGTH = 2 -- studs from the hip to the sole
local FORWARD = CFrame.Angles(math.pi / 2, 0, 0) -- turns a hanging arm level, to the front

type Joint = {
	motor: Motor6D,
	base: CFrame, -- Transform without the swipe
	written: CFrame?, -- Transform with it, only during the frame
}
export type Swing = {
	source: Instance, -- its attributes are used first, then those in Effects.Swipe
	startedAt: number,
	cancelledAt: number?,
	stunnableAt: number, -- a stun before this time does not end the swipe
	angle: number, -- radians, direction of the swipe, see GetAngle
	stance: number?, -- radians between each leg and straight down. nil: legs and left arm go on with what they do
	joints: { [string]: Joint },
	humanoid: Humanoid,
	fromArm: CFrame?, -- where the last swipe left the arm, or nil: from the pose below
	fromTwist: number,
	fromLean: number,
	arm: CFrame, -- now, relative to the torso
	twist: number, -- now, radians to the left
	lean: number, -- now, radians forward
	weight: number, -- 0: not shown, 1: only the swipe
}

local swings: { [Model]: Swing } = {}

local SwipePose = {}

function SwipePose.Read(from: Instance, name: string, default: number): number
	local value = from:GetAttribute(name)
	return if type(value) == "number" then value else default
end

local function read(name: string, default: number): number
	return SwipePose.Read(settings, name, default)
end

local function readFrom(source: Instance, name: string, default: number): number
	return SwipePose.Read(source, name, read(name, default))
end

-- The attributes of one punch: ReplicatedStorage.Effects.Swipe.Swipe<step>
function SwipePose.GetSettings(step: number): Instance
	return settings:FindFirstChild("Swipe" .. step) or settings
end

-- Direction in which the hand travels, in radians, as the attacker sees it.
-- 0: from right to left, 90 degrees: straight down, 180: from left to right, 270: straight up
function SwipePose.GetAngle(step: number): number
	return math.rad(SwipePose.Read(SwipePose.GetSettings(step), "Angle", 45))
end

function SwipePose.GetWindUp(source: Instance?): number
	return math.max(readFrom(source or settings, "WindUp", 0.06), 0.01)
end

-- Seconds from the start until the hand has arrived
function SwipePose.GetSwingEnd(source: Instance?): number
	return SwipePose.GetWindUp(source) + math.max(readFrom(source or settings, "SwingTime", 0.1), 0.01)
end

-- How far the hand has travelled, 0 to 1, at a time in seconds since the start
function SwipePose.GetProgress(time: number, source: Instance?): number
	local windUp = SwipePose.GetWindUp(source)
	local x = math.clamp((time - windUp) / (SwipePose.GetSwingEnd(source) - windUp), 0, 1)
	return 1 - (1 - x) ^ 2
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function mix(from: number, to: number, alpha: number): number
	return from + (to - from) * alpha
end

local function isInterrupted(character: Model, swing: Swing, now: number): boolean
	if swing.humanoid.Health <= 0 then
		return true
	end
	for _, name in INTERRUPTS do
		if character:GetAttribute(name) and (name ~= "Stunned" or now >= swing.stunnableAt) then
			return true
		end
	end
	return false
end

local function restore(swing: Swing)
	for _, joint in swing.joints do
		local written = joint.written
		if written then
			-- Otherwise something else has written it since
			if joint.motor.Transform:FuzzyEq(written, 0.0001) then
				joint.motor.Transform = joint.base
			end
			joint.written = nil
		end
	end
end

-- Starts the swipe of punch 1 to 4. Does nothing for a punch that has a real animation.
function SwipePose.Start(character: Model, step: number)
	local animation = animations:FindFirstChild("Punch" .. step)
	if animation and animation:IsA("Animation") and animation.AnimationId ~= "" then
		return
	end
	SwipePose.StartFrom(character, settings, SwipePose.GetAngle(step))
end

-- Starts a swipe with the values of another folder. angle: radians, see GetAngle. Returns nil for a character that is not complete.
-- finishes: a stun does not end it before the hand has arrived. For an attack whose block stuns the attacker in the middle of it.
-- stance: radians. The body stands upright with the right leg this far in front and the left one behind, instead of running on
function SwipePose.StartFrom(character: Model, source: Instance, angle: number, finishes: boolean?, stance: number?): Swing?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return nil
	end
	local root, torso = character:FindFirstChild("HumanoidRootPart"), character:FindFirstChild("Torso")
	local joints: { [string]: Joint } = {}
	local names = JOINTS
	if stance then
		names = table.clone(JOINTS)
		table.insert(names, "Left Shoulder")
	end
	for _, name in names do
		local parent = if name == "RootJoint" then root else torso
		local motor = parent and parent:FindFirstChild(name)
		if not motor or not motor:IsA("Motor6D") then
			return nil
		end
		joints[name] = { motor = motor, base = motor.Transform, written = nil }
	end

	local last = swings[character]
	if last then
		restore(last)
	end
	local goesOn = last ~= nil and last.weight > 0.3
	local now = os.clock()
	local swing: Swing = {
		source = source,
		startedAt = now,
		stunnableAt = if finishes then now + SwipePose.GetSwingEnd(source) else now,
		cancelledAt = nil,
		angle = angle,
		stance = stance,
		joints = joints,
		humanoid = humanoid,
		fromArm = if goesOn then last.arm else nil,
		fromTwist = if goesOn then last.twist * last.weight else 0,
		fromLean = if goesOn then last.lean * last.weight else 0,
		arm = CFrame.identity,
		twist = 0,
		lean = 0,
		weight = 0,
	}
	swings[character] = swing
	return swing
end

-- True until the arm is back. It does not block anything.
function SwipePose.IsActive(character: Model): boolean
	local swing = swings[character]
	return swing ~= nil and swing.cancelledAt == nil
end

-- Returns false when the swipe is over
local function advance(swing: Swing, now: number): boolean
	local source = swing.source
	local time = now - swing.startedAt
	local windUp = SwipePose.GetWindUp(source)
	local swingEnd = SwipePose.GetSwingEnd(source)
	local holdEnd = swingEnd + math.max(readFrom(source, "HoldTime", 0.08), 0)
	local returnTime = math.max(readFrom(source, "ReturnTime", 0.16), 0.01)
	local reach = math.rad(readFrom(source, "ArmAngle", 60))
	local twist = math.rad(readFrom(source, "Twist", 32)) * math.cos(swing.angle)
	local lean = math.rad(readFrom(source, "Lean", 14)) * math.sin(swing.angle)

	-- The arm turns in one plane, from one side of the front to the other
	local axis = Vector3.new(0, 0, -1):Cross(Vector3.new(-math.cos(swing.angle), -math.sin(swing.angle), 0))
	local function armAt(angle: number): CFrame
		return CFrame.fromAxisAngle(axis, angle) * FORWARD
	end

	if time < windUp then
		local alpha = smooth(time / windUp)
		local drawn = armAt(-reach)
		swing.arm = if swing.fromArm then swing.fromArm:Lerp(drawn, alpha) else drawn
		swing.twist = mix(swing.fromTwist, -twist, alpha)
		swing.lean = mix(swing.fromLean, -lean * 0.5, alpha)
		swing.weight = if swing.fromArm then 1 else alpha
	else
		-- After the swing the hand drifts on a little, so the arm does not freeze
		local progress = SwipePose.GetProgress(time, source) + 0.08 * math.clamp((time - swingEnd) / (holdEnd - swingEnd + returnTime), 0, 1)
		swing.arm = armAt(mix(-reach, reach, progress))
		swing.twist = mix(-twist, twist, progress)
		swing.lean = mix(-lean * 0.5, lean, progress)
		swing.weight = 1 - smooth((time - holdEnd) / returnTime)
	end
	if swing.cancelledAt then
		swing.weight = math.min(swing.weight, 1 - (now - swing.cancelledAt) / CANCEL_TIME)
	end
	return swing.weight > 0 or time < windUp and not swing.cancelledAt
end

-- Transform of a joint while the body stands upright with the right leg in front
local function getStance(name: string, axes: CFrame, stance: number): CFrame
	local pose = CFrame.identity
	if name == "RootJoint" then
		pose = CFrame.new(0, -LEG_LENGTH * (1 - math.cos(stance)), 0) -- so that the feet stay on the ground
	elseif name == "Right Hip" then
		pose = CFrame.Angles(stance, 0, 0)
	elseif name == "Left Hip" then
		pose = CFrame.Angles(-stance, 0, 0)
	end
	return axes:Inverse() * pose * axes
end

local function write(swing: Swing)
	local weight = swing.weight
	local body = CFrame.Angles(0, swing.twist * weight, 0) * CFrame.Angles(-swing.lean * weight, 0, 0)
	local toBody = body:Inverse()

	for name, joint in swing.joints do
		local motor = joint.motor
		local axes = motor.C0.Rotation
		local before = motor.Transform
		local base = if swing.stance then before:Lerp(getStance(name, axes, swing.stance), weight) else before
		local written: CFrame
		if name == "Left Shoulder" then
			written = base
		elseif name == "RootJoint" then
			-- Turns around the middle of the torso
			written = base * (motor.C1.Rotation:Inverse() * body * motor.C1.Rotation)
		elseif name == "Right Shoulder" then
			written = base:Lerp(axes:Inverse() * swing.arm * axes, weight)
		else
			-- Head and legs keep their direction while the torso turns
			local back = if name == "Neck" then CFrame.identity:Lerp(toBody, 0.8) else toBody
			written = (axes:Inverse() * back * axes) * base
		end
		joint.base = before
		joint.written = written
		motor.Transform = written
	end
end

-- Takes the swipe off the joints. Call it before the animations are applied and before writing the joints
function SwipePose.Restore()
	DashBlend.Restore() -- the last one on is the first one off
	ModePose.Restore()
	UppercutPose.Restore()
	SlamPose.Restore()
	for _, swing in swings do
		restore(swing)
	end
	DashPose.Restore()
end

-- Puts the swipe on the joints as they are now. Call it after writing them, in PreSimulation. Several calls per frame are fine
function SwipePose.Update()
	DashPose.Update()
	local now = os.clock()
	for character, swing in swings do
		-- SkillPose writes the same joints, and a limp body has none
		local isTaken = character:GetAttribute("SkillPose") ~= nil or not swing.joints["Right Shoulder"].motor.Enabled
		if isTaken or not character.Parent then
			swings[character] = nil
			continue
		end
		if not swing.cancelledAt and isInterrupted(character, swing, now) then
			swing.cancelledAt = now
		end
		if advance(swing, now) then
			write(swing)
		else
			swings[character] = nil
		end
	end
	SlamPose.Update()
	UppercutPose.Update()
	ModePose.Update()
	DashBlend.Update()
end

return SwipePose
