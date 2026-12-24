--!strict
-- Turns run mode on and off for a player. The mode stays on after a respawn, until the player turns it off.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CombatConfig = require(ReplicatedStorage.Shared.CombatConfig)
local MoveSpeed = require(ServerScriptService.Combat.MoveSpeed)

local runRemote = ReplicatedStorage.Remotes.Run :: RemoteEvent

local function apply(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if humanoid then
		MoveSpeed.Set(humanoid, "Run", if player:GetAttribute("RunMode") then CombatConfig.Run.SpeedMultiplier else nil)
	end
end

runRemote.OnServerEvent:Connect(function(player: Player, isOn: unknown)
	if type(isOn) ~= "boolean" then
		return
	end
	player:SetAttribute("RunMode", isOn or nil)
	if player.Character then
		apply(player, player.Character)
	end
end)

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(character)
		apply(player, character)
	end)
	if player.Character then
		apply(player, player.Character)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
