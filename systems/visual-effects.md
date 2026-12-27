# Visual effects

## Purpose
Effects that only change how the game looks. The first one: when a **slam** drives its target into the ground, a few rocks and some dust scatter from that spot, with small pebbles flying up in a ring around it.
When the target of an **uppercut** or of a **normal knockback** (punch 4 and the punch of the forward dash) falls to the ground, the same rocks and dust scatter there, without the pebbles.
(The lightning of skills 2 to 4 is older and works on its own, see `skills.md`. The Shock Grab has its own section at the end of this page.)

## Changing the look in Studio (no code)
Each move has its own folder with the same contents: `Slam`, `Uppercut` and `Knockback` in `ReplicatedStorage.Effects`. Changing one does not change the others. The tables below name `Slam`; the other two work the same and start with the same values, but have no `Pebble...` attributes. Changes apply the next time Play starts.

| To change | Where |
|---|---|
| Number, size, speed, height and time of the rocks and pebbles | Attributes of the folder `Slam`, see below |
| Shape of the rocks and pebbles | The parts in `Slam.Rocks`. One is picked at random for each rock or pebble; pebbles are the same parts, only smaller. Add, replace or resize parts (also MeshParts) freely, but put them directly in the folder |
| Colour of the rocks | Untick the attribute `MatchGround`, then set `Color` and `Material` of the parts in `Slam.Rocks` |
| Dust | `Slam.Burst.Center.Dust`, a ParticleEmitter. The attribute `EmitCount` on it is the number of particles |
| More particles, such as sparks | Add more ParticleEmitters anywhere inside `Slam.Burst`, each with its own `EmitCount` (10 if missing). Keep `Enabled` off |

| Attribute of `Slam` | Value | Meaning |
|---|---|---|
| `RockCount` | 10 | Rocks per impact |
| `RockScale` | 0.6 to 1.4 | Size, as a multiple of the part in `Rocks` |
| `RockSpeed` | 8 to 18 | Studs per second sideways |
| `RockLift` | 16 to 30 | Studs per second upwards |
| `PebbleCount` | 14 | Pebbles per impact, in the ring around the rocks. 0 or missing: none |
| `PebbleScale` | 0.2 to 0.45 | Size, as a multiple of the part in `Rocks` |
| `PebbleRadius` | 3 to 4.5 | Studs from the impact where they fly up |
| `PebbleSpeed` | 3 to 9 | Studs per second outwards |
| `PebbleLift` | 14 to 26 | Studs per second upwards |
| `RockTime` | 1.2 | Seconds until the rocks and pebbles are gone; the last 0.3 fade out |
| `MatchGround` | true | Rocks take the colour of the ground in slightly different shades, and its material unless that is Plastic or SmoothPlastic |

All values are provisional.

## How it works
1. **Server:** `Knockback.Slam`, `Knockback.Uppercut` and `Knockback.Launch` fire `ReplicatedStorage.Remotes.GroundImpact` to all clients with `"Slam"`, `"Uppercut"` or `"Knockback"` and the target. This covers every use of them, also by the dummies. `Knockback.Throw`, which the skills use, has no effect.
2. **Client:** `ReplicatedStorage.Client.GroundImpact` waits until it sees the body reach the ground, then plays the effect on the ground below it.
   So a target slammed in the air (for example after an uppercut) makes the rocks when it lands, not when it is hit. If it was in the air from another hit, only the effect of the slam plays.
   The effect plays once, at the first landing. A body that slides on leaves the rocks behind.
3. The rocks are moved by the script, not by physics. They bounce once, lie still and fade. They touch nothing and no hitbox or raycast finds them.

There is no effect when:
- the attack misses, is dodged, or the target has `SuperArmor` (for example floating in a Storm Field);
- the target gets up before it lands, for example with an escape dash or because a Volt Rush catches it, or finds no ground within 2.5 seconds;
- a skill grabs the target before it lands (attribute `Grabbed`);
- the impact is more than 200 studs from the camera, or the target is not streamed in.

**Late falls:** the rocks wait until the screen shows the fall. Dummies used to fall about a second late the first time (fixed in version 105, see `training-dummy.md`). It is not known if this can happen with a player who has stood still since before the viewer joined.

At most 120 rocks and pebbles are on screen at once. Impacts beyond that make fewer of them, or only dust.
None start where there is no ground, so a slam on a small platform has fewer pebbles.

## Using it for another attack
1. Copy the folder `ReplicatedStorage.Effects.Slam`, rename the copy and change it.
2. On the server, when the target is knocked down: `ReplicatedStorage.Remotes.GroundImpact:FireAllClients("<folder name>", targetCharacter)`.

It then plays where that character lands. To play it at a place instead, from a client script: `ReplicatedStorage.Client.GroundImpact.PlayAt:Fire("<folder name>", position)`. It needs ground within about 3 studs below the position.

# Dash: rocks and wind

During a dash, small rocks pop up from the ground in two rows along the path, and pale streaks of wind trail behind the character. (Its script is separate from the one for impacts above.)

