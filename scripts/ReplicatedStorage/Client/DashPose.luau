--!strict
-- The body during a dash. It tips into the direction of the dash within a tenth of a second, the leg and the arm on the other side
-- trail behind, and it rises slowly out of that into standing, walking or running. Looks only, on every client.
-- SwipePose passes Restore and Update on: this lies on top of standing, walking and jumping, and below the swipe of a punch,
-- the slam and the uppercut, so an attack never waits for it. DashBlend, on top of all, makes the way into the first pose soft.
-- When a forward dash hits, TGBStandingIdle takes over with the pose of the impact.
-- Only Motor6D.Transform changes: the root part, and with it movement, hitboxes and damage, does not notice any of this.
-- The values to change are the attributes in ReplicatedStorage.Effects.DashPose.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local DashBlend = require(ReplicatedStorage:WaitForChild("Client"):WaitForChild("DashBlend"))
local CombatConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CombatConfig")) :: any
local settings = ReplicatedStorage:WaitForChild("Effects"):WaitForChild("DashPose")

local CANCEL_TIME = 0.1 -- seconds until it is gone when something interrupts it
local STAND_HEIGHT = 3 -- studs from the ground to the root of a standing R6 character
local WALK_SPEED = 2 -- studs per second from which the character counts as moving on after the dash
local ESCAPE_SPEED = 12 -- studs per second from which the direction of an escape dash is known
local DIAGONAL = 0.7 -- share of the speed that has to go to the side for a side dash
-- Any of these on the character ends the pose. Stunned does not, because a missed forward dash stuns the attacker
local INTERRUPTS = { "KnockedDown", "Grabbed", "Blocking", "UsingSkill" }
local JOINTS = { "RootJoint", "Neck", "Left Shoulder", "Right Shoulder", "Left Hip", "Right Hip" }

-- Degrees, three for each part in the order of JOINTS: yaw, pitch, roll as seen from the root, not from the torso.
-- pitch lifts a limb forward (the body leans back), yaw turns to the left, roll tips the top to the left (a limb: its end to the right)
type Pose = { number }
type Clip = {
	first: Pose, -- the deepest pose, right after the start
	last: Pose, -- at the end of the dash. From here it blends over into what lies below
	from: number, -- shares of the duration of the dash between which first turns into last
	to: number,
	lean: string, -- attribute with the degrees the body leans in first
	leanIndex: number,
}

-- The legs stay close together: both trail behind the body, which does most of the tipping
local RIGHT: Clip = {
	first = { -8, -16, -45, 0, -4, -14, 22, 0, -106, 0, 28, 8, 8, 0, -60, 0, -18, -50 },
	last = { -4, -10, -17, 0, 0, -5, 12, 0, -52, 0, 12, 16, 4, 0, -26, 0, -14, -21 },
	from = 0.5,
	to = 1.05,
	lean = "SideLean",
	leanIndex = 3,
}
local BACK: Clip = {
	first = { 12, 36, 0, 0, 6, 0, 0, 78, -28, 0, -12, 14, 0, 56, -4, 0, 36, 2 },
	last = { 6, 14, 0, 0, 2, 0, 0, 38, -18, 0, -8, 12, 0, 28, -3, 0, 8, 2 },
	from = 0.5,
	to = 1.05,
	lean = "BackLean",
	leanIndex = 2,
}
-- The right arm is drawn back at first and punches at the end
local FORWARD: Clip = {
	first = { -20, -45, 0, 0, -8, 0, 0, 42, -14, 0, -78, 24, 0, -62, -3, 0, -40, 2 },
	last = { 24, -30, 0, 0, -4, 0, 0, -46, -20, 0, 90, 0, 0, -32, -3, 0, 4, 2 },
	from = 0.5,
	to = 0.8,
	lean = "ForwardLean",
	leanIndex = 2,
}
-- Without the punch: for the escape dash, and in lightning mode, where the backhand comes instead
local FORWARD_PLAIN: Clip = {
	first = FORWARD.first,
	last = { -6, -18, 0, 0, -2, 0, 0, 20, -14, 0, -36, 18, 0, -30, -3, 0, -6, 2 },
	from = 0.5,
	to = 1.05,
	lean = "ForwardLean",
	leanIndex = 2,
}

