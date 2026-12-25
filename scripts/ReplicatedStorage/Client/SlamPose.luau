--!strict
-- The body during the slam: it tips over sideways in the air, the right arm hammers down, the body goes on tipping the same
-- way until it is upright again, like a cartwheel, and lands low with the right hand on the ground. Looks only, on every client.
-- SlamEffect starts it and draws the lightning. SwipePose passes Restore and Update on, so this lies on top of the
-- standing, walking and jumping poses and of the swipe, in whatever order those run.
-- Only Motor6D.Transform changes: the root part, and with it movement, hitboxes and damage, does not notice any of this.
-- The values to change are the attributes in ReplicatedStorage.Effects.SlamSwipe.
-- With an AnimationId in ReplicatedStorage.Animations.Punch.Slam that animation plays instead; the times below still count.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local settings = ReplicatedStorage:WaitForChild("Effects"):WaitForChild("SlamSwipe")
local animations = ReplicatedStorage:WaitForChild("Animations"):WaitForChild("Punch")

local CANCEL_TIME = 0.08 -- seconds back to normal when something interrupts the slam
local MAX_TIME = 3 -- seconds after which a fall that does not end is given up
local STAND_HEIGHT = 3 -- studs from the ground to the root of a standing R6 character
local GROUND_REACH = 60 -- studs below the root in which ground is looked for
local LAND_REACH = 0.35 -- studs above STAND_HEIGHT that already count as landed
local CROUCH_TIME = 0.09 -- seconds from the turning pose to the landing pose
local AXIS_HEIGHT = 0.3 -- studs above the middle of the torso around which the body turns
-- Any of these on the character ends the slam
local INTERRUPTS = { "Stunned", "KnockedDown", "Grabbed", "Blocking", "UsingSkill", "Vanished", "Dashing" }
local JOINTS = { "RootJoint", "Neck", "Left Shoulder", "Right Shoulder", "Left Hip", "Right Hip" }

type Joint = {
	motor: Motor6D,
	base: CFrame, -- Transform without the slam
	written: CFrame?, -- Transform with it, only during the frame
}
-- Body: the torso in the space of the root. The others: rotations of head, arms and legs in the space of the torso
type Pose = { [string]: CFrame }
export type Slam = {
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	joints: { [string]: Joint },
	ray: RaycastParams,
	isPosed: boolean, -- false while a real animation plays
	startedAt: number,
	updatedAt: number,
	turned: number, -- radians, how far the body has turned since it was tipped over
	height: number, -- studs from the feet to the ground
	landedAt: number?, -- when the feet reached the ground
	crouchedAt: number?, -- when the body began to go down on the hand
	cancelledAt: number?,
	isOver: boolean,
}

local slams: { [Model]: Slam } = {}

local SlamPose = {}

local function read(name: string, default: number): number
	local value = settings:GetAttribute(name)
	return if type(value) == "number" then value else default
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Degrees. pitch lifts a limb forward, yaw turns to the left, roll tips the top to the left (a limb: its end to the right)
local function turn(yaw: number, pitch: number, roll: number): CFrame
	return CFrame.fromOrientation(math.rad(pitch), math.rad(yaw), math.rad(roll))
end

local function mix(from: Pose, to: Pose, alpha: number): Pose
	local pose: Pose = {}
	for name, value in from do
		pose[name] = value:Lerp(to[name], alpha)
	end
	return pose
end

local function getTilt(): number
	return math.rad(math.clamp(read("Tilt", 70), 0, 180))
end

-- Tipped over to the left by angle (radians), legs apart, left arm straight out. The right arm hammers down in front, then
-- goes out to the side, in one line with the left one. armPitch: degrees in the space of the root; 180 is straight up,
-- 90 to the front, 0 down. out: 0 while it hammers, 1 out to the side
local function airPose(angle: number, armPitch: number, out: number): Pose
	local tilt = CFrame.Angles(0, 0, angle)
	local hammer = tilt:Inverse() * CFrame.Angles(math.rad(armPitch), 0, 0)
	return {
		Body = CFrame.new(0, AXIS_HEIGHT, 0) * tilt * CFrame.new(0, -AXIS_HEIGHT, 0),
		Neck = turn(0, 0, -25),
		["Right Shoulder"] = hammer:Lerp(turn(25, 0, 90), out),
		["Left Shoulder"] = turn(0, 0, -90),
		["Right Hip"] = turn(0, -18, 38),
		["Left Hip"] = turn(0, 28, -30),
	}
