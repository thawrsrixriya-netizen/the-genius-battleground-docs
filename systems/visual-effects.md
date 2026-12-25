# Visual effects

## Purpose
Effects that only change how the game looks. The first one: when a **slam** drives its target into the ground, a few rocks and some dust scatter from that spot, with small pebbles flying up in a ring around it.
(The lightning of the skills is older and works on its own, see `skills.md`.)

## Changing the look in Studio (no code)
Everything is in `ReplicatedStorage.Effects.Slam`. Changes apply the next time Play starts.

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
1. **Server:** `Knockback.Slam` fires `ReplicatedStorage.Remotes.GroundImpact` to all clients with `"Slam"` and the target. This covers every slam, also those of the Attack Dummy.
2. **Client:** `ReplicatedStorage.Client.GroundImpact` waits until it sees the body reach the ground, then plays the effect on the ground below it.
   So a target slammed in the air (for example after an uppercut) makes the rocks when it lands, not when it is hit.
3. The rocks are moved by the script, not by physics. They bounce once, lie still and fade. They touch nothing and no hitbox or raycast finds them.

There is no effect when:
- the slam misses, is dodged, or the target has `SuperArmor` (for example floating in a Storm Field);
- the target gets up before it lands, for example with an escape dash, or finds no ground within 2 seconds;
- the impact is more than 200 studs from the camera, or the target is not streamed in.

At most 120 rocks and pebbles are on screen at once. Impacts beyond that make fewer of them, or only dust.
None start where there is no ground, so a slam on a small platform has fewer pebbles.

## Using it for another attack
1. Copy the folder `ReplicatedStorage.Effects.Slam`, rename the copy and change it.
2. On the server, when the target is knocked down: `ReplicatedStorage.Remotes.GroundImpact:FireAllClients("<folder name>", targetCharacter)`.

It always plays where a character lands. An effect at another place needs its own code.
