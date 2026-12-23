--!strict
-- Raises and lowers a player's block. Clients only send whether the block button is held.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Block = require(ServerScriptService.Combat.Block)

local blockRemote = ReplicatedStorage.Remotes.Block :: RemoteEvent
local isHeld: { [Player]: boolean } = {}

blockRemote.OnServerEvent:Connect(function(player: Player, down: unknown)
	if typeof(down) ~= "boolean" then
		return
	end
	isHeld[player] = down
	local character = player.Character
	if not character then
		return
	end
	if down then
		Block.Hold(character)
	else
		Block.Release(character)
	end
end)

-- The button may still be held from before the respawn
local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(character)
		if not character:IsDescendantOf(workspace) then
			character.AncestryChanged:Wait()
		end
		if isHeld[player] and player.Character == character then
			Block.Hold(character)
		end
	end)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end

Players.PlayerRemoving:Connect(function(player)
	isHeld[player] = nil
end)