end

-- Low on the ground: right hand down, left arm thrown up behind, one leg in front and one stretched out behind
local function landPose(): Pose
	local body = turn(22, -48, -14)
	local shoulder = body * Vector3.new(1, 0.5, 0)
	-- The straight arm reaches 1.5 studs below the shoulder, and its hand should just touch the ground
	local height = -STAND_HEIGHT + 1.48 - shoulder.Y
	return {
		Body = CFrame.new(0, height, 0) * body,
		Neck = turn(-10, 38, 0),
		["Right Shoulder"] = body:Inverse() * turn(0, 8, 6),
		["Left Shoulder"] = body:Inverse() * turn(35, -140, -35),
		["Right Hip"] = body:Inverse() * turn(-20, -84, 0),
		["Left Hip"] = body:Inverse() * turn(25, 80, 0),
	}
end

local function isInterrupted(slam: Slam): boolean
	if slam.humanoid.Health <= 0 then
		return true
	end
	for _, name in INTERRUPTS do
		if slam.character:GetAttribute(name) then
			return true
		end
	end
	-- Exists on the own client from the first moment of a dash, before the server's answer
	return slam.root:FindFirstChild("DashAttachment") ~= nil
end

-- Starts the slam and returns it, so that SlamEffect can follow it. Returns nil for a character that is not complete.
function SlamPose.Start(character: Model): Slam?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root, torso = character:FindFirstChild("HumanoidRootPart"), character:FindFirstChild("Torso")
	if not humanoid or not root or not root:IsA("BasePart") or not torso then
		return nil
	end
	SlamPose.Restore()
	local joints: { [string]: Joint } = {}
	for _, name in JOINTS do
		local motor = (if name == "RootJoint" then root else torso):FindFirstChild(name)
		if not motor or not motor:IsA("Motor6D") then
			return nil
		end
		joints[name] = { motor = motor, base = motor.Transform, written = nil }
	end
	local last = slams[character]
	if last then
		last.isOver = true
	end
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	ray.FilterDescendantsInstances = { character }
	ray.RespectCanCollide = true
	local animation = animations:FindFirstChild("Slam")
	local now = os.clock()
	local slam: Slam = {
		character = character,
		humanoid = humanoid,
		root = root,
		joints = joints,
		ray = ray,
		isPosed = not (animation and animation:IsA("Animation") and animation.AnimationId ~= ""),
		startedAt = now,
		updatedAt = now,
		turned = 0,
		height = 0,
		landedAt = nil,
		crouchedAt = nil,
		cancelledAt = nil,
		isOver = false,
	}
	slams[character] = slam
	return slam
end

-- Studs from the feet to the ground. Looks through characters, such as the target below
local function getHeight(slam: Slam): number
	local position = slam.root.Position
	for _ = 1, 5 do
		local hit = Workspace:Raycast(position, Vector3.new(0, -GROUND_REACH, 0), slam.ray)
		if not hit then
			return GROUND_REACH
		end
		local model = hit.Instance:FindFirstAncestorOfClass("Model")
		if not model or not model:FindFirstChildOfClass("Humanoid") then
			return position.Y - hit.Position.Y - STAND_HEIGHT
		end
		slam.ray:AddToFilter(model)
	end
	return GROUND_REACH
end

