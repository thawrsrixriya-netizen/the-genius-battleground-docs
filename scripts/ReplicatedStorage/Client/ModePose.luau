--!strict
-- The body while lightning mode turns on (R): the hands come out of the pockets, the arms open wide while the body floats up a
-- little, then it comes down low with the right hand on the ground, and stands up. Looks only, on every client, for players.
-- It starts by itself when the server sets the character attribute UsingSkill to "LightningMode". ModeEffect draws the lightning.
-- SwipePose passes Restore and Update on, so this lies on top of the standing, walking and jumping poses and of the attacks.
-- Only Motor6D.Transform changes: the root part, and with it movement, hitboxes and damage, does not notice any of this.
-- The values to change are the attributes in ReplicatedStorage.Effects.ModeStart. The times up to the landing are shares of
-- CombatConfig.Skills.LightningMode.WindUp, so they stay in step with the server when that changes.
-- With an AnimationId in ReplicatedStorage.Animations.Skills.LightningMode.Activate that animation plays instead.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CombatConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CombatConfig"))
local settings = ReplicatedStorage:WaitForChild("Effects"):WaitForChild("ModeStart")
local animation = ReplicatedStorage:WaitForChild("Animations"):WaitForChild("Skills"):WaitForChild("LightningMode"):WaitForChild("Activate")

local SKILL_ID = "LightningMode" -- value of the character attribute UsingSkill during the wind-up
local CANCEL_TIME = 0.08 -- seconds back to normal when a hit cancels it, or an attack, block or dash follows
local WALK_TIME = 0.12 -- the same when the player walks or jumps off
local LATE_LAND_TIME = 0.1 -- seconds down to the hand when the feet touch the ground late, after a fall
local LIFT_TIME = 0.2 -- seconds until the body floats when the feet touch the ground during the pose
local MAX_TIME = 4 -- seconds after which a fall that does not end is given up
local JUMP_SPEED = 30 -- studs per second upwards that counts as a jump. The feet bounce up more slowly after a long fall
local MAX_SINK = 0.33 -- studs a corner of a foot may be below the ground, as in the standing pose
local STAND_HEIGHT = 3 -- studs from the ground to the root of a standing R6 character
local GROUND_REACH = 60 -- studs below the root in which ground is looked for
local LAND_REACH = 0.35 -- studs above STAND_HEIGHT that already count as standing
-- A hit during the wind-up. The server cancels the skill for the same reasons
local HITS = { "Stunned", "KnockedDown", "Grabbed" }
-- After the wind-up the player is free, and any of these ends the pose
local ACTIONS = { "Blocking", "Punching", "Dashing", "UsingSkill", "Vanished" }
local JOINTS = { "RootJoint", "Neck", "Left Shoulder", "Right Shoulder", "Left Hip", "Right Hip" }

type Joint = {
	motor: Motor6D,
	from: CFrame, -- Transform on screen just before the start
	base: CFrame, -- Transform without this pose
	written: CFrame?, -- Transform with it, only during the frame
}
-- Body: the torso in the space of the root. The others: rotations of head, arms and legs in the space of the torso
type Pose = { [string]: CFrame }
export type Start = {
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	joints: { [string]: Joint },
	ray: RaycastParams,
	isPosed: boolean, -- false while a real animation plays
	windUp: number, -- seconds
	startedAt: number,
	updatedAt: number,
	floatShare: number, -- 0: falling, the body is not lifted. 1: from the ground
	downAt: number?, -- when the body began to go down to the ground
	downTime: number, -- seconds that takes
	castEndedAt: number?, -- when the server turned the mode on
	cancelledAt: number?,
	cancelTime: number,
	weight: number, -- how much of the pose was shown before it was cancelled
	isOver: boolean,
}

local starts: { [Model]: Start } = {}
-- The joints as they were last on screen. TGBStandingIdle drops its pose as soon as a skill starts, before this script notices it
local shown: { [Model]: { [string]: CFrame } } = {}

local ModePose = {}

local function read(name: string, default: number): number
	local value = settings:GetAttribute(name)
	return if type(value) == "number" then value else default
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Degrees. pitch lifts a limb forward (the body: leans back), yaw turns to the left, roll tips the top to the left (a limb: its end to the right)
local function turn(yaw: number, pitch: number, roll: number): CFrame
	return CFrame.fromOrientation(math.rad(pitch), math.rad(yaw), math.rad(roll))