## Changing the look in Studio (no code)
Everything is in `ReplicatedStorage.Effects.Dash`. Changes apply the next time Play starts.

| To change | Where |
|---|---|
| Number, size and time of the rocks, width of the path | Attributes of the folder `Dash`, see below |
| Shape of the rocks | The parts in `Dash.Rocks`. One is picked at random for each rock |
| Colour of the rocks | Untick `MatchGround`, then set `Color` and `Material` of the parts in `Dash.Rocks` |
| Colour of the wind | `Color` of the Trails `Streak1` to `Streak6` in `Dash.Wind` |
| How strong the wind looks | `Transparency` of the same Trails (lower is stronger) |
| Length of the streaks | `Lifetime` of the Trails, in seconds |
| Thickness and place of a streak | The two Attachments of the Trail, such as `Streak1A` and `Streak1B`: the distance between them is the thickness. `Wind` faces the way of the dash |
| More or fewer streaks | Copy or delete Trails with their Attachments. A ParticleEmitter in `Wind` also works and runs for the length of the dash |

| Attribute of `Dash` | Value | Meaning |
|---|---|---|
| `RockSpacing` | 2.2 | Studs between two pairs of rocks. Lower: more rocks. At least 0.5 |
| `RockScale` | 0.9 to 1.6 | Size, as a multiple of the part in `Rocks` |
| `RockSide` | 1.2 to 2 | Studs from the middle of the path to a rock |
| `RockTime` | 0.9 | Seconds until a rock is gone, including the last 0.25 in which it sinks into the ground |
| `MatchGround` | true | As for the slam above |
| `WindSpin` | 120 | Degrees per second the streaks turn around the character. 0: straight |

All values are provisional.

## How it works
`ReplicatedStorage.Client.DashEffect` runs on every client and draws the effect for every player it sees. 
- **This player:** `DashInput` sets the attribute `DashVisible` on the Player (own client only) while a normal or escape dash moves the character, so the effect starts at once.
- **Other players:** it reads the character attribute `Dashing`, set by the server. Positions arrive later than attributes, so it draws only while the character moves faster than 28 studs per second, up to 0.3 seconds after `Dashing` ends.
- Rocks are placed by the distance covered, so a dash that is cut short has fewer of them. They are anchored, touch nothing, and no hitbox or raycast finds them.

There is no effect for:
- lightning dashes (`Vanished`), which have their own effect (below), and the dashes of skills 2 and 4;
- a character that is knocked down, or more than 200 studs from the camera.

There are no rocks where the ground is more than 4.5 studs below the character's centre (it is 3 when standing). At most 120 dash rocks are on screen at once, counted apart from the rocks of impacts.

# Lightning dash: static and lightning

The dashes of lightning mode (`lightning-mode.md`). The forward dash ends with a backhand, see the next section. Start: the body turns into static like an old TV and collapses into a line. During the dash: a bolt follows the path of the hidden body. End: static covers the body and thins out.

## Changing the look in Studio (no code)
Everything is in `ReplicatedStorage.Effects.LightningDash`. Changes apply the next time Play starts.

| To change | Where |
|---|---|
| Colour of the bolt and of the glow around it | `Color` of the parts `Bolt` and `Glow`. `Transparency` of `Glow`: lower is stronger |
| Light on the surroundings | `Light`, a PointLight: `Color`, `Brightness`, `Range` |
| Colours of the static | The parts in `Pixels`, used in equal numbers. Add or delete parts for other colours |
| Colour of the figure under the static | `Color` of the part `Body` |

| Attribute of `LightningDash` | Value | Meaning |
|---|---|---|
| `BoltWidth` | 0.4 | Studs, thickness of the main bolt |
| `GlowWidth` | 1.2 | Studs, thickness of the glow |
| `Jitter` | 1.3 | How jagged the bolt is. 0: smooth |
| `Strands` | 2 | Thin bolts around the main one, 0 to 5 |
| `ArcCount` | 7 | Short sparks around the hidden body. 0 also removes the light |
| `BoltFadeTime` | 0.25 | Seconds the bolt stays after the dash while it gets thinner |
| `StaticTime` | 0.25 | Seconds of static, at the start and again at the end. 0: none |
| `StaticCount` | 170 | Pixels of the static, at most 300 |
| `StaticWidth` | 0.15 to 0.7 | Studs, width of a pixel |

All values are provisional.

## How it works
`ReplicatedStorage.Client.LightningDashEffect` runs on every client. There is no remote.
- **This player:** the Player attributes `Vanishing` and `LightningDashAt`, set by `DashInput`, so it starts at once.
- **Other players:** the character attributes `Vanished` together with `Dashing`. `ModeDashesLeft` tells two dashes in a row apart. For the forward dash: `LightningForward` is `"Hidden"`. It ends when `VanishEffect` shows the body again.
- `VanishEffect` still hides and shows the real body. The static is made of separate parts placed over it, so this script never changes the character.
- The static does not delay the dash: at the start it stays behind where the body was; at the end the body can already be hit.
- At most 10 bolts and 600 pixels are on screen at once, and nothing more than 200 studs from the camera is drawn.