-- Moves the slam on. Returns false when it is over
local function advance(slam: Slam, now: number): boolean
	local dt = now - slam.updatedAt
	slam.updatedAt = now
	local time = now - slam.startedAt
	if slam.cancelledAt then
		return now - slam.cancelledAt < CANCEL_TIME
	end

	-- The hit comes first, to the front; then the body turns
	local turnFrom = read("TurnDelay", 0.14)
	local fullTurn = 2 * math.pi - getTilt()
	local height = getHeight(slam)
	local speed = slam.root.AssemblyLinearVelocity.Y
	slam.height = height
	if not slam.landedAt and time > turnFrom and speed < 5 and height <= LAND_REACH then
		slam.landedAt = now
	end
	if time > turnFrom and slam.turned < fullTurn then
		-- Just fast enough to be round when the feet touch the ground, within limits
		local fall = if slam.landedAt
			then 0
			else (speed + math.sqrt(speed * speed + 2 * Workspace.Gravity * math.max(height, 0))) / Workspace.Gravity
		local fastest = fullTurn / math.max(read("TurnTimeMin", 0.26), 0.05)
		local slowest = fullTurn / math.max(read("TurnTimeMax", 0.5), 0.05)
		local rate = math.clamp((fullTurn - slam.turned) / math.max(fall, 0.001), math.min(slowest, fastest), fastest)
		slam.turned = math.min(slam.turned + rate * dt, fullTurn)
	end
	if slam.landedAt and not slam.crouchedAt and fullTurn - slam.turned < math.rad(75) then
		slam.crouchedAt = now
	end
	local crouchedAt = slam.crouchedAt
	if crouchedAt then
		return now - crouchedAt < CROUCH_TIME + read("LandHold", 0.24) + math.max(read("ReturnTime", 0.22), 0.01)
	end
	return time < MAX_TIME
end

local function getPose(slam: Slam, now: number): (Pose, number)
	local time = now - slam.startedAt
	local windUp = math.max(read("WindUp", 0.08), 0.01)
	local swingTime = math.max(read("SwingTime", 0.08), 0.01)
	-- The arm is highest at the end of the wind-up, hammers down, and then stays out while the body turns
	local swing = math.clamp((time - windUp) / swingTime, 0, 1)
	local out = smooth((time - windUp - swingTime) / 0.1)
	local pose = airPose(getTilt() + slam.turned, 185 + (50 - 185) * (1 - (1 - swing) ^ 2), out)
	local weight = smooth(time / windUp)

	local crouchedAt = slam.crouchedAt
	if crouchedAt then
		local crouch = now - crouchedAt
		pose = mix(pose, landPose(), smooth(crouch / CROUCH_TIME))
		local back = crouch - CROUCH_TIME - read("LandHold", 0.24)
		weight = math.min(weight, 1 - smooth(back / math.max(read("ReturnTime", 0.22), 0.01)))
	end
	if slam.cancelledAt then
		weight *= math.clamp(1 - (now - slam.cancelledAt) / CANCEL_TIME, 0, 1)
	end
	-- Close to the ground the body hops while it turns, because the jump is often over before the turn
	local hop = read("Hop", 1.2) * math.sin(math.pi * slam.turned / (2 * math.pi - getTilt())) * (1 - math.clamp(slam.height / 3, 0, 1))
	pose.Body = CFrame.new(0, hop, 0) * pose.Body
	return pose, weight
end

local function write(slam: Slam, pose: Pose, weight: number)
	for name, joint in slam.joints do
		local motor = joint.motor
		local wanted: CFrame
		if name == "RootJoint" then
			wanted = motor.C0:Inverse() * pose.Body * motor.C1
		else
			local axes = motor.C0.Rotation
			wanted = axes:Inverse() * pose[name] * axes
		end
		local base = motor.Transform
		local written = if weight >= 1 then wanted else base:Lerp(wanted, weight)
		joint.base = base
		joint.written = written
		motor.Transform = written
	end
end

-- Takes the slam off the joints. SwipePose.Restore calls it
function SlamPose.Restore()
	for _, slam in slams do
		for _, joint in slam.joints do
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

-- Puts the slam on the joints as they are now. SwipePose.Update calls it, maybe several times per frame
function SlamPose.Update()
	local now = os.clock()
	for character, slam in slams do
		-- SkillPose writes the same joints, and a limp body has none
		local isTaken = character:GetAttribute("SkillPose") ~= nil or not slam.joints["Right Shoulder"].motor.Enabled
		if isTaken or not character:IsDescendantOf(Workspace) then
			slam.cancelledAt = slam.cancelledAt or now
			slam.isOver = true
			slams[character] = nil
			continue
		end
		if not slam.cancelledAt and isInterrupted(slam) then
			slam.cancelledAt = now
		end
		if not advance(slam, now) then
			slam.isOver = true
			slams[character] = nil
		elseif slam.isPosed then
			local pose, weight = getPose(slam, now)
			write(slam, pose, weight)
		end
	end
end

return SlamPose
