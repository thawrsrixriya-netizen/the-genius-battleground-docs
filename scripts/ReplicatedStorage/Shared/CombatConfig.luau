--!strict
-- Shared combat numbers. Health and damage may be decimals (0.25, 0.5, 0.75).

return {
	MaxHealth = 100,

	Dummy = {
		RespawnTime = 3, -- seconds from death to respawn
		ResetDelay = 15, -- seconds without being hit or moved before full heal + return to spawn
	},
}