# Forward dash in lightning mode: backhand

While lightning mode is on, the forward dash looks like a lightning dash (section above) instead of having rocks and wind. Just before the hit the body comes back and the right hand sweeps from the left out to the right, back of the hand first, with strong lightning behind it. Looks only: the hidden attacker can still be hit.

## Changing the look in Studio (no code)
Everything is in `ReplicatedStorage.Effects.Backhand`: the parts `Bolt` and `Glow`, the PointLight `Light` and these attributes. Changes apply the next time Play starts.

| Attribute of `Backhand` | Value | Meaning |
|---|---|---|
| `RevealTime` | 0.08 | Seconds before the expected hit, or before the end of a miss, at which the body comes back. Higher: opponents see the attacker earlier |
| `Angle` | 184 | Direction of the hand in degrees, as in `Swipe`: 180 is left to right, more also goes up |
| `ArmAngle`, `Twist`, `Lean` | 85, 50, 14 | Degrees: how far the arm swings to each side, how far the body turns with it, how far it leans |
| `Stance` | 22 | Degrees the right leg is in front and the left one behind |
| `WindUp`, `SwingTime`, `HoldTime`, `ReturnTime` | 0.08, 0.18, 0.12, 0.2 | Seconds of each part of the movement |
| `ClawCount`, `ClawSpacing`, `ClawWidth`, `GlowWidth`, `Jitter`, `Gaps`, `Size` | 6, 0.75, 0.22, 0.64, 0.42, 0.07, 1.15 | The bolts behind the hand, as in `SlamSwipe` |
| `BranchCount`, `ArcCount`, `ArcSpread`, `ArcLength`, `HandArcCount` | 16, 28, 3.4, 2.8, 10 | Forks and small lightning |
| `StrikeCount`, `StrikeLength` | 9, 4.2 | Long lightning |
| `FadeTime` | 0.4 | Seconds until the lightning is gone |

All values are provisional.

## How it works
1. `DashInput` moves the character as in the normal forward dash, only faster. It estimates the time to the hit, and at `RevealTime` ends `Vanishing`, sets the Player attribute `BackhandAt` and fires `ReplicatedStorage.Remotes.Backhand`.
2. `DashServer` sets the character attribute `LightningForward` to `"Hidden"` at the start and `"Shown"` at that remote, and passes the remote on to the other players, once per dash. It does not set `Vanished`, because that would make the attacker impossible to hit.
3. `BackhandEffect` moves the whole body with `SwipePose.StartFrom` (upright, because the dash leaves a deep run behind) and draws with `HandLightning`. A stun does not cut the sweep short before the hand has arrived, because a block or a miss stuns the attacker right then. A knockdown does.

The expected hit is only an estimate: a target that moves can be hit a little earlier or later than the hand passes.

# Normal punch: swipe with electric claws

Punches 1 to 4 are swipes with the right hand. Ragged bolts of lightning follow the hand and only hint at the marks of a claw; they fork, break apart and fade. Small lightning flickers in the air around them. The slam and the uppercut have their own effects (below); the punch of the forward dash has none.

## Changing the look in Studio (no code)
Everything is in `ReplicatedStorage.Effects.Swipe`. Changes apply the next time Play starts; during Play they can be tried on the client, but are lost when Play stops.

| To change | Where |
|---|---|
| Colour of the marks and of the glow around them | `Color` of the parts `Bolt` and `Glow`. `Transparency` of `Glow`: lower is stronger |
| Light on the surroundings | `Light`, a PointLight: `Color`, `Brightness`, `Range` |
| Direction and size of one punch | Attributes of `Swipe1` to `Swipe4`, see below |

| Attribute of `Swipe` | Value | Meaning |
|---|---|---|
| `ClawCount` | 3 | Bolts that follow the hand, 1 to 8 |
| `ClawSpacing` | 0.8 | Studs between two of them, on average |
| `ClawWidth` | 0.11 | Studs, thickness of a bolt. Each piece differs |
| `GlowWidth` | 0.3 | Studs, thickness of the glow |
| `ClawLength` | 120 | Degrees, how much of a circle around the attacker a bolt covers at most |
| `ClawRadius` | 4.2 | Studs from the attacker to the marks |
| `Jitter` | 0.34 | Studs, how far the bolts stray. Lower: a clearer claw shape (0.12 in version 129). Higher: wilder |
| `Gaps` | 0.07 | Share of each bolt that is missing. It grows while it fades |
| `BranchCount` | 7 | Forks, 0 to 20 |
| `ArcCount` | 16 | Small lightning around the swipe, 0 to 30 |
| `ArcSpread` | 2.2 | Studs from the swipe within which it appears |
| `ArcLength` | 1.8 | Studs, its usual length |
| `HandArcCount` | 5 | Short sparks around the hand |
| `FadeTime` | 0.28 | Seconds the lightning takes to fade after the swing |
| `WindUp` | 0.06 | Seconds the hand is drawn back |
| `SwingTime` | 0.1 | Seconds of the swing. `WindUp` + `SwingTime` should stay close to `Punch.HitDelay` (0.15), the moment of the hit |
| `HoldTime` | 0.08 | Seconds the arm stays at the end of the swing |
| `ReturnTime` | 0.16 | Seconds until the arm is back. All four times together should not be much longer than `Punch.Interval` (0.4) |
| `ArmAngle` | 60 | Degrees the arm swings to each side of the front |
| `Twist` | 32 | Degrees the body turns with a level swipe |
| `Lean` | 14 | Degrees the body bends with a downward swipe |

