--!strict
-- Shared combat numbers. Health and damage may be decimals (0.25, 0.5, 0.75).

return {
	MaxHealth = 100,

	Dummy = {
		RespawnTime = 3, -- seconds from death to respawn
		ResetDelay = 15, -- seconds without being hit or moved before full heal + return to spawn
		CounterDelay = 0.2, -- seconds from being attacked until the counter dummy starts its punch
		AttackRange = 7, -- studs from the attack dummy within which it punches a player
		AttackInterval = 1.5, -- seconds from one of its punches to the next, always the same so that it is easy to time
		AttackWarning = 0.6, -- seconds its name is red before the punch hits
	},

	Punch = {
		Counterable = true, -- a counter skill stops every punch, slam and uppercut included
		Damage = { 3, 3, 4, 4 }, -- one entry per punch; the last one knocks back
		Interval = 0.4, -- seconds from one punch to the next
		HitDelay = 0.15, -- seconds from the start of a punch to its hitbox
		HitStun = 0.6, -- seconds the target cannot move, jump or punch after each hit
		FinisherRest = 1.5, -- seconds from the last punch (also a slam or uppercut) to the first punch of the next chain
		ChainReset = 1.5, -- seconds without punching before the chain starts again at punch 1
		BufferTime = 0.2, -- a press this many seconds too early is kept and used as soon as possible
		HoldRepeat = 0.1, -- seconds between the presses sent while the button is held, like clicking fast

		WalkSpeedMultiplier = 0.5, -- the attacker's walk speed while punching (0.5 = 50%)
		SlowTime = 0.5, -- seconds the attacker stays slowed after the start of each punch

		HitboxSize = Vector3.new(5, 5, 5), -- studs: width, height, depth
		HitboxDistance = 3.5, -- studs from the attacker's centre to the centre of the hitbox

		KnockbackSpeed = 25, -- studs per second, away from the attacker
		KnockbackLift = 10, -- studs per second, upwards
		KnockbackTime = 0.2, -- seconds the push lasts
		KnockbackSpin = 2.5, -- radians per second, tips the target over during the push
		KnockdownTime = 1.5, -- seconds the target lies limp before getting up; it cannot be hit
		GetUpTime = 0.5, -- seconds after that in which hits deal damage but do not stun or knock back

		-- The last punch thrown in the air: slams the target down on the spot instead of launching it
		Slam = {
			Damage = 4, -- replaces the last entry of Damage
			KnockdownTime = 2, -- seconds from the hit until the target gets up; only another slam or a skill can hit it meanwhile
			IgnoresBlock = true, -- true: a block does not stop the slam
			HitsDown = true, -- true: full effect on targets that are lying or getting up. false: like any other punch
			HitboxSize = Vector3.new(5, 12, 5), -- studs: width, height, depth. Tall, to reach the ground from the top of a jump
			HitboxDrop = 3.5, -- studs the centre of the box is below the attacker's centre
			DownSpeed = 30, -- studs per second, downwards
			PushSpeed = 5, -- studs per second, away from the attacker
			PushTime = 0.15, -- seconds the push lasts
			Spin = 10, -- radians per second, lays the target flat during the push
		},

		-- The last punch while punch and jump are both held: throws the target straight up. Wins over the slam
		Uppercut = {
			HitDelay = 0.35, -- replaces Punch.HitDelay: longer, so that the turn of the attacker can be seen
			HoldTime = 0.25, -- seconds the punch button must be held to count as holding, so a click in the air stays a slam
			Damage = 4, -- replaces the last entry of Damage
			KnockdownTime = 2.2, -- seconds from the hit, flight included, until the target gets up; it cannot be hit
			IgnoresBlock = false, -- true: a block does not stop the uppercut
			HitboxSize = Vector3.new(5, 12, 5), -- studs: width, height, depth. Tall, because the attacker may still be in the air
			HitboxDrop = 3.5, -- studs the centre of the box is below the attacker's centre
			UpSpeed = 45, -- studs per second, upwards
			PushSpeed = 4, -- studs per second, away from the attacker
			PushTime = 0.15, -- seconds the push lasts
			Spin = 2.5, -- radians per second, tips the target over during the push
		},
	},

	Dash = {
		-- Distance: studs. Duration: seconds. TurnRate: degrees per second the camera can bend the path.
		Forward = { Distance = 35, Duration = 0.40, TurnRate = 1080 },
		Back = { Distance = 25, Duration = 0.4, TurnRate = 1080 },
		Left = { Distance = 18, Duration = 0.3, TurnRate = 720 },
		Right = { Distance = 18, Duration = 0.3, TurnRate = 720 },

		-- The forward dash is slower over its last studs. Duration above already includes this
		SlowDistance = 14, -- studs before the end at which it starts to slow down
		EndSpeed = 0.5, -- speed at the very end, as a share of the full speed

		MainCooldown = 5, -- seconds, shared by forward and back, from the start of the dash
		SideCooldown = 2, -- seconds, shared by left and right, from the start of the dash
		CooldownGrace = 0.15, -- seconds the server accepts a dash early, for uneven network delay

		PunchActiveTime = 0.2, -- seconds a normal punch keeps hitting when thrown during or just after a dash
		PoseTail = 0.3, -- seconds after a dash in which the client still reports its position
		PoseMaxAge = 0.15, -- seconds before a report is too old to use
		PoseMaxError = 20, -- studs a report may differ from what the server sees

		-- The forward dash locks on to a target whose body is in the way: it brakes, turns to face it and punches
		CatchDistance = 12, -- studs ahead at which braking starts
		CatchSide = 1.5, -- studs to the side of the path; a target farther out is not in the way and is passed
		StopDistance = 3, -- studs from the target's centre at which the attacker stops
		FaceHoldTime = 0.1, -- seconds the attacker keeps facing the target after stopping

		-- A target this close at the start is never locked on to. If its body blocks the way and the punch hits, it is launched
		CloseDistance = 12, -- studs between the two centres when the dash starts
		LaunchDelay = 0.24, -- seconds from the start of the dash to the punch that launches

		ForwardCounterable = true, -- a counter skill stops the punch of the forward dash
		ForwardDamage = 3, -- the punch at the end of the forward dash
		ForwardHitDelay = 0.18, -- seconds from the start of the dash before it can hit
		ForwardHitStun = 0.6, -- seconds the target is stunned
		ForwardMissStun = 0.5, -- seconds the attacker is stunned when the forward dash hits nobody
		ForwardHitGrace = 0.1, -- seconds the server keeps checking after Duration, for network delay
		-- Narrower than a punch, so a forward dash can pass beside a target and turn in from behind
		HitboxSize = Vector3.new(2, 5, 4), -- studs: width, height, depth
		HitboxDistance = 2, -- studs from the attacker's centre to the centre of the hitbox

		-- A dash pressed while lying knocked down: gets up at once and dashes away, without a punch. Has its own cooldown
		Escape = {
			Cooldown = 30, -- seconds, from the start of the escape dash
			CountHits = "Received", -- "Received": hits this player takes shorten the cooldown. "Landed": hits this player deals
			HitsPerReduction = 5, -- hits needed each time the running cooldown gets shorter
			ReductionTime = 1, -- seconds taken off each time
			MaxReduction = 10, -- seconds that can be taken off one cooldown in total
		},
	},

	Skills = {
		BufferTime = 0.3, -- a skill pressed this many seconds before a punch or dash is over still comes out

		-- Counterable, in each skill that attacks: true when a counter skill (VoltCounter) stops it. Leave it out or set it to
		-- false for ultimates and for long-range skills (projectiles)

		-- Tesla, slot 1: pulls everyone in a square ahead, shocks the nearest and throws everyone behind the user
		ShockGrab = {
			Counterable = true,
			Cooldown = 15, -- seconds, from the press, also when it hits nobody or is interrupted
			WindUp = 0.3, -- seconds the area is shown before the pull. Being hit during it cancels the skill

			-- The area is a square standing on one corner; that corner is the user
			AreaSide = 21, -- studs, each side. The far corner is AreaSide * 1.41 = 30 studs ahead
			AreaHeight = 8, -- studs, half above and half below the user's centre

			-- The nearest target that does not block is held
			PullTime = 0.3, -- seconds until it is in front of the user
			HoldDistance = 3, -- studs between the two centres while held
			HoldTime = 2, -- seconds it is held and shocked, after PullTime
			ShockDamage = 6, -- in total over HoldTime
			ShockTicks = 8, -- how many hits ShockDamage is split into
			ThrowDamage = 4,
			ThrowKnockdownTime = 2, -- seconds from the throw until it gets up, flight included
			ThrowSpeed = 35, -- studs per second, backwards
			ThrowLift = 22, -- studs per second, upwards
			ThrowTime = 0.25, -- seconds the push lasts

			-- Everyone else in the area
			OthersDamage = 5,
			OthersKnockdownTime = 1.3, -- seconds from the pull until they get up, flight included
			OthersFlyTime = 0.3, -- seconds they need to arrive behind the user
			OthersDistance = 10, -- studs behind the user
			OthersSpread = 0.5, -- share of their sideways distance to the user that they keep (0 = all in one line)
			OthersLift = 6, -- studs per second, upwards
			OthersEndSpeed = 12, -- studs per second backwards when they are let go

			ThrowSpin = 4, -- radians per second, tips a thrown target over
			BlockedStun = 0.5, -- seconds the user is stunned when it was blocked and nobody is held
		},

		-- Tesla, slot 2: dashes through the first enemy ahead and ends up behind it, facing it
		VoltRush = {
			Counterable = true,
			Cooldown = 12, -- seconds, from the press, also when it hits nobody or is interrupted
			WindUp = 0.3, -- seconds the path is shown before the dash. Being hit during it cancels the skill
			Distance = 25, -- studs; also how far away a target can be
			Speed = 120, -- studs per second

			Damage = 6,
			HitStun = 1, -- seconds the target is stunned, from the moment the dash reaches it. No knockdown
			BehindDistance = 3, -- studs behind the target's centre where the user stops
			FrontDistance = 3, -- studs in front of it, after a block or when a wall leaves no room behind it
			BlockedStun = 0.5, -- seconds the user is stunned when it was blocked

			HitboxWidth = 4, -- studs
			HitboxUp = 14, -- studs above the user's centre, to reach someone thrown up by an uppercut
			HitboxDown = 10, -- studs below it, to reach the ground from the top of a jump
			AirHeight = 5, -- studs from the ground to the centre of an uppercut victim above which it can still be hit
			HitboxReach = 4, -- studs ahead of the user's centre
		},

		-- Tesla, slot 3: pulls everyone in a square ahead to one place, shocks them in the air and flings them apart
		StormField = {
			Counterable = true,
			Cooldown = 20, -- seconds, from the press, also when it hits nobody or is interrupted
			WindUp = 0.4, -- seconds the area is shown before the pull. Being hit during it cancels the skill

			-- A square standing on one corner, like ShockGrab
			AreaSide = 26, -- studs, each side. The far corner is AreaSide * 1.41 = 37 studs ahead
			AreaHeight = 8, -- studs, half above and half below the user's centre

			PullTime = 0.3, -- seconds until the targets float in place. The user can move again after it
			PullDistance = 10, -- studs ahead of the user where they float. It stays there when the user walks away
			FloatHeight = 4, -- studs above standing. Low enough that a punch from the ground touches the body
			ShockTime = 2.5, -- seconds of shocking, after PullTime
			Damage = 12, -- in total over ShockTime
			ShockTicks = 10, -- how many hits Damage is split into
			LateRadius = 8, -- studs around that place in which anyone who comes near later is pulled in too

			FlingAngle = 120, -- degrees of the fan, away from the user, that the targets are spread over
			FlingSpeed = 38, -- studs per second, outwards. They come down about 25 studs away and slide a little
			FlingLift = 5, -- studs per second, upwards
			FlingTime = 0.25, -- seconds the push lasts
			FlingSpin = 4, -- radians per second, tips them over
			KnockdownTime = 1.5, -- seconds from the fling until they get up, flight included

			BlockedStun = 0.5, -- seconds the user is stunned when it was blocked and nobody is caught
		},

		-- Tesla, slot 4: a stance. Whoever hits the user in it is held, dashed through again and again, and blown away
		VoltCounter = {
			Counterable = false, -- otherwise two of them could answer each other without end
			Cooldown = 25, -- seconds, from the press, also when nobody hits the user
			StanceTime = 1, -- seconds the stance lasts, from the press
			MissStun = 0.5, -- seconds the user is stunned when nobody hit them

			DashCount = 8,
			DashTime = 1.2, -- seconds for all dashes together
			DashDamage = 1.25, -- each dash, to the attacker who was countered
			DashRadius = 8, -- studs from the attacker at which each dash ends, less at a wall
			DashWidth = 4, -- studs around the path in which others are hit

			-- The user reappears, draws back a fist and punches. The explosion comes with the punch
			PunchWindUp = 0.5, -- seconds from the last dash to the punch
			PunchHoldTime = 0.25, -- seconds after the punch until the user may act again
			PunchDistance = 3, -- studs from the attacker at which the user stands, less at a wall

			ExplosionDamage = 5, -- to the attacker who was countered
			ExplosionRadius = 12, -- studs around them
			OthersDamageMultiplier = 0.5, -- damage of the dashes and the explosion to everyone else
			KnockdownTime = 2, -- seconds from the explosion until they get up, flight included
			-- They come to rest about 45 studs away on open ground, out of reach of the other skills, so that a combo cannot simply go on
			KnockbackSpeed = 75, -- studs per second, outwards. Half of it is left when the push ends
			KnockbackLift = 22, -- studs per second, upwards
			KnockbackTime = 0.3, -- seconds the push lasts
			KnockbackSpin = 4, -- radians per second, tips them over

			ShowAura = true, -- false hides the see-through ball around a user in the stance
		},

		-- Tesla, slot R: a mode that makes the user stronger for a while
		LightningMode = {
			Cooldown = 25, -- seconds, from the end of the mode, or from the hit that cancels the wind-up
			WindUp = 1.6, -- seconds the user stands still before the mode is on. Being hit during it cancels the mode. ModePose follows it
			Duration = 20, -- seconds, after WindUp

			-- Side and back dashes: invisible, cannot be hit and without the normal dash cooldown. The last one ends the mode
			DashCount = 3,
			DashInterval = 0.4, -- seconds from the start of one to the start of the next
			DashDistanceMultiplier = 1.5, -- of Dash.Back, Dash.Left and Dash.Right
			DashSpeedMultiplier = 1.5,

			-- The forward dash: visible to hits, with its normal cooldown and distance. Everything in it happens this much sooner,
			-- also the earliest hit (Dash.ForwardHitDelay and Dash.LaunchDelay)
			ForwardDashSpeedMultiplier = 1.5,

			PunchDamageMultiplier = 1.3, -- normal punches, slam, uppercut and the forward dash
			PunchCount = 8, -- punches that hit someone; the last one ends the mode
			SkillDamageMultiplier = 1.5, -- the first skill used; it ends the mode, also when it misses
			BlockAngleMultiplier = 1.3, -- of Block.FrontAngle
			DodgeStun = 0.5, -- seconds the attacker is stunned when the automatic dodge is used, which ends the mode
		},
	},

	Block = {
		FrontAngle = 180, -- degrees in front of the blocker that are protected (180 = the whole front half)
		WalkSpeedMultiplier = 0.5, -- the blocker's walk speed (0.5 = 50%)
		PunchStun = 0.5, -- seconds an attacker is stunned after punching a block. A forward dash uses Dash.ForwardMissStun
		ShowShield = true, -- false hides the see-through blue shield in front of a blocker
	},

	Run = {
		SpeedMultiplier = 1.5, -- walk speed in run mode (16 * 1.5 = 24 studs per second). Paused by any slowdown (see MoveSpeed)
	},

	ShiftLock = {
		-- Studs the camera moves from the character: right, up, back. The character then stands left of the marker
		CameraOffset = Vector3.new(1.75, 0, 0),
	},

	HitboxDebug = {
		Visible = true, -- false hides every red hitbox
		ShowTime = 0.15, -- seconds each red box stays on screen
	},
}
