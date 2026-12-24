--!strict
-- Shows the dash cooldowns on the combat HUD. Reads attributes of this player:
-- MainDashReadyAt, SideDashReadyAt and their ...Direction (written by DashInput) and EscapeReadyAt (written by the server).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CombatConfig"))
local CombatHud = require(ReplicatedStorage:WaitForChild("Client"):WaitForChild("CombatHud"))

local config = CombatConfig.Dash
local player = Players.LocalPlayer :: Player

local ROTATIONS: { [string]: number } = { Forward = 0, Right = 90, Back = 180, Left = 270 }

local function watch(id: string, duration: number, getArrow: () -> CombatHud.Arrow)
	local attribute = id .. "ReadyAt"
	local function update()
		local readyAt = player:GetAttribute(attribute)
		if type(readyAt) == "number" then
			CombatHud.ShowCooldown(id, getArrow(), readyAt, duration)
		end
	end
	player:GetAttributeChangedSignal(attribute):Connect(update)
	update()
end

local function watchDash(id: string, duration: number)
	watch(id, duration, function()
		return { Rotation = ROTATIONS[player:GetAttribute(id .. "Direction") :: string] or 0 }
	end)
end

watchDash("MainDash", config.MainCooldown)
watchDash("SideDash", config.SideCooldown)
watch("Escape", config.Escape.Cooldown, function()
	return { Rotation = 0, Ground = true }
end)
