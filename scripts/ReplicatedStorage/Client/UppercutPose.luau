--!strict
-- The body during the uppercut: it dips, turns once around its upright axis like a spinning top, and the right hand swipes
-- from near the ground straight up past the head. The left hand is in the pocket. Looks only, on every client.
-- UppercutEffect starts it and draws the lightning. SwipePose passes Restore and Update on, so this lies on top of the
-- standing, walking and jumping poses, of the swipe and of the slam, in whatever order those run.
-- Only Motor6D.Transform changes: the root part, and with it movement, hitboxes and damage, does not notice any of this.
-- The values to change are the attributes in ReplicatedStorage.Effects.UppercutSwipe.
-- With an AnimationId in ReplicatedStorage.Animations.Punch.Uppercut that animation plays instead; the times below still count.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local MovementPose = require(ReplicatedStorage:WaitForChild("Client"):WaitForChild("MovementPose"))
local settings = ReplicatedStorage:WaitForChild("Effects"):WaitForChild("UppercutSwipe")
local pocketSettings = ReplicatedStorage:WaitForChild("Effects"):WaitForChild("Movement"):WaitForChild("Pocket")
local animations = ReplicatedStorage:WaitForChild("Animations"):WaitForChild("Punch")

local CANCEL_TIME = 0.08 -- seconds back to normal when something interrupts the uppercut
local STAND_HEIGHT = 3 -- studs from the ground to the root of a standing R6 character
local LEG_LENGTH = 2 -- studs from the hip to the sole
local SOLE_REACH = math.sqrt(LEG_LENGTH ^ 2 + 0.5 ^ 2) -- studs from the hip to the edge of the sole
local SOLE_ANGLE = math.atan(0.5 / LEG_LENGTH)
-- Any of these on the character ends the uppercut
local INTERRUPTS = { "Stunned", "KnockedDown", "Grabbed", "Blocking", "UsingSkill", "Vanished" }
local JOINTS = { "RootJoint", "Neck", "Left Shoulder", "Right Shoulder", "Left Hip", "Right Hip" }

type Joint = {
	motor: Motor6D,
	base: CFrame, -- Transform without the uppercut
	written: CFrame?, -- Transform with it, only during the frame
}
-- Body: the torso in the space of the root, without the turn. Left Shoulder: the arm in the space of the torso.
-- The others: rotations of head, arm and legs in the space of the torso
type Pose = { [string]: CFrame }
export type Uppercut = {
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	joints: { [string]: Joint },
	pocket: CFrame, -- the left arm in the space of the torso
	isPosed: boolean, -- false while a real animation plays
	startedAt: number,
	handUpAt: number, -- when the right hand has arrived at the top
	keepsInDash: boolean, -- a dash was on during the attack, so it does not end the movement
	cancelledAt: number?,
	isOver: boolean,
}

local uppercuts: { [Model]: Uppercut } = {}

local UppercutPose = {}

local function read(name: string, default: number): number
	local value = settings:GetAttribute(name)
	return if type(value) == "number" then value else default
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function mix(from: number, to: number, alpha: number): number
	return from + (to - from) * alpha
end

-- Degrees. pitch lifts a limb forward, yaw turns to the left, roll tips the top to the left (a limb: its end to the right)
local function turn(yaw: number, pitch: number, roll: number): CFrame
	return CFrame.fromOrientation(math.rad(pitch), math.rad(yaw), math.rad(roll))
end

local function getSwingEnd(): number
	return read("SwingDelay", 0.11) + math.max(read("SwingTime", 0.11), 0.01)
end

local function isInterrupted(uppercut: Uppercut): boolean
	if uppercut.humanoid.Health <= 0 then
		return true
	end
	for _, name in INTERRUPTS do
		if uppercut.character:GetAttribute(name) then
			return true
		end
	end
	return false
end

-- The attack still hits during a dash, so a dash that is on before the attack is over must not hide it. A later one ends the
-- movement, so that nobody dashes in the last pose
local function isEndedByDash(uppercut: Uppercut, now: number): boolean
	-- DashAttachment exists on the own client from the first moment of a dash, before the server's answer
	local isDashing = uppercut.character:GetAttribute("Dashing") ~= nil or uppercut.root:FindFirstChild("DashAttachment") ~= nil
	local isAttackOver = now >= uppercut.handUpAt
	if isDashing and not isAttackOver then
		uppercut.keepsInDash = true
	end
	return isDashing and not uppercut.keepsInDash
end

-- Starts the uppercut and returns it, so that UppercutEffect can follow it. Returns nil for a character that is not complete.
function UppercutPose.Start(character: Model): Uppercut?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root, torso = character:FindFirstChild("HumanoidRootPart"), character:FindFirstChild("Torso")
	if not humanoid or not root or not root:IsA("BasePart") or not torso then
		return nil
	end
	UppercutPose.Restore()
	local joints: { [string]: Joint } = {}
	for _, name in JOINTS do
		local motor = (if name == "RootJoint" then root else torso):FindFirstChild(name)
		if not motor or not motor:IsA("Motor6D") then
			return nil
		end
		joints[name] = { motor = motor, base = motor.Transform, written = nil }
	end
	local last = uppercuts[character]
	if last then
		last.isOver = true
	end
	local animation = animations:FindFirstChild("Uppercut")
	local now = os.clock()
	local uppercut: Uppercut = {
		character = character,
		humanoid = humanoid,
		root = root,
		joints = joints,
		pocket = MovementPose.Pocket(pocketSettings),
		isPosed = not (animation and animation:IsA("Animation") and animation.AnimationId ~= ""),
		startedAt = now,
		handUpAt = now + getSwingEnd(),
		keepsInDash = false,
		cancelledAt = nil,
		isOver = false,
	}
	uppercuts[character] = uppercut
	return uppercut
