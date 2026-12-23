--!strict
-- Spawns every player as R6 and respawns them after death.
-- Players.CharacterAutoLoads is off, because automatic spawns would use the experience's avatar type instead.

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local Ragdoll = require(ServerScriptService.Combat.Ragdoll)

local RETRY_DELAY = 2 -- seconds before trying again when a character fails to load
local AVATAR_RULES = {
	AvatarRules = {
		AvatarBodyRules = {
			AvatarType = Enum.GameAvatarType.R6,
		},
	},
}

local function spawnCharacter(player: Player)
	while player.Parent == Players do
		local ok, err = pcall(function()
			player:LoadCharacterWithAvatarRulesAsync(AVATAR_RULES)
		end)
		if ok then
			return
		end
		warn("[PlayerSpawner] Character failed to load, retrying: " .. tostring(err))
		task.wait(RETRY_DELAY)
	end
end

local function onCharacterAdded(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.Died:Once(function()
		Ragdoll.Apply(character)
		task.wait(Players.RespawnTime)
		-- Skip if something else already gave the player a new character
		if player.Character == character then
			spawnCharacter(player)
		end
	end)
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	spawnCharacter(player)
end

Players.CharacterAutoLoads = false
Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
