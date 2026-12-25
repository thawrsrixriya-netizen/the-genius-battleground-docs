# Block

The stance of the Volt Counter is not a block: attacks call `Counter.Check` before `Block.Check` (`skills.md`).

## Purpose
Holding the block stops every attack from the front, except the slam, and stuns the attacker, so the blocker can hit back.
It does not cover the back, so getting behind the opponent with a dash beats it.
There is no limit on how long a player can block and no guard break. There is no animation yet.

## Controls
Hold `F`, or the on-screen `BLOCK` button (shown only while `PreferredInput` is `Touch`). Release it to stop. There is no gamepad binding yet.

## How it works
1. The client (`BlockInput`) fires `ReplicatedStorage.Remotes.Block` with `true` when the button goes down and `false` when it goes up.
2. The server (`BlockServer` and the `Block` module) raises the block and sets the `Blocking` attribute.
3. Every attack asks `Block.Check` for each target. When it returns `true` (and the attack is not a slam), that target takes no damage, stun or knockback, and the attacker is stunned.

| Attack into a block | Result |
|---|---|
| Slam (punch 4 in the air, `punch-chain.md`) | Not blocked: full damage and knockdown, and the attacker is not stunned |
| Uppercut (punch 4 with punch and jump held, `punch-chain.md`) | Blocked like a normal punch, and the attacker is stunned |
| Normal punch, all four | Attacker stunned for `Block.PunchStun`. The punch still counts as a step of the chain |
| Forward dash | Counts as a missed dash: the dash ends and the attacker is stunned for `Dash.ForwardMissStun` |
| Volt Rush (skill, `skills.md`) | The dash stops in front of the blocker. The attacker is stunned for `Skills.VoltRush.BlockedStun` |
| Storm Field (skill, `skills.md`) | The blocker is not pulled, neither at the start nor when near the field later. The attacker is stunned for `Skills.StormField.BlockedStun` only if nobody is caught |
| Shock Grab (skill, `skills.md`) | The blocker is not pulled. The attacker is stunned for `Skills.ShockGrab.BlockedStun` only if nobody else is held |

Details:
- **Lightning mode** (`lightning-mode.md`) widens `FrontAngle` by 30%, to 234 degrees.
- **Front:** the attacker must be inside `FrontAngle` degrees, centred on where the blocker's body faces. The body turns with
  walking as usual; blocking does not turn it to the camera, but shift lock does (`movement.md`). Hits from behind land normally, and their stun drops the block.
- **While blocking** the player walks at `WalkSpeedMultiplier` and cannot punch or dash. The button must be released first.
  Jumping is not affected.
- The block is down while the character is stunned, knocked down, dashing, or in the wind-up of its own punch. If the button is still held
  afterwards, the block comes back by itself, also after a respawn. Blocking is allowed while `GettingUp` is set.
- An attack that hits several targets still hits those that are not blocking, but one block is enough to stun the attacker.
- A see-through blue shield shows who is blocking, because there is no animation yet.

## Where things are
| Path | Type | Role |
|---|---|---|
| `ReplicatedStorage.Client.BlockInput` | Script (RunContext Client) | Sends the button state, shows the touch button |
| `ServerScriptService.Combat.BlockServer` | Script | Receives the button state of players |
| `ServerScriptService.Combat.Block` | ModuleScript | The block itself, see below |
| `ReplicatedStorage.Shared.CombatConfig` | ModuleScript | Numbers, under `Block` |
| `ReplicatedStorage.Inputs.CombatContext.Block` | InputAction | Bindings `Keyboard` (F) and `Touch` |
| `ReplicatedStorage.Remotes.Block` | RemoteEvent | Client to server, one boolean: is the button held |
| `ReplicatedStorage.Animations.Block.Hold` | Animation | Empty id |
| `StarterGui.CombatGui.BlockButton` | TextButton | Touch button |

**Attribute** `Blocking` on a character Model: `true` while the block is up, otherwise not set. Written only by `Block`.

## Config (`CombatConfig.Block`)
**Every value is provisional.**

| Key | Value | Meaning |
|---|---|---|
| `FrontAngle` | 180 | Degrees in front of the blocker that are protected |
| `WalkSpeedMultiplier` | 0.5 | The blocker's walk speed (0.5 = 50%) |
| `PunchStun` | 0.5 | Seconds an attacker is stunned after punching a block |
| `ShowShield` | true | `false` hides the blue shield |

## Adding the animation
Make a looping pose for **R6** and put its asset id in the `AnimationId` of `ReplicatedStorage.Animations.Block.Hold`. No code change is needed.
It plays at priority `Action` while the block is up. An empty id is skipped. Then set `ShowShield` to `false`.

## Using it from other scripts (server only)
Every new attack must do this for each target, before damage:
```lua
local Block = require(game:GetService("ServerScriptService").Combat.Block)
if Block.Check(target, attacker, attackerPosition) then
	Stun.Apply(attacker, 0.5) -- blocked: no damage, stun or knockback for the target
	continue
end
```
- A punch-like attack must then also ask `LightningMode.TryDodge` (`lightning-mode.md`). Skills must not.
- `Block.Check` takes the target Model, the attacker Model and the attacker's position (Vector3). It works for players and dummies.
  Call it once per target and hit, because it also fires `Block.Attacked`.
- `Block.IsBlocking(character)` tells whether the block is up. Do not start an attack while it is.
- `Block.Hold(character)` and `Block.Release(character)` raise and lower the block of any character.
- `Block.Attacked` is an event `(target, attacker)` for every checked hit, blocked or not.
- For an attack with a wind-up, set the attribute `Punching` on the attacker during it, so that a block cannot go up at the same time.
