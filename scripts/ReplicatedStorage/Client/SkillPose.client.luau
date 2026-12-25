--!strict
-- Placeholder poses for skills whose animations do not exist yet. Looks only, on every client.
-- The server sets the character attribute SkillPose to the name of a pose below, and clears it when the skill ends.
-- It does not set it for an animation that has an id, so a real animation replaces its pose without a code change.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CombatConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CombatConfig"))

local config = CombatConfig.Skills.VoltCounter

local DRAW_TIME = 0.22 -- seconds until the fist is drawn back. It then creeps back a little more
local SWING_TIME = 0.07 -- seconds of the swing, at the end of the wind-up, so the fist lands with the explosion
local RETURN_TIME = 0.1 -- seconds back to normal, at the end of the punch

type Pose = { [string]: CFrame } -- joint name to a rotation, in the space of the part the joint hangs on

-- Degrees. pitch lifts a limb forward, yaw turns to the left, roll tips to the left
local function turn(yaw: number, pitch: number, roll: number?): CFrame
	return CFrame.fromOrientation(math.rad(pitch), math.rad(yaw), math.rad(roll or 0))
end

local REST: Pose = {
	["RootJoint"] = CFrame.identity,
	["Neck"] = CFrame.identity,
	["Right Shoulder"] = CFrame.identity,
	["Left Shoulder"] = CFrame.identity,
	["Right Hip"] = CFrame.identity,
	["Left Hip"] = CFrame.identity,
}
-- Turned sideways, right fist far back, left hand towards the target
local DRAWN: Pose = {
	["RootJoint"] = turn(-55, 0),
	["Neck"] = turn(50, 0),
	["Right Shoulder"] = turn(35, -85),
	["Left Shoulder"] = turn(50, 85),
	["Right Hip"] = turn(20, -22),
	["Left Hip"] = turn(45, 25),
}
local DRAWN_FURTHER: Pose = {
	["RootJoint"] = turn(-68, 0),
	["Neck"] = turn(62, 0),
	["Right Shoulder"] = turn(35, -100),
	["Left Shoulder"] = turn(62, 80),
	["Right Hip"] = turn(20, -26),
	["Left Hip"] = turn(55, 28),
}
local PUNCHED: Pose = {
	["RootJoint"] = turn(50, 0),
	["Neck"] = turn(-45, 0),
	["Right Shoulder"] = turn(-50, 92),
	["Left Shoulder"] = turn(0, -45),
	["Right Hip"] = turn(-45, 28),
	["Left Hip"] = turn(-20, -28),
}

local function mix(from: Pose, to: Pose, alpha: number): Pose
	local pose: Pose = {}
	for name, rotation in from do
		pose[name] = rotation:Lerp(to[name], math.clamp(alpha, 0, 1))
	end
	return pose
end

-- Each returns the pose at a time in seconds since the attribute was set
local poses: { [string]: (number) -> Pose } = {
	VoltCounterWindUp = function(t: number): Pose
		local swingAt = config.PunchWindUp - SWING_TIME
		if t < DRAW_TIME then
			return mix(REST, DRAWN, 1 - (1 - t / DRAW_TIME) ^ 3)
		elseif t < swingAt then
			return mix(DRAWN, DRAWN_FURTHER, (t - DRAW_TIME) / math.max(swingAt - DRAW_TIME, 0.01))
		end
		return mix(DRAWN_FURTHER, PUNCHED, ((t - swingAt) / SWING_TIME) ^ 2)
	end,
	VoltCounterExplode = function(t: number): Pose
		return mix(PUNCHED, REST, (t - (config.PunchHoldTime - RETURN_TIME)) / RETURN_TIME)
	end,
}

type Joint = {
	motor: Motor6D,
	base: CFrame, -- Transform without the pose
	written: CFrame, -- Transform with it
}
type Posing = {
	name: string,
	startedAt: number,
	joints: { Joint }, -- changed in this frame
}

local posing: { [Model]: Posing } = {}

local function restore(entry: Posing)
	for _, joint in entry.joints do
		-- Otherwise something else has written it since
		if joint.motor.Transform:FuzzyEq(joint.written, 0.0001) then
			joint.motor.Transform = joint.base
		end
	end
	table.clear(entry.joints)
end

local function apply(character: Model, entry: Posing, pose: Pose)
	for name, rotation in pose do
		local parent = character:FindFirstChild(if name == "RootJoint" then "HumanoidRootPart" else "Torso")
		local motor = parent and parent:FindFirstChild(name)
		if motor and motor:IsA("Motor6D") then
			local axes = motor.C0.Rotation
			local written = axes:Inverse() * rotation * axes
			table.insert(entry.joints, { motor = motor, base = motor.Transform, written = written })
			motor.Transform = written
		end
	end
end

-- Every pose is taken off again before the next frame is animated, so nothing can stay behind, however the skill ends.
RunService.PreAnimation:Connect(function()
	for _, entry in posing do
		restore(entry)
	end
end)

RunService.PreSimulation:Connect(function()
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if not character then
			continue
		end
		local name = character:GetAttribute("SkillPose") :: string?
		local getPose = name and poses[name]
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not name or not getPose or not humanoid or humanoid.Health <= 0 then
			posing[character] = nil
			continue
		end
		local entry = posing[character]
		if not entry or entry.name ~= name then
			entry = { name = name, startedAt = now, joints = {} }
			posing[character] = entry
		end
		apply(character, entry, getPose(now - entry.startedAt))
	end
	for character in posing do
		if not character.Parent then
			posing[character] = nil
		end
	end
end)
