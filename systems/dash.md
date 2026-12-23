# Dash

## Purpose
A quick burst of movement in four directions. The forward dash goes the farthest and punches the first target in front of it.
Side dashes and normal punches together are used to get around an opponent.
There are no animations yet.

## Controls
| Input | Dash |
|---|---|
| `Q` alone, or `W` + `Q` | Forward |
| `S` + `Q` | Back |
| `A` + `Q`, `D` + `Q` | Left, right. A diagonal such as `W` + `A` counts as sideways |

On touch there is an on-screen `DASH` button next to `PUNCH`; the thumbstick picks the direction. There is no gamepad binding yet.
Directions are relative to the camera.

## How it works
1. The client (`DashInput`) picks the direction, moves its own character at once, and fires
   `ReplicatedStorage.Remotes.Dash` with `"Forward"`, `"Back"`, `"Left"` or `"Right"`.
2. The server (`DashServer`) checks that the player is alive, not stunned, not knocked down, and off cooldown.
   It sets the `Dashing` attribute and, for a forward dash, decides the hit.

Details:
- **Steering:** during every dash the character faces where the camera looks, and turning the camera bends the path
  by up to `TurnRate` degrees per second.
- **Forward punch:** from `ForwardHitDelay` until `Duration` + `ForwardHitGrace`, a red box moves with the attacker.
  Everyone in it at the first contact takes `ForwardDamage` and is stunned for `ForwardHitStun`, once. There is no knockback.
  The attacker stops in front of the target. The box is narrow, so the dash can pass beside a target.
- **Punching while dashing:** normal punches work during back and side dashes. A punch pressed during a forward dash is
  kept and thrown when the dash ends, because the forward dash is already a punch. The forward dash is not a step of the punch chain.
- A dash is not slowed by the 50% walk speed of the punch chain.
- Being stunned, knocked down or killed ends the dash. A dash cannot be started while stunned or knocked down,
  so it does not break a combo. It is allowed while `GettingUp` is set.
- The forward punch follows the knockdown rules: no hit on a target that is down, damage without stun while it is getting up.
- A dash can be used in the air. Gravity still applies.

**Known limit:** the client moves its own character. The server controls cooldowns for hits and attributes, but does not
stop a cheating client from moving itself.

## Two techniques the dash is built for
- **Side dash around:** dash left or right close to the target while turning the camera toward it, then punch.
- **Forward dash behind:** aim just beside the target, pass its shoulder, then turn the camera back sharply so the
  punch lands from behind.

## Where things are
| Path | Type | Role |
|---|---|---|
| `ReplicatedStorage.Client.DashInput` | Script (RunContext Client) | Input, movement, animations, touch button |
| `ServerScriptService.Combat.DashServer` | Script | Cooldowns, `Dashing`, forward punch |
| `ReplicatedStorage.Shared.CombatConfig` | ModuleScript | Numbers, under `Dash` |
| `ReplicatedStorage.Inputs.CombatContext.Dash` | InputAction | Bindings `Keyboard` (Q) and `Touch` |
| `ReplicatedStorage.Remotes.Dash` | RemoteEvent | Client to server, one string: the direction |
| `ReplicatedStorage.Animations.Dash` | Folder | `Forward`, `ForwardHit`, `Back`, `Left`, `Right`, with empty ids |
| `StarterGui.CombatGui.DashButton` | TextButton | Touch button |

**Attribute** `Dashing` on a character Model: the direction string while dashing, otherwise not set. Written only by `DashServer`.

## Config (`CombatConfig.Dash`)
The distances, cooldowns and `ForwardDamage` were chosen or approved by the owner. **Every other value is provisional.**

| Key | Value | Meaning |
|---|---|---|
| `Forward` | Distance 35, Duration 0.5, TurnRate 1080 | Studs, seconds, degrees per second |
| `Back` | Distance 25, Duration 0.4, TurnRate 1080 | |
| `Left`, `Right` | Distance 18, Duration 0.3, TurnRate 720 | |
| `MainCooldown` | 5 | Seconds, shared by forward and back, from the start of the dash |
| `SideCooldown` | 2 | Seconds, shared by left and right, from the start of the dash |
| `CooldownGrace` | 0.15 | Seconds the server accepts a dash early, for uneven network delay |
| `ForwardDamage` | 3 | Damage of the forward punch |
| `ForwardHitDelay` | 0.15 | Seconds from the start of the dash before it can hit |
| `ForwardHitStun` | 0.6 | Seconds the target is stunned |
| `ForwardHitGrace` | 0.1 | Seconds the server keeps checking after `Duration` |
| `HitboxSize` | 2, 5, 5 | Width, height and depth in studs |
| `HitboxDistance` | 3.5 | Studs from the attacker's centre to the box centre |

## Adding the animations
1. Make them for **R6** and put each asset id in the `AnimationId` in `ReplicatedStorage.Animations.Dash`. No code change is needed.
2. `Forward`, `Back`, `Left` and `Right` loop while the dash moves and stop when it ends.
3. `ForwardHit` is the punch. It plays once, when the forward dash stops at a target. It does not play on a miss.
4. All play at priority `Action`. An empty id is skipped. Animations do not trigger the hit.

## Using it from other scripts
- Read `character:GetAttribute("Dashing")` to know if and where a character is dashing.
- For attacks that check their box many times, call `Hitbox.ShowAttached(root, offset, size)` once, which returns a function
  that removes the box, and pass `true` as the fourth argument of `Hitbox.GetTargets` to avoid drawing a box every frame.
