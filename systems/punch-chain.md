# Punch chain, hitboxes and stun

## Purpose
The normal attack: four punches in a row. The first three hold the target in place, the fourth knocks it back.
There are no animations yet. Each hitbox is drawn as a see-through red box so timing and reach can be checked.

## How it works
1. **Input:** left mouse button, or the on-screen `PUNCH` button (shown only while `PreferredInput` is `Touch`).
   There is no gamepad binding yet. The client only fires `ReplicatedStorage.Remotes.Punch`, with no arguments.
2. **Server:** `PunchServer` decides whether the punch is allowed and which punch of the chain it is. The client never
   sends a target, position or damage.
3. After `HitDelay`, the server checks one box in front of the attacker, once. Every living character inside is hit one time.
4. Each hit deals damage through `HealthService.ApplyDamage`, then stuns the target. Punch 4 also knocks it back.
5. If no damage was dealt (for example, a ForceField), there is no stun and no knockback.

Details:
- A missed punch still counts as a step of the chain.
- A press up to `BufferTime` too early is kept and used as soon as the next punch is allowed. Earlier presses are ignored.
- Being stunned or dying during `HitDelay` cancels the punch.
- The attacker can move freely while punching.
- Walls do not block a hit: there is no line-of-sight check.

## Where things are
| Path | Type | Role |
|---|---|---|
| `ReplicatedStorage.Shared.CombatConfig` | ModuleScript | All numbers, under `Punch` and `HitboxDebug` |
| `ReplicatedStorage.Client.PunchInput` | Script (RunContext Client) | Sends presses, shows the touch button |
| `ReplicatedStorage.Inputs.CombatContext.Punch` | InputAction | Bindings `Mouse` and `Touch` |
| `ReplicatedStorage.Remotes.Punch` | RemoteEvent | Client to server, no arguments |
| `ReplicatedStorage.Animations.Punch` | Folder | `Punch1` to `Punch4`, Animation objects with empty ids |
| `StarterGui.CombatGui.PunchButton` | TextButton | Touch button |
| `ServerScriptService.Combat.PunchServer` | Script | Chain, timing, damage, knockback |
| `ServerScriptService.Combat.Hitbox` | ModuleScript | `Hitbox.GetTargets` |
| `ServerScriptService.Combat.Stun` | ModuleScript | `Stun.Apply`, `Stun.IsStunned` |

**Attribute:** `Stunned` = `true` on a character Model while it is stunned, otherwise not set. Only `Stun` may write it.

## Config (`CombatConfig`)
`Punch.Damage` was chosen by the owner. **Every other value is provisional** and may change after playtesting.

| Key | Value | Meaning |
|---|---|---|
| `Punch.Damage` | 3, 3, 4, 4 | Damage of punches 1 to 4 (14 in total) |
| `Punch.Interval` | 0.4 | Seconds from the start of one punch to the next |
| `Punch.HitDelay` | 0.15 | Seconds from the start of a punch to its hitbox |
| `Punch.HitStun` | 0.6 | Seconds the target is stunned after each hit |
| `Punch.FinisherRest` | 1.2 | Seconds from the start of punch 4 to the next punch 1 |
| `Punch.ChainReset` | 1.5 | Seconds since the last punch started after which the chain restarts at punch 1 |
| `Punch.BufferTime` | 0.2 | How early, in seconds, a press is still accepted |
| `Punch.HitboxSize` | 5, 5, 5 | Width, height and depth in studs |
| `Punch.HitboxDistance` | 3.5 | Studs from the attacker's centre to the box centre (reaches 1 to 6 studs ahead) |
| `Punch.KnockbackSpeed` | 50 | Studs per second away from the attacker |
| `Punch.KnockbackLift` | 10 | Studs per second upwards |
| `Punch.KnockbackTime` | 0.2 | Seconds the push lasts. The dummy ends up about 17 studs away |
| `HitboxDebug.Visible` | true | **Set to `false` to hide every red box.** Hits still work |
| `HitboxDebug.ShowTime` | 0.15 | Seconds each red box stays visible |

Real timings can be a frame or two later than these values. Changes apply the next time Play starts.
Keep `HitStun` longer than `Interval`, or the target can escape between punches.

## Adding the animations
1. Make them for **R6**. The moment of contact should be 0.15 seconds in (`HitDelay`).
   Punches 1 to 3 should read well within 0.4 seconds, because the next punch can start then.
2. Put each asset id in the `AnimationId` of `ReplicatedStorage.Animations.Punch.Punch1` to `Punch4`.
   The experience must have permission to use the animation asset, otherwise it will not play.
3. No code change is needed. The server plays them at priority `Action`, not looped. An empty id is skipped.

The animation does not trigger the hit. If the contact moment differs, change `HitDelay`.

## Using hitboxes and stun from other scripts (server only)
```lua
local Combat = game:GetService("ServerScriptService").Combat
local Hitbox = require(Combat.Hitbox)
local Stun = require(Combat.Stun)

if Stun.IsStunned(character) then return end
for _, target in Hitbox.GetTargets(character, boxCFrame, Vector3.new(5, 5, 5)) do
	if HealthService.ApplyDamage(target, 0.75) > 0 then
		Stun.Apply(target, 0.6)
	end
end
```
- `Hitbox.GetTargets(attacker, cframe, size)` returns each living character in the box once, never the attacker.
  It also draws the red box.
- `Stun.Apply(character, seconds)` sets walk speed and jump to 0, then restores the values from before the stun.
  A new stun can extend a running one but never shorten it. Do not change `WalkSpeed` or jump values on a stunned
  character, because the change is lost when the stun ends.
