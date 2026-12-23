--!strict
-- Shared combat numbers. Health and damage may be decimals (0.25, 0.5, 0.75).

return {
	MaxHealth = 100,

	Dummy = {
		RespawnTime = 3, -- seconds from death to respawn
		ResetDelay = 15, -- seconds without being hit or moved before full heal + return to spawn
	},

	Punch = {
		Damage = { 3, 3, 4, 4 }, -- one entry per punch; the last one knocks back
		Interval = 0.4, -- seconds from one punch to the next
		HitDelay = 0.15, -- seconds from the start of a punch to its hitbox
		HitStun = 0.6, -- seconds the target cannot move, jump or punch after each hit
		FinisherRest = 1.2, -- seconds from the last punch to the first punch of the next chain
		ChainReset = 1.5, -- seconds without punching before the chain starts again at punch 1
		BufferTime = 0.2, -- a press this many seconds too early is kept and used as soon as possible

		HitboxSize = Vector3.new(5, 5, 5), -- studs: width, height, depth
		HitboxDistance = 3.5, -- studs from the attacker's centre to the centre of the hitbox

		KnockbackSpeed = 50, -- studs per second, away from the attacker
		KnockbackLift = 10, -- studs per second, upwards
		KnockbackTime = 0.2, -- seconds the push lasts
	},

	HitboxDebug = {
		Visible = true, -- false hides every red hitbox
		ShowTime = 0.15, -- seconds each red box stays on screen
	},
}
