--!strict
-- The body during a normal punch: a swipe with the right hand. Looks only, on every client, for players and dummies.
-- SwipeEffect starts a swipe and draws the claw marks. MovementAnimation and TGBStandingIdle, which write the same joints,
-- each call Restore before and Update after they write. So the swipe lies on top of both, in whatever order they run:
-- legs and left arm go on walking or standing, only the right arm, the torso and the head change.
-- The values to change are the attributes in ReplicatedStorage.Effects.Swipe.
-- The movements of the slam (SlamPose) and the uppercut (UppercutPose) lie on top of this one: Restore and Update include them.
-- A punch with an AnimationId in ReplicatedStorage.Animations.Punch plays that animation instead.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SlamPose = require(ReplicatedStorage:WaitForChild("Client"):WaitForChild("SlamPose"))
local UppercutPose = require(ReplicatedStorage:WaitForChild("Client"):WaitForChild("UppercutPose"))
local settings = ReplicatedStorage:WaitForChild("Effects"):WaitForChild("Swipe")
local animations = ReplicatedStorage:WaitForChild("Animations"):WaitForChild("Punch")

local CANCEL_TIME = 0.07 -- seconds back to normal when something interrupts the swipe
-- Any of these on the character ends the swipe
local INTERRUPTS = { "Stunned", "KnockedDown", "Grabbed", "Blocking", "UsingSkill", "Vanished" }
local JOINTS = { "RootJoint", "Neck", "Right Shoulder", "Left Hip", "Right Hip" }
local FORWARD = CFrame.Angles(math.pi / 2, 0, 0) -- turns a hanging arm level, to the front

type Joint = {
	motor: Motor6D,
	base: CFrame, -- Transform without the swipe
	written: CFrame?, -- Transform with it, only during the frame
}
type Swing = {
	startedAt: number,
	cancelledAt: number?,
	angle: number, -- radians, direction of the swipe, see GetAngle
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

-- The attributes of one punch: ReplicatedStorage.Effects.Swipe.Swipe<step>
function SwipePose.GetSettings(step: number): Instance
	return settings:FindFirstChild("Swipe" .. step) or settings
end

-- Direction in which the hand travels, in radians, as the attacker sees it.
-- 0: from right to left, 90 degrees: straight down, 180: from left to right, 270: straight up
function SwipePose.GetAngle(step: number): number
	return math.rad(SwipePose.Read(SwipePose.GetSettings(step), "Angle", 45))
end

function SwipePose.GetWindUp(): number
	return math.max(read("WindUp", 0.06), 0.01)
end

-- How far the hand has travelled, 0 to 1, at a time in seconds since the start
function SwipePose.GetProgress(time: number): number
	local x = math.clamp((time - SwipePose.GetWindUp()) / math.max(read("SwingTime", 0.1), 0.01), 0, 1)
	return 1 - (1 - x) ^ 2
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function mix(from: number, to: number, alpha: number): number
	return from + (to - from) * alpha
end

local function isInterrupted(character: Model, humanoid: Humanoid): boolean
	if humanoid.Health <= 0 then
		return true
	end
	for _, name in INTERRUPTS do
		if character:GetAttribute(name) then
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
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or animation and animation:IsA("Animation") and animation.AnimationId ~= "" then
		return
	end
	local root, torso = character:FindFirstChild("HumanoidRootPart"), character:FindFirstChild("Torso")
	local joints: { [string]: Joint } = {}
	for _, name in JOINTS do
		local parent = if name == "RootJoint" then root else torso
		local motor = parent and parent:FindFirstChild(name)
		if not motor or not motor:IsA("Motor6D") then
			return
		end
		joints[name] = { motor = motor, base = motor.Transform, written = nil }
	end

	local last = swings[character]
	if last then
		restore(last)
	end
	local goesOn = last ~= nil and last.weight > 0.3
	swings[character] = {
		startedAt = os.clock(),
		cancelledAt = nil,
		angle = SwipePose.GetAngle(step),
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
end

-- True until the arm is back. It does not block anything.
function SwipePose.IsActive(character: Model): boolean
	local swing = swings[character]
	return swing ~= nil and swing.cancelledAt == nil
end

-- Returns false when the swipe is over
local function advance(swing: Swing, now: number): boolean
	local time = now - swing.startedAt
	local windUp = SwipePose.GetWindUp()
	local swingEnd = windUp + math.max(read("SwingTime", 0.1), 0.01)
	local holdEnd = swingEnd + math.max(read("HoldTime", 0.08), 0)
	local returnTime = math.max(read("ReturnTime", 0.16), 0.01)
	local reach = math.rad(read("ArmAngle", 60))
	local twist = math.rad(read("Twist", 32)) * math.cos(swing.angle)
	local lean = math.rad(read("Lean", 14)) * math.sin(swing.angle)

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
		local progress = SwipePose.GetProgress(time) + 0.08 * math.clamp((time - swingEnd) / (holdEnd - swingEnd + returnTime), 0, 1)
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

local function write(swing: Swing)
	local weight = swing.weight
	local body = CFrame.Angles(0, swing.twist * weight, 0) * CFrame.Angles(-swing.lean * weight, 0, 0)
	local toBody = body:Inverse()

	for name, joint in swing.joints do
		local motor = joint.motor
		local axes = motor.C0.Rotation
		local base = motor.Transform
		local written: CFrame
		if name == "RootJoint" then
			-- Turns around the middle of the torso
			written = base * (motor.C1.Rotation:Inverse() * body * motor.C1.Rotation)
		elseif name == "Right Shoulder" then
			written = base:Lerp(axes:Inverse() * swing.arm * axes, weight)
		else
			-- Head and legs keep their direction while the torso turns
			local back = if name == "Neck" then CFrame.identity:Lerp(toBody, 0.8) else toBody
			written = (axes:Inverse() * back * axes) * base
		end
		joint.base = base
		joint.written = written
		motor.Transform = written
	end
end

-- Takes the swipe off the joints. Call it before the animations are applied and before writing the joints
function SwipePose.Restore()
	UppercutPose.Restore() -- the last one on is the first one off
	SlamPose.Restore()
	for _, swing in swings do
		restore(swing)
	end
end

-- Puts the swipe on the joints as they are now. Call it after writing them, in PreSimulation. Several calls per frame are fine
function SwipePose.Update()
	local now = os.clock()
	for character, swing in swings do
		-- SkillPose writes the same joints, and a limp body has none
		local isTaken = character:GetAttribute("SkillPose") ~= nil or not swing.joints["Right Shoulder"].motor.Enabled
		if isTaken or not character.Parent then
			swings[character] = nil
			continue
		end
		if not swing.cancelledAt and isInterrupted(character, swing.humanoid) then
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
end

return SwipePose