| Attribute | `Swipe1` | `Swipe2` | `Swipe3` | `Swipe4` | Meaning |
|---|---|---|---|---|---|
| `Angle` | 45 | 205 | 5 | 78 | Direction of the hand in degrees, seen from behind. 0: right to left, 90: down, 180: left to right, 270: up |
| `Scale` | 1 | 1 | 1 | 1.25 | Size of the marks |

All values are provisional. For the same direction in every punch, give all four the same `Angle`.

## How it works
1. **Server:** `PunchHit.PlayAnimation` fires `ReplicatedStorage.Remotes.PunchSwipe` to all clients with the attacker and the punch (1 to 4), unless the punch is a slam or an uppercut. Players and dummies both use it. The attacker's own client also waits for it, so with delay the swipe starts late, together with the hit.
   A fourth punch pressed in the air that the server then does not accept as a slam hits like a normal punch, but shows no swipe.
2. **Claws:** `ReplicatedStorage.Client.SwipeEffect` draws the marks. They move with the attacker during the swing and then stay where they are. They touch nothing and no hitbox or raycast finds them. At most 10 swipes are on screen at once, none farther than 200 studs from the camera.
3. **Body:** `ReplicatedStorage.Client.SwipePose` turns the right arm, torso and head, and turns the legs back so that they keep their direction. It lies on top of the standing and walking pose. `MovementAnimation` and `TGBStandingIdle` write the same joints, so each calls `SwipePose.Restore()` before and `SwipePose.Update()` after writing. Only `Motor6D.Transform` is changed, on the clients, so server hitboxes do not notice it.

The swipe of the body ends early when the character gets `Stunned`, `KnockedDown`, `Grabbed`, `Blocking`, `UsingSkill` or `Vanished`, or dies.

**Real animations:** put an id into `ReplicatedStorage.Animations.Punch.Punch1` to `Punch4`. The swipe pose of that punch is then off, and the claws stay.

## Stronger punch 4
`Swipe4` also accepts every attribute of `Swipe` except those for times of the swing and the body (`WindUp`, `SwingTime`, `HoldTime`, `ReturnTime`, `ArmAngle`, `Twist`, `Lean`), and its own `Bolt`, `Glow` and `Light`. They win over those of `Swipe`, for this punch only. The same works in `Swipe1` to `Swipe3`, and in children of `SwipeLightning` with these names.

| Attribute | `Swipe.Swipe4` | Punches 1 to 3 | `SwipeLightning.Swipe4` |
|---|---|---|---|
| `ClawCount` | 5 | 3 | 6 |
| `ClawWidth` | 0.16 | 0.11 | 0.22 |
| `GlowWidth` | 0.45 | 0.3 | 0.64 |
| `BranchCount` | 12 | 7 | 16 |
| `ArcCount` | 24 | 16 | 28 |
| `ArcSpread` | 2.8 | 2.2 | 3.4 |
| `ArcLength` | 2.2 | 1.8 | 2.8 |
| `HandArcCount` | 8 | 5 | 10 |
| `FadeTime` | 0.4 | 0.28 | 0.48 |
| `StrikeCount` | 5 | 0 | 9 |
| `StrikeLength` | 3 | None | 4.5 |
| `Light` | Brightness 6, range 22 | 3, 16 | 9, 28 |

`Angle` and `Scale` always come from `Swipe.Swipe4`. All values are provisional.

## Stronger swipe in lightning mode
While the attacker is in lightning mode (`lightning-mode.md`, character attribute `Mode`), punches 1 to 4 use the values in `ReplicatedStorage.Effects.SwipeLightning` instead. Changing them does not change the normal swipe.
The folder has its own `Bolt`, `Glow` and `Light`. It accepts the attributes of `Swipe` from the table above except those for times of the swing and the body (`WindUp`, `SwingTime`, `HoldTime`, `ReturnTime`, `ArmAngle`, `Twist`, `Lean`). What is missing in it comes from `Swipe`.

