# Visual effects

## Purpose
Effects that only change how the game looks. The first one: when a **slam** drives its target into the ground, a few rocks and some dust scatter from that spot, with small pebbles flying up in a ring around it.
When the target of an **uppercut** or of a **normal knockback** (punch 4 and the punch of the forward dash) falls to the ground, the same rocks and dust scatter there, without the pebbles.
(The lightning of the skills is older and works on its own, see `skills.md`.)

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

It always plays where a character lands. An effect at another place needs its own code.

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
`ReplicatedStorage.Client.DashEffect` runs on every client and draws the effect for every player it sees. There is no remote.
- **This player:** `DashInput` sets the attribute `DashVisible` on the Player (own client only) while a normal or escape dash moves the character, so the effect starts at once.
- **Other players:** it reads the character attribute `Dashing`, set by the server. Positions arrive later than attributes, so it draws only while the character moves faster than 28 studs per second, up to 0.3 seconds after `Dashing` ends.
- Rocks are placed by the distance covered, so a dash that is cut short has fewer of them. They are anchored, touch nothing, and no hitbox or raycast finds them.

There is no effect for:
- lightning dashes (`Vanished`), which have their own effect (below), and the dashes of skills 2 and 4;
- a character that is knocked down, or more than 200 studs from the camera.

There are no rocks where the ground is more than 4.5 studs below the character's centre (it is 3 when standing). At most 120 dash rocks are on screen at once, counted apart from the rocks of impacts.

# Lightning dash: static and lightning

The side and back dashes of lightning mode (`lightning-mode.md`). Start: the body turns into static like an old TV and collapses into a line. During the dash: a bolt follows the path of the hidden body. End: static covers the body and thins out.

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
- **Other players:** the character attributes `Vanished` together with `Dashing`. `ModeDashesLeft` tells two dashes in a row apart. It ends when `VanishEffect` shows the body again.
- `VanishEffect` still hides and shows the real body. The static is made of separate parts placed over it, so this script never changes the character.
- The static does not delay the dash: at the start it stays behind where the body was; at the end the body can already be hit.
- At most 10 bolts and 600 pixels are on screen at once, and nothing more than 200 studs from the camera is drawn.