type Joint = {
	motor: Motor6D,
	base: CFrame, -- Transform without the pose
	written: CFrame?, -- Transform with it, only during the frame
}
type State = {
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	joints: { Joint },
	direction: string?, -- as in the last frame, see DashBlend.GetDirection
	clip: Clip?, -- nil: nothing to do
	isMirrored: boolean,
	duration: number,
	startedAt: number,
	recovered: number, -- 0 during the dash, 1 when the pose is gone
	cancelledAt: number?,
	impactAt: any, -- the last ForwardImpactAt
	updatedAt: number,
}

local states: { [Player]: State } = {}
local pose: Pose = table.create(18, 0)

local DashPose = {}

local function read(name: string, default: number): number
	local value = settings:GetAttribute(name)
	return if type(value) == "number" then value else default
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function bind(character: Model): State?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root, torso = character:FindFirstChild("HumanoidRootPart"), character:FindFirstChild("Torso")
	if not humanoid or not root or not root:IsA("BasePart") or not torso then
		return nil
	end
	local joints: { Joint } = {}
	for i, name in JOINTS do
		local motor = (if i == 1 then root else torso):FindFirstChild(name)
		if not motor or not motor:IsA("Motor6D") then
			return nil
		end
		joints[i] = { motor = motor, base = motor.Transform, written = nil }
	end
	return {
		character = character,
		humanoid = humanoid,
		root = root,
		joints = joints,
		direction = nil,
		clip = nil,
		isMirrored = false,
		duration = 0,
		startedAt = 0,
		recovered = 0,
		cancelledAt = nil,
		impactAt = character:GetAttribute("ForwardImpactAt"),
		updatedAt = os.clock(),
	}
end

-- "Escape" does not say where to, so that comes from the movement. nil: not known yet
local function getEscapeDirection(state: State): string?
	local velocity = state.root.CFrame:VectorToObjectSpace(state.root.AssemblyLinearVelocity)
	local speed = math.sqrt(velocity.X ^ 2 + velocity.Z ^ 2)
	if speed < ESCAPE_SPEED then
		return nil
	elseif math.abs(velocity.X) >= speed * DIAGONAL then
		return if velocity.X > 0 then "Right" else "Left"
	end
	return if velocity.Z > 0 then "Back" else "Forward"
end

local function start(state: State, direction: string, isEscape: boolean, now: number)
	local config = CombatConfig.Dash[direction]
	if not config then
		return
	end
	state.clip = if direction == "Forward"
		then (if isEscape then FORWARD_PLAIN else FORWARD)
		elseif direction == "Back" then BACK
		else RIGHT
	state.isMirrored = direction == "Left"
	state.duration = config.Duration
	state.startedAt = now
	state.recovered = 0
	state.cancelledAt = nil
end

local function isInterrupted(state: State): boolean
	for _, name in INTERRUPTS do
		if state.character:GetAttribute(name) then
			return true
		end
	end
	return false
end

local function turn(index: number): CFrame
	local i = index * 3
	return CFrame.fromOrientation(math.rad(pose[i - 1]), math.rad(pose[i - 2]), math.rad(pose[i]))
end

-- Lowest point of the sole of a leg. side: -1 left, 1 right. The leg turns around the upper outer edge
local function getSole(body: CFrame, leg: CFrame, side: number): number
	local hip = (body * Vector3.new(side, -1, 0)).Y
	local lowest = math.huge
	for _, x in { 0, -side } do
		for _, z in { -0.5, 0.5 } do
			lowest = math.min(lowest, (leg * Vector3.new(x, -2, z)).Y)
		end
	end
	return hip + lowest
end

