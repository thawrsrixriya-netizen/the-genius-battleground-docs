--!strict
-- Runs the normal punch chain. Clients only send "I pressed punch", whether they were in the air and whether they hold
-- punch and jump; timing, hits and damage are decided here.
-- The last punch is an uppercut while both are held, otherwise a slam when thrown in the air.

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

local JUMP_RISE = 0.5 -- studs the attacker must rise after the press to count as jumping

type PunchState = {
	step: number, -- last punch thrown, 0 before the first
	startedAt: number, -- when that punch started
	readyAt: number, -- when the next punch may start
	queued: boolean, -- an early press is waiting for readyAt
	pressedInAir: boolean, -- the client says it was in the air when it pressed
	seenInAir: boolean, -- the server saw it in the air too, since the press
	lowestY: number, -- lowest height of the attacker since the press
	holdsBoth: boolean, -- the newest press says punch and jump are both held
}

local states: { [Player]: PunchState } = {}

-- Returns the character's root only while it is alive, not stunned and not using a skill.
local function getActiveRoot(character: Model?): BasePart?
	if not character or not character:IsDescendantOf(workspace) or Stun.IsStunned(character) then
		return nil
	end
	if character:GetAttribute("UsingSkill") then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- The server sees a jump a little later than the press, so this is checked again at every stage of the punch.
local function lookForJump(character: Model?, state: PunchState)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root then
		return
	end
	-- FloorMaterial changes late on the server, so the start of a jump shows in the height first
	local height = root.Position.Y
	state.lowestY = math.min(state.lowestY, height)
	if humanoid.FloorMaterial == Enum.Material.Air or height - state.lowestY > JUMP_RISE then
		state.seenInAir = true
	end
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
	-- A skill that continues a combo sets RestartPunchChain when it hits
	if now - state.startedAt > config.ChainReset or character:GetAttribute("RestartPunchChain") then
		state.step = 0
		character:SetAttribute("RestartPunchChain", nil)
	end
	local step = state.step % lastStep + 1
	state.step = step
	state.startedAt = now
	state.readyAt = now + (if step == lastStep then config.FinisherRest else config.Interval)

	local wantsUppercut = step == lastStep and state.holdsBoth
	local wantsSlam = step == lastStep and state.pressedInAir and not wantsUppercut
	lookForJump(character, state)

	slowAttacker(character, state)
	PunchHit.PlayAnimation(character, step, if wantsUppercut then "Uppercut" elseif wantsSlam then "Slam" else nil)
	character:SetAttribute("Punching", true) -- a block pressed now goes up after the hit check
	task.wait(if wantsUppercut then config.Uppercut.HitDelay else config.HitDelay)

	-- Being hit or dying during the wind-up cancels the punch
	local root = getActiveRoot(character)
	if not root then
		character:SetAttribute("Punching", nil)
		return
	end

	lookForJump(character, state)
	local finisher: PunchHit.Finisher? = nil
	local drop, size = 0, config.HitboxSize
	if wantsUppercut then
		finisher = "Uppercut"
		drop, size = config.Uppercut.HitboxDrop, config.Uppercut.HitboxSize
	elseif wantsSlam and state.seenInAir then
		finisher = "Slam"
		drop, size = config.Slam.HitboxDrop, config.Slam.HitboxSize
	end
	local includeDown = finisher == "Slam" and config.Slam.HitsDown
	local offset = CFrame.new(0, -drop, -config.HitboxDistance)
	local origin = root.CFrame
	local targets: { Model }
	if AttackPose.Get(character) then
		-- During or just after a dash the box follows the attacker for a moment instead of checking once
		local endsAt = os.clock() + CombatConfig.Dash.PunchActiveTime
		local followed, movedTo = Hitbox.Follow(character, offset, size, endsAt, getActiveRoot, nil, includeDown)
		targets = followed
		origin = movedTo or origin
	else
		targets = Hitbox.GetTargets(character, origin * offset, size, false, includeDown)
	end

	PunchHit.Apply(character, targets, origin, step, finisher)
	character:SetAttribute("Punching", nil)
end

-- The forward dash is a punch itself, so the normal chain waits for it to end.
local function isLunging(player: Player): boolean
	local character = player.Character
	return character ~= nil and character:GetAttribute("Dashing") == "Forward"
end

punchRemote.OnServerEvent:Connect(function(player: Player, inAir: unknown, holdsBoth: unknown)
	local state = states[player]
	if not state then
		state = {
			step = 0,
			startedAt = 0,
			readyAt = 0,
			queued = false,
			pressedInAir = false,
			seenInAir = false,
			lowestY = math.huge,
			holdsBoth = false,
		}
		states[player] = state
	end
	if state.queued then
		-- Pressed again after jumping: the waiting punch counts as pressed in the air
		state.pressedInAir = state.pressedInAir or inAir == true
		state.holdsBoth = holdsBoth == true
		return
	end

	-- A skill that continues a combo also ends the rest after the last punch
	if player.Character and player.Character:GetAttribute("RestartPunchChain") then
		state.readyAt = 0
	end
	local early = state.readyAt - os.clock()
	if early > config.BufferTime then
		return
	end
	state.pressedInAir = inAir == true
	state.holdsBoth = holdsBoth == true
	state.seenInAir = false
	state.lowestY = math.huge
	lookForJump(player.Character, state)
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