| Attribute of `SwipeLightning` | Value | In `Swipe` |
|---|---|---|
| `ClawCount` | 5 | 3 |
| `ClawSpacing` | 0.75 | 0.8 |
| `ClawWidth` | 0.17 | 0.11 |
| `GlowWidth` | 0.5 | 0.3 |
| `Jitter` | 0.4 | 0.34 |
| `BranchCount` | 12 | 7 |
| `ArcCount` | 22 | 16 |
| `ArcSpread` | 3 | 2.2 |
| `ArcLength` | 2.4 | 1.8 |
| `HandArcCount` | 8 | 5 |
| `FadeTime` | 0.38 | 0.28 |
| `Size` | 1.15 | Not set (1). Size of the whole effect, multiplied by `Scale` of the punch |
| `StrikeCount` | 5 | Not set (0). Long lightning that shoots outwards, 0 to 12 |
| `StrikeLength` | 3.5 | Not set. Studs, usual length of it |

`Light` has `Brightness` 6 and `Range` 22 (normal: 3 and 16). All values are provisional. The effect is larger than the hitbox and says nothing about the reach.
The look is chosen when the swipe starts and stays until it has faded, also when the mode ends meanwhile.

# Slam: tilted roll and lightning

The attacker tips over sideways in the air (head to the left, right arm up) and, still tipped, rolls once around its own long axis, the line from the head to the hips. The roll brings the right arm down in front for the hit. The attacker lands low with the right hand on the ground. Ragged bolts follow the right hand while it comes down for the attack and are gone when the attacker lands. Where the hand lands, a few small rocks scatter. The rocks and dust where the **target** lands are a separate effect, see the top of this page.

## Changing the look in Studio (no code)
Everything is in `ReplicatedStorage.Effects.SlamSwipe`. Changes apply the next time Play starts; during Play they can be tried on the client, but are lost when Play stops.

| To change | Where |
|---|---|
| Colour of the bolts and of the glow around them | `Color` of the parts `Bolt` and `Glow`. `Transparency` of `Glow`: lower is stronger |
| Light on the surroundings | `Light`, a PointLight: `Color`, `Brightness`, `Range` |

| Attribute of `SlamSwipe` | Value | In `SlamSwipeLightning` | Meaning |
|---|---|---|---|
| `ClawCount` | 4 | 5 | Bolts that follow the hand, 1 to 8 |
| `ClawSpacing` | 0.75 | Not set | Studs between two of them, outwards from the hand |
| `ClawWidth` | 0.17 | 0.22 | Studs, thickness of a bolt. Each piece differs |
| `GlowWidth` | 0.48 | 0.64 | Studs, thickness of the glow |
| `Jitter` | 0.36 | 0.42 | Studs, how far the bolts stray |
| `Gaps` | 0.07 | Not set | Share of each bolt that is missing. It grows while it fades |
| `BranchCount` | 10 | 14 | Forks, 0 to 20 |
| `ArcCount` | 18 | 24 | Small lightning around the way of the hand, 0 to 30 |
| `ArcSpread` | 2.4 | 3 | Studs from the way of the hand within which it appears |
| `ArcLength` | 2 | 2.5 | Studs, its usual length |
| `StrikeCount` | 8 | 12 | Long lightning that shoots outwards, 0 to 16 |
| `StrikeLength` | 3.2 | 4.2 | Studs, its usual length |
| `HandArcCount` | 8 | 10 | Short sparks around the hand |
| `FadeTime` | 0.18 | 0.22 | Seconds until a piece behind the hand is gone. What is left at the landing disappears within 0.06 seconds |
| `AttackAngle` | 200 | Not set | Degrees of the roll after which the hand draws no more lightning. The arm is in front at 90 and down at 180 |
| `Size` | 1 | 1.15 | Size of the whole effect |

The motion, only in `SlamSwipe`:

| Attribute | Value | Meaning |
|---|---|---|
| `Tilt` | 70 | Degrees the body is tipped to the left, and so the slope of the axis it rolls around. 0: upright, 90: level |
| `WindUp` | 0.08 | Seconds to tip over with the right arm up |
| `TurnDelay` | 0.06 | Seconds from the start until the body begins to roll. The arm is in front about 0.08 seconds later; together they should stay close to `Punch.HitDelay` (0.15), the moment of the hit |
| `TurnTimeMin` | 0.26 | Seconds of the roll when the ground is close. Lower: faster. The first 110 degrees, up to the hit, always have this speed |
| `TurnTimeMax` | 0.5 | Seconds of the roll at most, in a long fall |
| `Hop` | 1.2 | Studs the body is lifted while it rolls close to the ground |
| `LandHold` | 0.16 | Seconds on the ground with the hand down |
| `ReturnTime` | 0.22 | Seconds to stand up again |

`SlamSwipeLightning` is used while the attacker is in lightning mode; what is missing in it comes from `SlamSwipe`. Its `Light` has brightness 9 and range 28 in place of 6 and 22. All values are provisional.

**Rocks at the hand:** `ReplicatedStorage.Effects.SlamLanding` works like `Slam` at the top of this page, without pebbles and dust: `RockCount` 6, `RockScale` 0.25 to 0.5, `RockSpeed` 4 to 9, `RockLift` 9 to 17, `RockTime` 0.8, `MatchGround` true. They are the same in lightning mode.

