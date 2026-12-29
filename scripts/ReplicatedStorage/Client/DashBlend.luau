--!strict
-- Takes the jerks out of the dash motion. When a dash starts, ends or hits, the pose below changes at once; this keeps the body
-- where it was on screen and lets the difference die away softly, going on with the speed each joint had. Looks only, on every client.
-- It does not make poses: those come from TGBStandingIdle (forward, left, right) and MovementAnimation (back, escape dash).
-- SwipePose passes Restore and Update on, so this lies on top of everything else that writes the joints of a player.
-- Only Motor6D.Transform changes: the root part, and with it movement, hitboxes and damage, does not notice any of this.
-- The values to change are the attributes in ReplicatedStorage.Effects.DashBlend.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local settings = ReplicatedStorage:WaitForChild("Effects"):WaitForChild("DashBlend")
local localPlayer = Players.LocalPlayer :: Player

local JOINTS = { "RootJoint", "Neck", "Left Shoulder", "Right Shoulder", "Left Hip", "Right Hip" }
local SETTLE = 3.9 -- a critically damped spring has 10% of the difference left after this many times 1 / its rate
local GIVE_UP = 3 -- times the blend time after which nothing visible is left
local MAX_START = 0.5 -- largest starting speed, as a share of rate * difference, so that no joint swings past its goal
-- Something else moves the joints directly, or they are loose
local TAKEN = { "SkillPose", "KnockedDown", "Grabbed" }

type Joint = {
	motor: Motor6D,
	shown: CFrame, -- Transform on screen in the last frame
	turnSpeed: Vector3, -- radians per second on screen, in the axes of the joint
	moveSpeed: Vector3,
	turnOff: Vector3, -- difference to the pose below when the blend started, as axis * angle
	moveOff: Vector3,
	turnStart: Vector3, -- its speed at that moment
	moveStart: Vector3,
	base: CFrame, -- Transform without the blend
	written: CFrame?, -- Transform with it, only during the frame
}
type State = {
	character: Model,
	humanoid: Humanoid,
	joints: { Joint },
	direction: string?,
	time: number?, -- blend time in seconds. nil: nothing to do
	startedAt: number,
	isNew: boolean, -- started in this frame, so the difference is still measured
	shownAt: number,
	frameTime: number, -- seconds between the last two frames on screen
}

local states: { [Player]: State } = {}

local DashBlend = {}

local function read(name: string, default: number): number
	local value = settings:GetAttribute(name)
	return if type(value) == "number" then value else default
end

local function toVector(rotation: CFrame): Vector3
	local axis, angle = rotation:ToAxisAngle()
	if angle > math.pi then
		angle -= 2 * math.pi
	end
	return if math.abs(angle) < 1e-5 then Vector3.zero else axis * angle
end

local function toRotation(vector: Vector3): CFrame
	local angle = vector.Magnitude
	return if angle < 1e-5 then CFrame.identity else CFrame.fromAxisAngle(vector / angle, angle)
end

local function limit(vector: Vector3, longest: number): Vector3
	local length = vector.Magnitude
	return if length > longest then vector * (longest / length) else vector
end

-- The dash this character shows now: "Forward", "Back", "Left", "Right", "Escape" or nil.
-- The own client knows it before the server answers: DashInput keeps DashAttachment while it moves the character.
-- Only the end of the own forward dash comes from the server, because that decides whether it hit.
function DashBlend.GetDirection(character: Model): string?
	local direction = character:GetAttribute("Dashing") :: string?
	if character ~= localPlayer.Character then
		return direction
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	local attachment = root and root:FindFirstChild("DashAttachment")
	if attachment then
		return attachment:GetAttribute("Direction") :: string? or direction
	end
	return if direction == "Forward" then direction else nil
end

