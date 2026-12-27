# Lightning mode (slot R)

## Purpose
Tesla's special on `R`. For a short time the user has stronger side and back dashes, stronger punches, one stronger skill, a wider block and
one automatic dodge. There is no character selection yet, so **every player has it**.
While it is on, electricity crawls over the arms and legs, normal punches have a stronger swipe effect, and all dashes have static and lightning, the forward dash also a backhand (`visual-effects.md`). Turning it on has its own motion with lightning (`visual-effects.md`). "Lightning" on the HUD is a working name.

## Turning it on
`R`, or the on-screen `R` button left of the `1` button (shown only while `PreferredInput` is `Touch`). No gamepad binding yet.
1. The user stands still for `WindUp` (1.6 seconds): no moving, turning, jumping, punching, dashing or blocking. In the air they fall straight down meanwhile (`skills.md`).
2. Losing health, being stunned or being knocked down meanwhile cancels it. The mode does not start and the full cooldown begins.
3. Otherwise the mode is on for `Duration` (20 seconds).

It cannot be started while stunned, knocked down, held, blocking or using a skill. As with other skills, a press up to `Skills.BufferTime` before a punch's
hit check or a dash is over is kept. Pressing `R` again does not turn it off. The cooldown (25 seconds) starts when the mode ends and continues through death.

## What it does
| Part | Rule | Ends the mode |
|---|---|---|
| Side and back dashes | 50% farther at 1.5 times the speed, invisible, cannot be hit. Up to 3, at least 0.4 seconds apart | With the third |
| Forward dash | 1.5 times the speed over the usual distance (at most 0.45 seconds), with the usual cooldown. It can hit sooner by the same factor, from 0.2 seconds after the start. Its hit counts as a punch, see below. It looks invisible until just before the hit, but **can be hit** | No |
| Punches | 30% more damage for 8 punches that hit someone: punches 1 to 4, slam, uppercut and the forward dash. One punch that hits several targets counts once. Missed, blocked and dodged punches do not count | With the eighth |
| Skill | The first skill deals 50% more damage | At the press, also when it misses, is blocked or is interrupted |
| Block | Protects a 30% wider angle: 234 degrees instead of 180 | No |
| Automatic dodge | The first punch or forward dash that would hit the user passes through: no damage, stun or knockback. The attacker is stunned for 0.5 seconds | Yes |

The mode also ends when the time is over or the user dies.

Details:
- **Damage:** 3 becomes 3.9 and 4 becomes 5.2. These are exact, not rounded to steps of 0.25. Shock Grab: 15 in total for the held target (9 + 6), 7.5 for the others.
- **Dodge:** every punch, slam and uppercut included, and the forward dash. It does **not** work against skills. It also works while the user is stunned or lying
  (a slam can hit there). A hit stopped by the block does not use it up. A hit from outside the block angle, or a slam into the block, does.
  It does not stop a second hit, even one at the same moment.
- **Lightning dashes** neither need nor start the normal dash cooldown. Pressed too soon after the last one, nothing happens. After the third, side and
  back dashes are normal again at once. Started while walking, they turn run mode on like other dashes. Normal punches can be thrown during them.
  Distances and times: side 27 studs in 0.3 seconds, back 37.5 studs in 0.4 seconds, as long as the normal dashes take.
  A back dash fills the whole `DashInterval`, so a second one can follow at once and the user can stay invisible almost without a break.
- **Invisible and safe:** from the start of the dash until the server has seen the body arrive, at most 0.3 seconds after the dash ended (0.1 to 0.3 in Studio).
  Without this wait the body would reappear, and could be hit, where the dash started. No attack can hit meanwhile, skills included. On the user's own screen
  the body reappears exactly when the dash ends.
- Being held by an enemy Shock Grab does not end the mode, but the time continues.

## Where things are
| Path | Type | Role |
|---|---|---|
| `ServerScriptService.Combat.Skills.LightningMode` | ModuleScript | The mode: start, end and everything it changes. Started by `SkillServer` |
| `ServerScriptService.Combat.DashServer` | Script | Runs lightning dashes and sets `Vanished` |
| `ReplicatedStorage.Client.DashInput` | Script (RunContext Client) | Moves the user in a lightning dash |
| `ReplicatedStorage.Client.VanishEffect` | Script (RunContext Client) | Hides characters, their faces and names. Looks only |
| `ReplicatedStorage.Client.LightningDashEffect` | Script (RunContext Client) | Static and lightning of the dashes. Looks only, see `visual-effects.md` |
| `ReplicatedStorage.Client.BackhandEffect` | Script (RunContext Client) | Backhand at the end of the forward dash. Looks only, see `visual-effects.md` |
| `ReplicatedStorage.Client.LightningLimbs` | Script (RunContext Client) | Electricity on the arms and legs. Looks only, see `visual-effects.md` |
| `ReplicatedStorage.Client.ModePose` | ModuleScript | Motion of the body while the mode turns on. Looks only, see `visual-effects.md` |
| `ReplicatedStorage.Client.ModeEffect` | Script (RunContext Client) | Lightning at the hands and rocks at the landing while it turns on. Looks only |
| `ServerScriptService.Combat.SkillCast` | ModuleScript | Standing still and the wind-up, shared with the Shock Grab (`skills.md`) |
| `ReplicatedStorage.Inputs.CombatContext.SkillR` | InputAction | Bindings `Keyboard` (R) and `Touch` |
| `ReplicatedStorage.Animations.Skills.LightningMode.Activate` | Animation | Empty id |
| `StarterGui.CombatGui.SkillRButton` | TextButton | Touch button |