local function write(state: State, clip: Clip, time: number, weight: number)
	local alpha = smooth((time / state.duration - clip.from) / (clip.to - clip.from))
	for i = 1, 18 do
		local first = clip.first[i]
		if i == clip.leanIndex then
			first = math.sign(first) * read(clip.lean, math.abs(first))
		end
		pose[i] = first + (clip.last[i] - first) * alpha
	end
	if state.isMirrored then
		for i = 1, 18, 3 do
			pose[i], pose[i + 2] = -pose[i], -pose[i + 2]
		end
		for i = 7, 9 do -- left and right arm, left and right leg
			pose[i], pose[i + 3] = pose[i + 3], pose[i]
			pose[i + 6], pose[i + 9] = pose[i + 9], pose[i + 6]
		end
	end

	local body = turn(1)
	local left, right = turn(5), turn(6)
	-- The lower foot stays on the ground, so the body goes down as the legs spread
	local height = -STAND_HEIGHT - math.min(getSole(body, left, -1), getSole(body, right, 1))
	body = CFrame.new(0, height, 0) * body
	local toBody = body.Rotation:Inverse()
	for i, joint in state.joints do
		local motor = joint.motor
		local base = motor.Transform
		local wanted: CFrame
		if i == 1 then
			wanted = motor.C0:Inverse() * body * motor.C1
		else
			local axes = motor.C0.Rotation
			wanted = axes:Inverse() * toBody * turn(i) * axes
		end
		local written = if weight >= 1 then wanted else base:Lerp(wanted, weight)
		joint.base = base
		joint.written = written
		motor.Transform = written
	end
end

local function update(state: State, now: number)
	local dt = now - state.updatedAt
	state.updatedAt = now
	local direction = DashBlend.GetDirection(state.character)
	if direction ~= state.direction then
		if direction == "Escape" then
			local escape = getEscapeDirection(state)
			if escape then
				start(state, escape, true, now)
				DashBlend.Start(state.character, "InTime") -- the direction may be known a frame after the dash has started
				state.direction = direction
			end
			-- Otherwise it is looked up again in the next frame
		else
			if direction then
				start(state, direction, false, now)
			end
			state.direction = direction
		end
	end

	local impactAt = state.character:GetAttribute("ForwardImpactAt")
	if impactAt ~= state.impactAt then
		state.impactAt = impactAt
		if state.clip == FORWARD then
			state.clip = nil
		end
	end
	if state.clip == FORWARD and state.character:GetAttribute("LightningForward") then
		state.clip = FORWARD_PLAIN
	end
	local clip = state.clip
	if not clip then
		return
	end
	-- SkillPose writes the same joints, and a limp body has none
	if state.humanoid.Health <= 0 or state.character:GetAttribute("SkillPose") or not state.joints[3].motor.Enabled then
		state.clip = nil
		return
	end
	if not direction then
		local velocity = state.root.AssemblyLinearVelocity
		local isMoving = velocity.X ^ 2 + velocity.Z ^ 2 > WALK_SPEED ^ 2
		local seconds = if isMoving then read("MoveRecoverTime", 0.3) else read("RecoverTime", 0.5)
		state.recovered += dt / math.max(seconds, 0.01)
	end
	if not state.cancelledAt and isInterrupted(state) then
		state.cancelledAt = now
	end
	local cancel = if state.cancelledAt then 1 - (now - state.cancelledAt) / CANCEL_TIME else 1
	if state.recovered >= 1 or cancel <= 0 then
		state.clip = nil
		return
	end
	-- Quick at first, then slower and slower
	write(state, clip, now - state.startedAt, (1 - state.recovered) ^ 2 * cancel)
end

-- Takes the pose off the joints. SwipePose.Restore calls it
function DashPose.Restore()
	for _, state in states do
		for _, joint in state.joints do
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
function DashPose.Update()
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local state = states[player]
		if not character or not character:IsDescendantOf(Workspace) then
			states[player] = nil
			continue
		end
		if not state or state.character ~= character or not state.joints[6].motor.Parent then
			local bound = bind(character)
			states[player] = bound :: any
			if not bound then
				continue
			end
			state = bound
		end
		update(state, now)
	end
end

Players.PlayerRemoving:Connect(function(player)
	states[player] = nil
end)

return DashPose