## How it works
1. **Server:** `PunchHit.PlayAnimation` fires `ReplicatedStorage.Remotes.SlamSwipe` to all clients with the attacker when a slam starts, hit or miss. The attacker's own client also waits for it, so with delay the motion starts late, together with the hit.
   A slam that the server then does not accept (see `punch-chain.md`) hits like a normal punch 4 but has shown the slam.
2. **Body:** `ReplicatedStorage.Client.SlamPose` moves all six joints. It measures the fall and rolls just fast enough to be round at the landing, within `TurnTimeMin` and `TurnTimeMax`. When the feet touch the ground first, the turn ends there with a small hop. Without ground it gives up after 3 seconds.
   It lies on top of standing, walking, jumping and the swipe: `SwipePose.Restore` and `SwipePose.Update` call it, so a script that writes the same joints needs only those two.
   Only `Motor6D.Transform` is changed, on the clients. The root part does not turn, so movement, hitboxes and camera do not notice it, and the player is not locked.
3. **Lightning:** `ReplicatedStorage.Client.SlamEffect` starts `ReplicatedStorage.Client.HandLightning`, which notes where the right arm is in every frame and draws the bolts along it. They touch nothing, and no hitbox or raycast finds them. At most 6 slams and uppercuts together are on screen at once, none farther than 200 studs from the camera. One slam uses about 500 parts, about 670 in lightning mode.
4. **Landing:** when the hand is on the ground, `SlamEffect` fires the BindableEvent `ReplicatedStorage.Client.GroundImpact.PlayAt`, which scatters the rocks of `ReplicatedStorage.Effects.SlamLanding` there.

The motion ends early when the character gets `Stunned`, `KnockedDown`, `Grabbed`, `Blocking`, `UsingSkill` or `Vanished`, or dies. A dash ends it only when it starts after the attack is over (the hand has stopped drawing), because the hit still lands during a dash.

**Real animation:** put an id into `ReplicatedStorage.Animations.Punch.Slam`. The scripted motion is then off and the lightning follows the hand of the animation. The lightning and the small rocks still follow the times of the scripted motion.

# Uppercut: turn and lightning

The attacker dips, turns once around the upright body like a spinning top with the right hand low, and swipes the right hand straight up past the head out of the turn. The left hand is in the pocket. Ragged bolts follow the right hand around the body and up, and fade as soon as it has arrived. The rocks and dust where the **target** lands are a separate effect, see the top of this page.

## Changing the look in Studio (no code)
Everything is in `ReplicatedStorage.Effects.UppercutSwipe`. It has the same parts, light and lightning attributes as `SlamSwipe` above, with the same starting values, except `AttackAngle`. Changing one does not change the other. Changes apply the next time Play starts; during Play they can be tried on the client, but are lost when Play stops.

| Attribute of `UppercutSwipe` | Value | Meaning |
|---|---|---|
| `StrikeLift` | 0.8 | How strongly the long lightning bends upwards. 0: straight away from the body. Also works in `SlamSwipe`, where it is not set |
| `WindUp` | 0.08 | Seconds to dip |
| `Turns` | 1 | Full turns around the upright axis, to the left. 0: no turn |
| `TurnTime` | 0.35 | Seconds until the turn is complete. Keep it close to `Punch.Uppercut.HitDelay` (0.35), so that the attacker faces the target at the hit |
| `SwingDelay` | 0.28 | Seconds from the start until the hand goes up |
| `SwingTime` | 0.18 | Seconds the hand needs to the top. It is in front of the body at about the moment of the hit |
| `Dip` | 0.8 | Studs the body goes down. The legs spread so that the feet stay on the ground |
| `Lean` | 25 | Degrees the body leans forward in the dip. At the top it leans back by 40% of this |
| `Rise` | 0.4 | Studs the body is lifted at the top |
| `HoldTime` | 0.1 | Seconds with the hand at the top |
| `ReturnTime` | 0.2 | Seconds back to normal |

`UppercutSwipeLightning` is used while the attacker is in lightning mode and starts with the values of `SlamSwipeLightning`; what is missing in it comes from `UppercutSwipe`. The motion is always read from `UppercutSwipe`. All values are provisional.

## How it works
1. **Server:** `PunchHit.PlayAnimation` fires `ReplicatedStorage.Remotes.UppercutSwipe` to all clients with the attacker when an uppercut starts, hit or miss. Players and the attacking dummy both use it. The attacker's own client also waits for it, so with delay the motion starts late, together with the hit.
2. **Body:** `ReplicatedStorage.Client.UppercutPose` moves all six joints, on top of standing, walking, the swipe and the slam: `SwipePose.Restore` and `SwipePose.Update` call it, so a script that writes the same joints needs only those two.
   Only `Motor6D.Transform` is changed, on the clients. The root part does not turn, so movement, hitboxes and camera do not notice it, and the player is not locked.