**Remotes:** `ReplicatedStorage.Remotes.Dash` has a second, optional argument: `true` asks for a lightning dash, or in a forward dash for the faster one of the mode. `ReplicatedStorage.Remotes.Backhand` shows the end of a forward dash to the other players.

**Attributes**
| Attribute | On | Meaning | Written only by |
|---|---|---|---|
| `Mode` | character | `"Lightning"` while the mode is on | `LightningMode` |
| `ModeDashesLeft` | character | Lightning dashes left. Not set outside the mode | `LightningMode` |
| `Vanished` | character | `true` while invisible in a lightning dash or a Volt Rush (`skills.md`). `Hitbox` skips such characters | `DashServer`, `VoltRush` |
| `LightningForward` | character | Forward dash in the mode: `"Hidden"`, then `"Shown"` until the dash is over. Looks only | `DashServer` |
| `SkillRActiveUntil` | Player | When the mode runs out, in `Workspace:GetServerTimeNow()` time. Not set outside the mode | `SkillServer` |
| `SkillRReadyAt` | Player | When it can be used again, same kind of time | `SkillServer` |
| `Vanishing`, `LightningDashAt` | Player, own client only | This player is hidden in a dash of the mode; when the last one started | `DashInput` |

## Config (`CombatConfig.Skills.LightningMode`)
The owner chose `Duration`, `DashCount`, `DashInterval`, `DashSpeedMultiplier`, `ForwardDashSpeedMultiplier`, `PunchDamageMultiplier`, `PunchCount`, `SkillDamageMultiplier` and `BlockAngleMultiplier`.
The other values were proposed to the owner and can still change.

| Key | Value | Meaning |
|---|---|---|
| `Cooldown` | 25 | Seconds, from the end of the mode or from the hit that cancels the wind-up |
| `WindUp` | 1.6 | Seconds the user stands still. 0.6 until version 176, 1.0 in version 177; the owner found that too fast, the exact number is our choice. The motion follows it |
| `Duration` | 20 | Seconds, after `WindUp` |
| `DashCount` | 3 | Lightning dashes |
| `DashInterval` | 0.4 | Seconds from the start of one to the start of the next |
| `DashDistanceMultiplier` | 1.5 | Of `Dash.Back`, `Dash.Left` and `Dash.Right` |
| `DashSpeedMultiplier` | 1.5 | Same |
| `ForwardDashSpeedMultiplier` | 1.5 | Speed of the forward dash. Also divides `Dash.ForwardHitDelay` and `Dash.LaunchDelay` |
| `PunchDamageMultiplier` | 1.3 | Punches and forward dash |
| `PunchCount` | 8 | Punches that hit |
| `SkillDamageMultiplier` | 1.5 | First skill used |
| `BlockAngleMultiplier` | 1.3 | Of `Block.FrontAngle` |
| `DodgeStun` | 0.5 | Seconds the attacker is stunned by a dodge |

## Replacing the motion with a real animation
Make `Activate` for **R6**, about as long as `WindUp`, and put its asset id in `ReplicatedStorage.Animations.Skills.LightningMode.Activate`. It plays once from the press
at priority `Action`, and the scripted motion is off. No code change is needed. The lightning follows the hands of the animation at the times of `Effects.ModeStart`. Not tested yet. Lightning dashes use the normal dash animations, but the body is invisible then.

## Using it from other scripts (server only)
`local LightningMode = require(game:GetService("ServerScriptService").Combat.Skills.LightningMode)`. Every function also works for characters without the mode.
- **A new punch-like attack** must first call `Counter.Check` once (`skills.md`), and then do this for each target, after `Block.Check` and before damage: `if LightningMode.TryDodge(target, attacker) then continue end`.
  It stuns the attacker itself. Multiply the damage by `LightningMode.GetPunchMultiplier(attacker)`, and call `LightningMode.CountPunch(attacker)` once if
  at least one target lost health.
- **A new skill** must not call these. It multiplies its damage by `context.DamageMultiplier` (`skills.md`).
- `LightningMode.IsActive(character)`, `LightningMode.End(character)`.
- For effects, a client can watch the attributes `Mode` and `Vanished`.