end

-- body: rotation of the torso. The limbs are given as seen from the root, whatever the torso does
local function newPose(height: number, body: CFrame, neck: CFrame, armL: CFrame, armR: CFrame, legL: CFrame, legR: CFrame): Pose
	local toBody = body:Inverse()
	return {
		Body = CFrame.new(0, height, 0) * body,
		Neck = neck,
		["Left Shoulder"] = toBody * armL,
		["Right Shoulder"] = toBody * armR,
		["Left Hip"] = toBody * legL,
		["Right Hip"] = toBody * legR,
	}
end

-- Hands just out of the pockets, a little lower, ready to rise
local function gatherPose(): Pose
	return newPose(-0.28, turn(18, -16, 0), turn(-8, -10, 0), turn(18, -28, -10), turn(18, -22, 10), turn(18, -32, -5), turn(5, 28, 5))
end

-- Arms open to both sides with the hands below the shoulders, head back, legs hanging. drift: 0 to 1 while it floats
local function openPose(drift: number, float: number): Pose
	local arm = read("ArmAngle", 53) + 2 * drift
	local back = read("ArmBack", 5) + 2 * drift
	local lean = read("LeanBack", 6)
	return newPose(
		float + 0.12 * drift,
		turn(0, lean, 0),
		turn(0, 14 + 4 * drift, 0),
		turn(back, 0, -arm),
		turn(-back, 0, arm),
		turn(0, 10 - 4 * drift, -7),
		turn(0, -26 - 4 * drift, 7)
	)
end

-- Low on the ground: right hand down, left arm back, one leg in front and one stretched out behind
local function landPose(): Pose
	local body = turn(22, -48, -14)
	local shoulder = body * Vector3.new(1, 0.5, 0)
	-- The straight arm reaches 1.5 studs below the shoulder, and its hand should just touch the ground
	local height = -STAND_HEIGHT + 1.48 - shoulder.Y
	return newPose(height, body, turn(-10, 38, 0), turn(15, -50, -15), turn(0, 8, 6), turn(25, 80, 0), turn(-20, -90, 0))
end

local function toTransform(name: string, motor: Motor6D, value: CFrame): CFrame
	if name == "RootJoint" then
		return motor.C0:Inverse() * value * motor.C1
	end
	local axes = motor.C0.Rotation
	return axes:Inverse() * value * axes
end

-- Studs the body has to be lifted so that the feet do not go through the ground, for example while it stands up
local function getFootLift(transforms: { [string]: CFrame }, joints: { [string]: Joint }): number
	local rootMotor = joints.RootJoint.motor
	local body = rootMotor.C0 * transforms.RootJoint * rootMotor.C1:Inverse()
	local lowest = 0
	for _, name in { "Left Hip", "Right Hip" } do
		local motor = joints[name].motor
		local leg = body * motor.C0 * transforms[name] * motor.C1:Inverse()
		local half = (if motor.Part1 then motor.Part1.Size else Vector3.new(1, 2, 1)) / 2
		local reach = math.abs(leg.XVector.Y) * half.X + math.abs(leg.YVector.Y) * half.Y + math.abs(leg.ZVector.Y) * half.Z
		lowest = math.min(lowest, leg.Y - reach)
	end
	return math.max(-STAND_HEIGHT - MAX_SINK - lowest, 0)
end

local function hasAny(character: Model, names: { string }): boolean
	for _, name in names do
		if character:GetAttribute(name) then
			return true
		end
	end
	return false
end

-- Studs from the feet to the ground. Looks through characters
local function getHeight(start: Start): number
	local position = start.root.Position
	for _ = 1, 5 do
		local hit = Workspace:Raycast(position, Vector3.new(0, -GROUND_REACH, 0), start.ray)
		if not hit then
			return GROUND_REACH
		end
		local model = hit.Instance:FindFirstAncestorOfClass("Model")
		if not model or not model:FindFirstChildOfClass("Humanoid") then
			return position.Y - hit.Position.Y - STAND_HEIGHT
		end
		start.ray:AddToFilter(model)
	end
	return GROUND_REACH
end

local function isGrounded(start: Start): boolean
	return start.root.AssemblyLinearVelocity.Y < 5 and getHeight(start) <= LAND_REACH