3. **Lightning:** `ReplicatedStorage.Client.UppercutEffect` starts `ReplicatedStorage.Client.HandLightning`, which notes where the right arm is in every frame and draws the bolts along it. Because the arm is very fast here, it also fills in places between two frames.

The motion ends early when the character gets `Stunned`, `KnockedDown`, `Grabbed`, `Blocking`, `UsingSkill` or `Vanished`, or dies. A dash ends it only when it starts after the attack is over (the hand has stopped drawing), because the hit still lands during a dash.

**Real animation:** put an id into `ReplicatedStorage.Animations.Punch.Uppercut`. The scripted motion is then off and the lightning follows the hand of the animation, from 0.03 seconds after the start until `SwingDelay` + `SwingTime`.

## Lightning behind a hand for another attack
Client scripts can call `HandLightning.Start` with a table: `Name`, `Arm`, `Root`, `Settings` and `Fallback` (effect folders like `SlamSwipe`), `GetPhase` (returns `"Before"`, `"Draw"` or `"After"`) and, if needed, `GetCutAt` and `MaxTurn`. `SlamEffect` and `UppercutEffect` are examples. The slam, the uppercut and the backhand share its limit of 6 effects on screen at once.

# Lightning mode: turning it on

At the press of `R` (`lightning-mode.md`) the hands come out of the pockets, the arms open to both sides, slanting down with the hands below the shoulders (the shape is from the owner's drawing), while the body floats up a little and the electricity catches, and the body comes down low with the right hand on the ground. It then stands up.

## Changing the look in Studio (no code)
Everything is in `ReplicatedStorage.Effects.ModeStart`. Changes apply the next time Play starts; during Play they can be tried on the client, but are lost when Play stops.

The times up to the landing are shares of `CombatConfig.Skills.LightningMode.WindUp` (1.6 seconds), so the motion gets slower or faster with it.

| Attribute of `ModeStart` | Value | Meaning |
|---|---|---|
| `HandOutAt` | 0.19 | Share of the wind-up at which the hands are out of the pockets |
| `SparkAt` | 0.24 | Share at which the electricity starts |
| `OpenAt` | 0.54 | Share at which the arms are open and the body is up |
| `FallAt` | 0.76 | Share at which the body starts to come down. The lightning at the hands ends here |
| `LandAt` | 0.87 | Share at which the hand is on the ground |
| `LandHold` | 0.22 | Seconds in the low pose after the wind-up |
| `ReturnTime` | 0.45 | Seconds to stand up |
| `Float` | 1.3 | Studs the body floats up. It drifts 0.12 higher while it hangs |
| `ArmAngle` | 53 | Degrees between the open arms and straight down. 90: level. It opens 2 more while it floats |
| `ArmBack` | 5 | Degrees the open arms point backwards |
| `LeanBack` | 6 | Degrees the body leans back in the air |

The lightning at the hands uses the parts `Bolt` and `Glow`, the PointLight `Light` and the same attributes as the slam, for each hand: `ClawCount` 3, `ClawSpacing` 0.6, `ClawWidth` 0.13, `GlowWidth` 0.38, `Jitter` 0.4, `Gaps` 0.1, `BranchCount` 8, `ArcCount` 14, `ArcSpread` 2.6, `ArcLength` 1.8, `StrikeCount` 5, `StrikeLength` 3.4, `StrikeLift` 0.2, `HandArcCount` 6, `FadeTime` 0.18, `Size` 1. The electricity on the limbs is `LightningLimbs`, see the next section.

**Rocks at the hand:** `ReplicatedStorage.Effects.ModeLanding`, a copy of `SlamLanding` with `RockCount` 5.

All values are provisional.

## How it works
1. `ReplicatedStorage.Client.ModePose` runs on every client and starts by itself for every player whose character gets `UsingSkill` = `"LightningMode"`. There is no remote. It starts from the joints as they were last on screen, so it blends out of standing, walking and running.
2. It lies on top of all other scripted poses: `SwipePose.Restore` and `SwipePose.Update` call it. Only `Motor6D.Transform` changes; the root part and the hitboxes stay where they are. The body is lifted when a foot would go through the ground.
3. In the air there is no extra float. The arms stay open until the feet reach the ground, then the hand goes down in 0.1 seconds.
4. It is cancelled within 0.08 seconds when the wind-up is: `Stunned`, `KnockedDown`, `Grabbed`, death, or `UsingSkill` gone without `Mode`. After the wind-up it ends as fast with `Blocking`, `Punching`, `Dashing`, `UsingSkill` or `Vanished`, and in 0.12 seconds when the player walks or jumps.
5. `ReplicatedStorage.Client.ModeEffect` starts `HandLightning` for both arms (up to 150 studs from the camera; two of its at most 6 effects per player) and fires `GroundImpact.PlayAt` with `"ModeLanding"` when the hand is down.

For other client scripts: `ModePose.Get(character)` returns the running motion or nil, `ModePose.IsCharged(character)` is true from `SparkAt` until the wind-up is over.

# Lightning mode: electricity on the arms and legs

While lightning mode (`lightning-mode.md`) is on, ragged bolts crawl over both arms and both legs, and small sparks jump off. It already starts while the mode turns on, see the section above.

## Changing the look in Studio (no code)
Everything is in `ReplicatedStorage.Effects.LightningLimbs`. Changes apply the next time Play starts; during Play they can be tried on the client, but are lost when Play stops.

| To change | Where |
|---|---|
| Colour of the bolts and of the glow around them | `Color` of the parts `Bolt` and `Glow`. `Transparency` of `Glow`: lower is stronger |
| Light on the surroundings | `Light`, a PointLight: `Color`, `Brightness`, `Range` |

| Attribute of `LightningLimbs` | Value | Meaning |
|---|---|---|
| `BoltCount` | 5 | Bolts that crawl over each limb, 0 to 12. Read when the mode turns on |
| `ArcCount` | 3 | Sparks that jump off each limb, 0 to 12. Read when the mode turns on |
| `BoltWidth` | 0.05 | Studs, thickness of a bolt. Each piece differs |
| `GlowWidth` | 0.15 | Studs, thickness of the glow |
| `Distance` | 0.12 | Studs between the limb and the bolts |
| `Jitter` | 0.16 | Studs, how far the bolts stray. Higher: wilder |
| `Gaps` | 0.12 | Share of each bolt that is missing |
| `ArcLength` | 0.9 | Studs, usual length of a spark |
| `StepTime` | 0.05 | Seconds between two shapes. Lower: more nervous. At least 0.02 |
| `FadeTime` | 0.2 | Seconds the electricity takes to fade when the mode ends |

All values are provisional.

## How it works
`ReplicatedStorage.Client.LightningLimbs` runs on every client and draws the effect for every player it sees whose character has the attribute `Mode` = `"Lightning"`, and already during the wind-up when `ModePose.IsCharged` says so. If the wind-up is cancelled it disappears without fading. There is no remote.
- The bolts are placed over `Left Arm`, `Right Arm`, `Left Leg` and `Right Leg` in every frame, after `VanishEffect`. A limb with a `LocalTransparencyModifier` of 0.9 or more has none, so a character hidden in a lightning dash is not given away.
- They touch nothing, and no hitbox or raycast finds them.
- At most 8 characters have it on screen at once, none farther than 150 studs from the camera. One character uses 416 parts.

# Shock Grab (skill 1)
Ragged lightning in the style of the punch swipe, for everyone who sees the skill. Looks only.
- **Wind-up:** sparks on the right arm of the user, until the skill is over.
- **Pull:** bolts with forks from the right hand to every target that is hit.
- **Hold:** bolts crawl over the held target, sparks jump off it and long lightning strikes away from it and to the ground.
- **Throw:** one burst at the target.

## Changing the look in Studio (no code)
Everything is in `ReplicatedStorage.Effects.ShockGrab`: the parts `Bolt` (bright core) and `Glow` (coloured edge), the PointLight `Light` and these attributes. Changes apply at the next cast. All values are provisional.

| Attribute | Value | Meaning |
|---|---|---|
| `BoltWidth`, `GlowWidth` | 0.17, 0.5 | Studs. Smaller lightning uses a share of it |
| `Jitter` | 0.9 | Studs the bolts from the hand stray from a straight line at most |
| `Gaps` | 0.07 | Share of the pieces that are missing |
| `StrandCount` | 3 | Bolts from the hand to the held target; one less to each of the others |
| `ForkCount` | 6 | Forks of these bolts |
| `CrawlCount` | 10 | Bolts on the body of the target |
| `ArcCount`, `ArcLength` | 12, 1.9 | Sparks in the air around the target, and their length in studs |
| `StrikeCount`, `StrikeLength` | 6, 4 | Long lightning away from the target, and its length in studs |
| `HandBoltCount` | 5 | Bolts on the arm of the user |
| `BurstTime`, `BurstSize` | 0.3, 1.5 | Seconds of the burst at the throw, and its size as a multiple |

The targets that are not held get 40% of the forks, crawling bolts, sparks and long lightning.

## How it works
1. `ReplicatedStorage.Client.SkillEffects` receives `Remotes.SkillEffect`. If the user's attribute `UsingSkill` is `"ShockGrab"`, it calls `ShockLightning.Start(target, arm, torso, seconds, isHeld)`; otherwise it draws the old lightning.
2. `ReplicatedStorage.Client.ShockLightning` moves the pieces along with the bodies in every frame and gives them a new shape every 0.04 seconds, in `Workspace.ShockLightning`.
3. It ends when the time is over, the target loses `Grabbed`, or one of the bodies is gone. The burst only comes when the target is `KnockedDown` at that moment, so only at the throw. The sparks on the arm end with `UsingSkill`.
4. At most 8 targets are drawn at once, and none farther than 200 studs from the camera.

The rock slabs that rise around the held target are separate: they are drawn at the end of `ReplicatedStorage.Client.GroundImpact`, in `Workspace.ShockCrater`.