local function bind(character: Model): State?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root, torso = character:FindFirstChild("HumanoidRootPart"), character:FindFirstChild("Torso")
	if not humanoid or not root or not torso then
		return nil
	end
	local joints: { Joint } = {}
	for i, name in JOINTS do
		local motor = (if i == 1 then root else torso):FindFirstChild(name)
		if not motor or not motor:IsA("Motor6D") then
			return nil
		end
		joints[i] = {
			motor = motor,
			shown = motor.Transform,
			turnSpeed = Vector3.zero,
			moveSpeed = Vector3.zero,
			turnOff = Vector3.zero,
			moveOff = Vector3.zero,
			turnStart = Vector3.zero,
			moveStart = Vector3.zero,
			base = motor.Transform,
			written = nil,
		}
	end
	return {
		character = character,
		humanoid = humanoid,
		joints = joints,
		direction = nil,
		time = nil,
		startedAt = 0,
		isNew = false,
		shownAt = os.clock(),
		frameTime = 0,
	}
end

local function start(state: State, seconds: number)
	state.time = math.max(seconds, 0.01)
	-- What is written now is on screen one frame after shown, so the blend is already one frame old. Otherwise the body stands still for a frame
	state.startedAt = state.shownAt - math.min(state.frameTime, 0.05)
	state.isNew = true
end

local function isTaken(state: State): boolean
	if state.humanoid.Health <= 0 or not state.joints[3].motor.Enabled then
		return true
	end
	for _, name in TAKEN do
		if state.character:GetAttribute(name) then
			return true
		end
	end
	return false
end

local function write(state: State, now: number)
	local seconds = state.time :: number
	local age = now - state.startedAt
	if age > seconds * GIVE_UP then
		state.time = nil
		return
	end
	local rate = SETTLE / seconds
	local decay = math.exp(-rate * age)
	for _, joint in state.joints do
		local base = joint.motor.Transform
		if joint.written and base:FuzzyEq(joint.written, 0.0001) then
			continue -- a second call without a change in between
		end
		if state.isNew then
			local off = base:Inverse() * joint.shown
			joint.turnOff, joint.moveOff = toVector(off), base:VectorToObjectSpace(joint.shown.Position - base.Position)
			joint.turnStart = limit(joint.turnSpeed, MAX_START * rate * joint.turnOff.Magnitude)
			joint.moveStart = limit(joint.moveSpeed, MAX_START * rate * joint.moveOff.Magnitude)
		end
		local turnLeft = (joint.turnOff + (joint.turnStart + joint.turnOff * rate) * age) * decay
		local moveLeft = (joint.moveOff + (joint.moveStart + joint.moveOff * rate) * age) * decay
		local written = base * CFrame.new(moveLeft) * toRotation(turnLeft)
		joint.base = base
		joint.written = written
		joint.motor.Transform = written
	end
end

-- Blends over from the pose on screen, for a change of the pose that is not the start or the end of a dash
function DashBlend.Start(character: Model, name: string)
	for _, state in states do
		if state.character == character then
			start(state, read(name, 0.1))
		end
	end
end

-- Takes the blend off the joints. SwipePose.Restore calls it
function DashBlend.Restore()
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

-- Puts the blend on the joints as they are now. SwipePose.Update calls it, maybe several times per frame
function DashBlend.Update()
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local state = states[player]
		if not character or not character.Parent then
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
		local direction = DashBlend.GetDirection(character)
		if direction ~= state.direction then
			state.direction = direction
			-- An impact in the same frame has its own time
			if not state.isNew then
				start(state, if direction then read("InTime", 0.13) else read("OutTime", 0.26))
			end
		end
		if state.time then
			if isTaken(state) then
				state.time = nil
			else
				write(state, now)
			end
		end
	end
end

-- Before the next frame is animated, the joints are still as they were on screen
RunService.PreRender:Connect(function()
	local now = os.clock()
	for _, state in states do
		local dt = now - state.shownAt
		state.shownAt = now
		state.frameTime = dt
		state.isNew = false
		for _, joint in state.joints do
			local shown = joint.motor.Transform
			if dt > 0.001 then
				joint.turnSpeed = toVector(joint.shown.Rotation:Inverse() * shown.Rotation) / dt
				joint.moveSpeed = shown:VectorToObjectSpace(shown.Position - joint.shown.Position) / dt
			end
			joint.shown = shown
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	states[player] = nil
end)

return DashBlend
