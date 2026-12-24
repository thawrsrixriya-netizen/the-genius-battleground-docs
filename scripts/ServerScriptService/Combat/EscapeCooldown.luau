--!strict
-- The cooldown of the escape dash, which gets shorter as the player is hit. Server only.
-- Every attack, skills included, must call EscapeCooldown.CountHit for each target it damaged.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CombatConfig = require(ReplicatedStorage.Shared.CombatConfig)

local config = CombatConfig.Dash.Escape

type Cooldown = {
	readyAt: number, -- Workspace:GetServerTimeNow()
	hits: number, -- hits counted since the last escape dash
	reduced: number, -- seconds taken off so far
}

local cooldowns: { [Player]: Cooldown } = {}

local EscapeCooldown = {}

-- Starts the cooldown and returns true, or returns false while it is still running.
function EscapeCooldown.TryStart(player: Player): boolean
	local now = Workspace:GetServerTimeNow()
	local current = cooldowns[player]
	if current and now < current.readyAt then
		return false
	end
	local readyAt = now + config.Cooldown
	cooldowns[player] = { readyAt = readyAt, hits = 0, reduced = 0 }
	player:SetAttribute("EscapeReadyAt", readyAt) -- for a cooldown display
	return true
end

-- Call once for each target that lost health. Ignores dummies, and hits while the escape dash is ready.
function EscapeCooldown.CountHit(target: Model, attacker: Model)
	local player = Players:GetPlayerFromCharacter(if config.CountHits == "Landed" then attacker else target)
	local current = player and cooldowns[player]
	if not player or not current then
		return
	end
	if Workspace:GetServerTimeNow() >= current.readyAt then
		return
	end
	current.hits += 1
	if current.hits % config.HitsPerReduction ~= 0 then
		return
	end
	local reduction = math.min(config.ReductionTime, config.MaxReduction - current.reduced)
	current.reduced += reduction
	current.readyAt -= reduction
	player:SetAttribute("EscapeReadyAt", current.readyAt)
end

Players.PlayerRemoving:Connect(function(player)
	cooldowns[player] = nil
end)

return EscapeCooldown