end

-- Degrees a leg swings out so that its sole is on the ground. hipHeight: studs from the ground to the hip
local function getLegAngle(hipHeight: number): number
	local angle = SOLE_ANGLE + math.acos(math.clamp(hipHeight / SOLE_REACH, 0.1, 1))
	return math.deg(angle) * math.clamp((LEG_LENGTH - hipHeight) / 0.3, 0, 1)
end

-- swing: 0 low with the hand near the ground, 1 stretched with the hand above the head
local function getPose(uppercut: Uppercut, swing: number): Pose
	local yaw = mix(-30, 18, swing)
	local lean = read("Lean", 25)
	local height = mix(-read("Dip", 0.8), read("Rise", 0.4), swing)
	local body = CFrame.new(0, height, 0) * turn(yaw, mix(-lean, lean * 0.4, swing), mix(-10, 4, swing))
	local toBody = body.Rotation:Inverse()

	-- The legs point forwards and backwards from the hips, whatever the torso does
	local leftHip = STAND_HEIGHT + (body * Vector3.new(-0.5, -1, 0)).Y
	local rightHip = STAND_HEIGHT + (body * Vector3.new(0.5, -1, 0)).Y
	return {
		Body = body,
		Neck = turn(-yaw * 0.6, mix(lean * 0.7, 6, swing), 0),
		-- Out to the side and back at first, then through the front and up
		["Right Shoulder"] = toBody * turn(yaw * (1 - swing), mix(-20, 186, swing), mix(38, 0, swing)),
		["Left Shoulder"] = uppercut.pocket,
		["Right Hip"] = toBody * turn(yaw * 0.5, -getLegAngle(rightHip) - 10 * swing, 4),
		["Left Hip"] = toBody * turn(yaw * 0.5, getLegAngle(leftHip) + 6 * swing, -4),
	}
end

-- Radians the whole body is turned to the left, from minus half a turn to half a turn
local function getTurn(time: number): number
	local x = math.clamp(time / math.max(read("TurnTime", 0.15), 0.01), 0, 1)
	local angle = 2 * math.pi * read("Turns", 1) * ((1 - (1 - x) ^ 1.5) - 1)
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

local function write(uppercut: Uppercut, pose: Pose, weight: number, turned: number)
	for name, joint in uppercut.joints do
		local motor = joint.motor
		local base = motor.Transform
		local written: CFrame
		if name == "RootJoint" then
			-- The turn is not blended, because half a turn has no shortest way back
			local body = (motor.C0 * base * motor.C1:Inverse()):Lerp(pose.Body, weight)
			written = motor.C0:Inverse() * CFrame.Angles(0, turned, 0) * body * motor.C1
		else
			local wanted: CFrame
			if name == "Left Shoulder" then
				wanted = motor.C0:Inverse() * pose[name] * motor.C1
			else
				local axes = motor.C0.Rotation
				wanted = axes:Inverse() * pose[name] * axes
			end
			written = if weight >= 1 then wanted else base:Lerp(wanted, weight)
		end
		joint.base = base
		joint.written = written
		motor.Transform = written
	end
end

-- Moves the uppercut on. Returns false when it is over
local function advance(uppercut: Uppercut, now: number): boolean
	local time = now - uppercut.startedAt
	local returnAt = getSwingEnd() + math.max(read("HoldTime", 0.1), 0)
	local returnTime = math.max(read("ReturnTime", 0.2), 0.01)
	local cancel = if uppercut.cancelledAt then 1 - (now - uppercut.cancelledAt) / CANCEL_TIME else 1
	if cancel <= 0 or time >= returnAt + returnTime then
		return false
	end
	if uppercut.isPosed then
		local x = math.clamp((time - read("SwingDelay", 0.11)) / math.max(read("SwingTime", 0.11), 0.01), 0, 1)
		local swing = 1 - (1 - x) ^ 2
		local weight = smooth(time / math.max(read("WindUp", 0.06), 0.01)) * (1 - smooth((time - returnAt) / returnTime))
		write(uppercut, getPose(uppercut, swing), weight * cancel, getTurn(time) * cancel)
	end
	return true
end

-- Takes the uppercut off the joints. SwipePose.Restore calls it
function UppercutPose.Restore()
	for _, uppercut in uppercuts do
		for _, joint in uppercut.joints do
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
end

-- Puts the uppercut on the joints as they are now. SwipePose.Update calls it, maybe several times per frame
function UppercutPose.Update()
	local now = os.clock()
	for character, uppercut in uppercuts do
		-- SkillPose writes the same joints, and a limp body has none
		local isTaken = character:GetAttribute("SkillPose") ~= nil or not uppercut.joints["Right Shoulder"].motor.Enabled
		if not uppercut.cancelledAt and (isInterrupted(uppercut) or isEndedByDash(uppercut, now)) then
			uppercut.cancelledAt = now
		end
		if isTaken or not character:IsDescendantOf(Workspace) or not advance(uppercut, now) then
			uppercut.isOver = true
			uppercuts[character] = nil
		end
	end
end

return UppercutPose
