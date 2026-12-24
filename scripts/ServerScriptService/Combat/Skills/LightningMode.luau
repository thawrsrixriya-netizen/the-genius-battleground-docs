--!strict
-- Tesla, slot R. After standing still for a moment the user is in lightning mode: stronger side and back dashes, one stronger
-- skill, a wider block, stronger punches and one automatic dodge. Started by SkillServer. Server only.
-- The combat scripts ask this module what the mode changes; every function also works for characters without the mode.
-- Numbers are in CombatConfig.Skills.LightningMode.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CombatConfig = require(ReplicatedStorage.Shared.CombatConfig)
local CombatAnimation = require(ServerScriptService.Combat.CombatAnimation)
local SkillCast = require(ServerScriptService.Combat.SkillCast)
local Stun = require(ServerScriptService.Combat.Stun)

local config = CombatConfig.Skills.LightningMode
local animations = ReplicatedStorage.Animations.Skills.LightningMode

type ModeState = {
	dashesLeft: number,
	nextDashAt: number, -- os.clock() time the next lightning dash may start
	punchesLeft: number,
	died: RBXScriptConnection,
	onEnded: () -> (),
}

local states: { [Model]: ModeState } = {}

local LightningMode = {}

-- SkillServer: the cooldown does not start at the press, but when Run calls context.StartCooldown
LightningMode.StartsOwnCooldown = true

function LightningMode.IsActive(character: Model): boolean
	return states[character] ~= nil
end

function LightningMode.End(character: Model)
	local state = states[character]
	if not state then
		return
	end
	states[character] = nil
	state.died:Disconnect()
	character:SetAttribute("Mode", nil)
	character:SetAttribute("ModeDashesLeft", nil)
	state.onEnded()
end

-- Puts the character in the mode at once. onEnded runs once, however the mode ends.
function LightningMode.Start(character: Model, onEnded: () -> ())
	LightningMode.End(character)
	local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
	local state: ModeState = {
		dashesLeft = config.DashCount,
		nextDashAt = 0,
		punchesLeft = config.PunchCount,
		died = humanoid.Died:Once(function()
			LightningMode.End(character)
		end),
		onEnded = onEnded,
	}
	states[character] = state
	character:SetAttribute("Mode", "Lightning")
	character:SetAttribute("ModeDashesLeft", state.dashesLeft)
	task.delay(config.Duration, function()
		if states[character] == state then
			LightningMode.End(character)
		end
	end)
end

-- Uses one lightning dash. Returns false when there is none, or too soon after the last one. The last one ends the mode.
function LightningMode.TakeDash(character: Model): boolean
	local state = states[character]
	local now = os.clock()
	-- The grace covers uneven network delay, because the client counts the interval too
	if not state or state.nextDashAt - now > CombatConfig.Dash.CooldownGrace then
		return false
	end
	state.nextDashAt = math.max(now, state.nextDashAt) + config.DashInterval
	state.dashesLeft -= 1
	character:SetAttribute("ModeDashesLeft", state.dashesLeft)
	if state.dashesLeft <= 0 then
		LightningMode.End(character)
	end
	return true
end

-- What the damage of a punch or a forward dash is multiplied by right now.
function LightningMode.GetPunchMultiplier(attacker: Model): number
	return if states[attacker] then config.PunchDamageMultiplier else 1
end

-- Call once for each punch or forward dash that dealt damage, however many targets it hit. The last one ends the mode.
function LightningMode.CountPunch(attacker: Model)
	local state = states[attacker]
	if not state then
		return
	end
	state.punchesLeft -= 1
	if state.punchesLeft <= 0 then
		LightningMode.End(attacker)
	end
end

-- Call when a skill starts. Returns what its damage is multiplied by, and ends the mode.
function LightningMode.TakeSkillMultiplier(character: Model): number
	if not states[character] then
		return 1
	end
	LightningMode.End(character)
	return config.SkillDamageMultiplier
end

-- What the protected angle of a block is multiplied by right now.
function LightningMode.GetBlockAngleMultiplier(character: Model): number
	return if states[character] then config.BlockAngleMultiplier else 1
end

-- Call for each target of a punch or forward dash that was not blocked, before damage. Returns true when the target dodges:
-- then it takes no damage, stun or knockback. This stuns the attacker and ends the mode.
function LightningMode.TryDodge(target: Model, attacker: Model): boolean
	-- A ForceField (spawn protection) already stops the hit, so the dodge is not wasted on it
	if not states[target] or target:FindFirstChildOfClass("ForceField") then
		return false
	end
	LightningMode.End(target)
	Stun.Apply(attacker, config.DodgeStun)
	return true
end

function LightningMode.Run(character: Model, defer: SkillCast.Defer, context: any)
	SkillCast.Freeze(character, defer)
	local track = CombatAnimation.Play(character, animations.Activate, false)
	if not SkillCast.WindUp(character, config.WindUp) then
		if track then
			track:Stop()
		end
		context.StartCooldown()
		return
	end
	context.SetActiveFor(config.Duration)
	LightningMode.Start(character, function()
		context.SetActiveFor(nil)
		context.StartCooldown()
	end)
end

return LightningMode
