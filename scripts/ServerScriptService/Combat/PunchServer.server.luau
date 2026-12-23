--!strict
-- Runs the normal punch chain. Clients only send "I pressed punch"; timing, hits and damage are decided here.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CombatConfig = require(ReplicatedStorage.Shared.CombatConfig)
local AttackPose = require(ServerScriptService.Combat.AttackPose)
local Block = require(ServerScriptService.Combat.Block)
local Hitbox = require(ServerScriptService.Combat.Hitbox)
local MoveSpeed = require(ServerScriptService.Combat.MoveSpeed)
local PunchHit = require(ServerScriptService.Combat.PunchHit)
local Stun = require(ServerScriptService.Combat.Stun)

local config = CombatConfig.Punch
local lastStep = #config.Damage
local punchRemote = ReplicatedStorage.Remotes.Punch :: RemoteEvent

type PunchState = {
	step: number, -- last punch thrown, 0 before the first
	startedAt: number, -- when that punch started
	readyAt: number, -- when the next punch may start
	queued: boolean, -- an early press is waiting for readyAt
}

local states: { [Player]: PunchState } = {}

-- Returns the character's root only while it is alive and not stunned.
local function getActiveRoot(character: Model?): BasePart?
	if not character or not character:IsDescendantOf(workspace) or Stun.IsStunned(character) then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Every punch restarts the slow, so it lasts through the whole chain.
local function slowAttacker(character: Model, state: PunchState)
	local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
	local startedAt = state.startedAt
	MoveSpeed.Set(humanoid, "Punch", config.WalkSpeedMultiplier)
	task.delay(config.SlowTime, function()
		if state.startedAt == startedAt then
			MoveSpeed.Set(humanoid, "Punch", nil)
		end
	end)
end

local function punch(player: Player, state: PunchState)
	local character = player.Character
	if not character or not getActiveRoot(character) or Block.IsBlocking(character) then
		return
	end

	local now = os.clock()
	if now - state.startedAt > config.ChainReset then
		state.step = 0
	end
	local step = state.step % lastStep + 1
	state.step = step
	state.startedAt = now
	state.readyAt = now + (if step == lastStep then config.FinisherRest else config.Interval)

	slowAttacker(character, state)
	PunchHit.PlayAnimation(character, step)
	character:SetAttribute("Punching", true) -- a block pressed now goes up after the hit check
	task.wait(config.HitDelay)

	-- Being hit or dying during the wind-up cancels the punch
	local root = getActiveRoot(character)
	if not root then
		character:SetAttribute("Punching", nil)
		return
	end

	local offset = CFrame.new(0, 0, -config.HitboxDistance)
	local origin = root.CFrame
	local targets: { Model }
	if AttackPose.Get(character) then
		-- During or just after a dash the box follows the attacker for a moment instead of checking once
		local endsAt = os.clock() + CombatConfig.Dash.PunchActiveTime
		local followed, movedTo = Hitbox.Follow(character, offset, config.HitboxSize, endsAt, getActiveRoot)
		targets = followed
		origin = movedTo or origin
	else
		targets = Hitbox.GetTargets(character, origin * offset, config.HitboxSize)
	end

	PunchHit.Apply(character, targets, origin, step)
	character:SetAttribute("Punching", nil)
end

-- The forward dash is a punch itself, so the normal chain waits for it to end.
local function isLunging(player: Player): boolean
	local character = player.Character
	return character ~= nil and character:GetAttribute("Dashing") == "Forward"
end

punchRemote.OnServerEvent:Connect(function(player: Player)
	local state = states[player]
	if not state then
		state = { step = 0, startedAt = 0, readyAt = 0, queued = false }
		states[player] = state
	end
	if state.queued then
		return
	end

	local early = state.readyAt - os.clock()
	if early > config.BufferTime then
		return
	end
	if early > 0 or isLunging(player) then
		state.queued = true
		if early > 0 then
			task.wait(early)
		end
		while isLunging(player) do
			task.wait()
		end
		state.queued = false
	end
	punch(player, state)
end)

Players.PlayerRemoving:Connect(function(player)
	states[player] = nil
end)