end

local function begin(character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root, torso = character:FindFirstChild("HumanoidRootPart"), character:FindFirstChild("Torso")
	if not humanoid or not root or not root:IsA("BasePart") or not torso then
		return
	end
	local last = shown[character]
	local joints: { [string]: Joint } = {}
	for _, name in JOINTS do
		local motor = (if name == "RootJoint" then root else torso):FindFirstChild(name)
		if not motor or not motor:IsA("Motor6D") then
			return
		end
		joints[name] = { motor = motor, from = if last then last[name] else motor.Transform, base = motor.Transform, written = nil }
	end
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	ray.FilterDescendantsInstances = { character }
	ray.RespectCanCollide = true
	local now = os.clock()
	local start: Start = {
		character = character,
		humanoid = humanoid,
		root = root,
		joints = joints,
		ray = ray,
		isPosed = not (animation:IsA("Animation") and animation.AnimationId ~= ""),
		windUp = math.max(CombatConfig.Skills.LightningMode.WindUp, 0.05),
		startedAt = now,
		updatedAt = now,
		floatShare = 0,
		downAt = nil,
		downTime = 0,
		castEndedAt = nil,
		cancelledAt = nil,
		cancelTime = CANCEL_TIME,
		weight = 1,
		isOver = false,
	}
	start.floatShare = if isGrounded(start) then 1 else 0
	starts[character] = start
end

local function cancel(start: Start, now: number, seconds: number)
	start.cancelledAt = now
	start.cancelTime = seconds
end

local function checkInterrupts(start: Start, now: number)
	local character = start.character
	if start.humanoid.Health <= 0 or hasAny(character, HITS) then
		cancel(start, now, CANCEL_TIME)
		return
	end
	if not start.castEndedAt then
		if character:GetAttribute("UsingSkill") == SKILL_ID then
			return
		elseif character:GetAttribute("Mode") ~= "Lightning" then
			cancel(start, now, CANCEL_TIME)
			return
		end
		start.castEndedAt = now
	end
	-- DashAttachment exists on the own client from the first moment of a dash, before the server's answer
	if hasAny(character, ACTIONS) or start.root:FindFirstChild("DashAttachment") then
		cancel(start, now, CANCEL_TIME)
		return
	end
	local velocity = start.root.AssemblyLinearVelocity
	local isWalking = start.humanoid.MoveDirection.Magnitude > 0.1 or Vector2.new(velocity.X, velocity.Z).Magnitude > 2
	if isWalking or velocity.Y > JUMP_SPEED then
		cancel(start, now, WALK_TIME)
	end
end

-- Share of the wind-up that is over. More than 1 after it
function ModePose.GetProgress(start: Start, now: number): number
	return (now - start.startedAt) / start.windUp
end

-- Moves it on. Returns how much of the pose is shown, or nil when it is over
local function advance(start: Start, now: number): number?
	local dt = now - start.updatedAt
	start.updatedAt = now
	if start.cancelledAt then
		local left = 1 - (now - start.cancelledAt) / start.cancelTime
		return if left > 0 then start.weight * left else nil
	end

	local fallAt, landAt = read("FallAt", 0.76), read("LandAt", 0.87)
	local progress = ModePose.GetProgress(start, now)
	local downAt = start.downAt
	if not downAt and isGrounded(start) then
		if progress >= fallAt then
			local isLate = start.floatShare < 1 or progress > fallAt + 0.15
			start.downTime = if isLate then LATE_LAND_TIME else math.max((landAt - fallAt) * start.windUp, 0.05)
			start.downAt = now
			downAt = now
		else
			start.floatShare = math.min(start.floatShare + dt / LIFT_TIME, 1)
		end
	end
	local castEndedAt = start.castEndedAt
	if downAt and castEndedAt then
		local returnAt = math.max(downAt + start.downTime, castEndedAt) + read("LandHold", 0.22)
		local x = (now - returnAt) / math.max(read("ReturnTime", 0.45), 0.01)
		start.weight = 1 - smooth(x)
		return if x < 1 then start.weight else nil
	end
	return if now - start.startedAt < MAX_TIME then 1 else nil
end

local function write(start: Start, now: number, weight: number)
	local progress = ModePose.GetProgress(start, now)
	local handOutAt, openAt, fallAt = read("HandOutAt", 0.19), read("OpenAt", 0.54), read("FallAt", 0.76)
	local toGather = smooth(progress / math.max(handOutAt, 0.01))
	local x = math.clamp((progress - handOutAt) / math.max(openAt - handOutAt, 0.01), 0, 1)
	local toOpen = smooth(x * 1.2) -- the arms are a little ahead of the body
	local drift = smooth((progress - openAt) / math.max(fallAt - openAt, 0.01))
	local gather, open = gatherPose(), openPose(drift, read("Float", 1.3) * start.floatShare)
	local down = if start.downAt then math.clamp((now - start.downAt) / start.downTime, 0, 1) else 0
	local land = landPose()

	local transforms: { [string]: CFrame } = {}
	for name, joint in start.joints do
		local motor = joint.motor
		local poseName = if name == "RootJoint" then "Body" else name
		local isBody = name == "RootJoint"
		local pose = gather[poseName]:Lerp(open[poseName], if isBody then smooth(x) else toOpen)
		if down > 0 then
			pose = pose:Lerp(land[poseName], if isBody then down * down else smooth(down))
		end
		local wanted = joint.from:Lerp(toTransform(name, motor, pose), toGather)
		local base = motor.Transform
		joint.base = base
		transforms[name] = if weight >= 1 then wanted else base:Lerp(wanted, weight)
	end
	if start.floatShare >= 1 or start.downAt then
		local axes = start.joints.RootJoint.motor.C0
		local lift = CFrame.new(0, getFootLift(transforms, start.joints), 0)
		transforms.RootJoint = axes:Inverse() * lift * axes * transforms.RootJoint
	end
	for name, joint in start.joints do
		joint.written = transforms[name]
		joint.motor.Transform = transforms[name]
	end
end

-- The one that is going on for this character, or nil
function ModePose.Get(character: Model): Start?
	return starts[character]
end

-- True from the moment the electricity catches until the wind-up is over. LightningLimbs draws it from then on
function ModePose.IsCharged(character: Model): boolean
	local start = starts[character]
	return start ~= nil
		and start.cancelledAt == nil
		and start.castEndedAt == nil
		and character:GetAttribute("UsingSkill") == SKILL_ID
		and ModePose.GetProgress(start, os.clock()) >= read("SparkAt", 0.24)
end

-- Takes the pose off the joints. SwipePose.Restore calls it
function ModePose.Restore()
	for _, start in starts do
		for _, joint in start.joints do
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

-- Puts the pose on the joints as they are now. SwipePose.Update calls it, maybe several times per frame
function ModePose.Update()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character and character:GetAttribute("UsingSkill") == SKILL_ID and not starts[character] and character:IsDescendantOf(Workspace) then
			begin(character)
		end
	end
	local now = os.clock()
	for character, start in starts do
		-- SkillPose writes the same joints, and a limp body has none
		local isTaken = character:GetAttribute("SkillPose") ~= nil or not start.joints["Right Shoulder"].motor.Enabled
		if not start.cancelledAt then
			checkInterrupts(start, now)
		end
		local weight = if isTaken or not character:IsDescendantOf(Workspace) then nil else advance(start, now)
		if not weight then
			start.cancelledAt = start.cancelledAt or now
			start.isOver = true
			-- Kept until the wind-up is over, so that it does not start again
			if character:GetAttribute("UsingSkill") ~= SKILL_ID or not character:IsDescendantOf(Workspace) then
				starts[character] = nil
			end
		elseif start.isPosed then
			write(start, now, weight)
		end
	end
end

-- Before the next frame is animated, the joints are still as they were on screen
RunService.PreRender:Connect(function()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local torso = character and character:FindFirstChild("Torso")
		if not character or not root or not torso or character:GetAttribute("UsingSkill") then
			continue
		end
		local transforms = shown[character]
		if not transforms then
			transforms = {}
			shown[character] = transforms
		end
		for _, name in JOINTS do
			local motor = (if name == "RootJoint" then root else torso):FindFirstChild(name)
			transforms[name] = if motor and motor:IsA("Motor6D") then motor.Transform else CFrame.identity
		end
	end
	for character in shown do
		if not character.Parent then
			shown[character] = nil
		end
	end
end)

return ModePose
