--!strict
-- Decides whether a dash is allowed and runs the punch of the forward dash.
-- The player's own client moves the character (see ReplicatedStorage.Client.DashInput); it only sends a direction.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CombatConfig = require(ReplicatedStorage.Shared.CombatConfig)
local AttackPose = require(ServerScriptService.Combat.AttackPose)
local HealthService = require(ServerScriptService.Combat.HealthService)
local Hitbox = require(ServerScriptService.Combat.Hitbox)
local Ragdoll = require(ServerScriptService.Combat.Ragdoll)
local Stun = require(ServerScriptService.Combat.Stun)

local config = CombatConfig.Dash
local dashRemote = ReplicatedStorage.Remotes.Dash :: RemoteEvent

type DashState = {
	mainReadyAt: number, -- when forward and back are ready again (they share one cooldown)
	sideReadyAt: number, -- when left and right are ready again
	dashId: number, -- counts dashes, so an old dash never ends a newer one
}

local states: { [Player]: DashState } = {}

-- Returns the character's root only while it can act: alive, not stunned and not knocked down.
local function getActiveRoot(character: Model): BasePart?
	if not character:IsDescendantOf(workspace) or Stun.IsStunned(character) or Ragdoll.IsDown(character) then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function hit(target: Model)
	local dealt = HealthService.ApplyDamage(target, config.ForwardDamage)
	if dealt > 0 and not Ragdoll.IsGettingUp(target) then
		Stun.Apply(target, config.ForwardHitStun)
	end
end

-- Keeps checking the box in front of the attacker until it touches someone or the dash is over.
-- An attacker who touched nobody is stunned, so the opponent can punish the miss.
local function runForwardPunch(character: Model, state: DashState, dashId: number, startedAt: number)
	task.wait(config.ForwardHitDelay)

	local offset = CFrame.new(0, 0, -config.HitboxDistance)
	local endsAt = startedAt + config.Forward.Duration + config.ForwardHitGrace
	-- Being hit, dying or a newer dash cancels the punch
	local targets = Hitbox.Follow(character, offset, config.HitboxSize, endsAt, function(attacker: Model): BasePart?
		return if state.dashId == dashId then getActiveRoot(attacker) else nil
	end)
	for _, target in targets do
		hit(target)
	end
	-- An attacker who was hit or killed during the dash did not miss: the dash was interrupted
	if #targets == 0 and getActiveRoot(character) then
		Stun.Apply(character, config.ForwardMissStun)
	end
end

dashRemote.OnServerEvent:Connect(function(player: Player, direction: unknown)
	if direction ~= "Forward" and direction ~= "Back" and direction ~= "Left" and direction ~= "Right" then
		return
	end
	local character = player.Character
	if not character or not getActiveRoot(character) then
		return
	end
	-- A forward dash must end first, so another dash cannot be used to skip the stun of a miss
	if character:GetAttribute("Dashing") == "Forward" then
		return
	end

	local state = states[player]
	if not state then
		state = { mainReadyAt = 0, sideReadyAt = 0, dashId = 0 }
		states[player] = state
	end

	-- The grace covers uneven network delay, because the client counts its own cooldown
	local now = os.clock()
	local isSide = direction == "Left" or direction == "Right"
	local readyAt = if isSide then state.sideReadyAt else state.mainReadyAt
	if readyAt - now > config.CooldownGrace then
		return
	end
	-- Counted from readyAt when early, so the grace cannot add up over many dashes
	local startedAt = math.max(now, readyAt)
	if isSide then
		state.sideReadyAt = startedAt + config.SideCooldown
	else
		state.mainReadyAt = startedAt + config.MainCooldown
	end

	state.dashId += 1
	local dashId = state.dashId
	character:SetAttribute("Dashing", direction)
	AttackPose.Open(player, (config :: any)[direction].Duration + config.PoseTail + config.CooldownGrace)
	if direction == "Forward" then
		runForwardPunch(character, state, dashId, now)
	else
		task.wait((config :: any)[direction].Duration)
	end
	if state.dashId == dashId then
		character:SetAttribute("Dashing", nil)
	end
end)

Players.PlayerRemoving:Connect(function(player)
	states[player] = nil
end)
