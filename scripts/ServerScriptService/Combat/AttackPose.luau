--!strict
-- Where an attacker really is during a dash. Server only.
-- The server sees a fast dash late, so hitboxes would trail behind the player. While a dash is open, the player's
-- client reports its own position and facing, and the server uses that report if it is close to what it sees itself.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Shared.CombatConfig)

local config = CombatConfig.Dash
local poseRemote = ReplicatedStorage.Remotes.DashPose :: UnreliableRemoteEvent

type Pose = {
	openUntil: number, -- reports are ignored after this
	maxError: number, -- studs a report may differ from what the server sees
	reportedAt: number,
	cframe: CFrame?,
}

local poses: { [Player]: Pose } = {}

local AttackPose = {}

-- Accepts reports from this player for a number of seconds. Called when the server accepts a dash.
-- maxError replaces PoseMaxError, for a dash that goes farther.
function AttackPose.Open(player: Player, seconds: number, maxError: number?)
	poses[player] = {
		openUntil = os.clock() + seconds,
		maxError = maxError or config.PoseMaxError,
		reportedAt = 0,
		cframe = nil,
	}
end

-- Returns the reported position and facing, or nil when there is no fresh, believable report.
-- Use the HumanoidRootPart's own CFrame when it returns nil.
function AttackPose.Get(character: Model): CFrame?
	local player = Players:GetPlayerFromCharacter(character)
	local pose = player and poses[player]
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not pose or not pose.cframe or not root or os.clock() - pose.reportedAt > config.PoseMaxAge then
		return nil
	end
	-- Written with "not" so that NaN is rejected too
	if not ((pose.cframe.Position - root.Position).Magnitude <= pose.maxError) then
		return nil
	end
	return pose.cframe
end

poseRemote.OnServerEvent:Connect(function(player: Player, cframe: unknown)
	local pose = poses[player]
	local now = os.clock()
	if not pose or now > pose.openUntil or typeof(cframe) ~= "CFrame" then
		return
	end
	-- Only the heading is used, so a report cannot tilt the hitbox
	local look = cframe.LookVector * Vector3.new(1, 0, 1)
	if not (look.Magnitude > 0.01) then
		return
	end
	pose.cframe = CFrame.lookAlong(cframe.Position, look)
	pose.reportedAt = now
end)

Players.PlayerRemoving:Connect(function(player)
	poses[player] = nil
end)

return AttackPose
