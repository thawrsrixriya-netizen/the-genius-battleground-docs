# Punch chain, hitboxes and stun

> In lightning mode punches deal 30% more damage, and one incoming punch is dodged. See `lightning-mode.md`.

## Purpose
The normal attack: four punches in a row. The first three hold the target in place, the fourth knocks it
back limp (ragdoll) until it gets up. Thrown in the air, the fourth is a **slam** instead, and while punch and jump are both held it is an **uppercut**: see below. The attacker walks at 50% speed while punching.
Punches 1 to 4 look like swipes of the right hand with ragged lightning that hints at claw marks, moved by a client script (`visual-effects.md`). There are no uploaded animations yet. Each hitbox is drawn as a see-through red box so timing and reach can be checked.

## How it works
1. **Input:** left mouse button, or the on-screen `PUNCH` button (shown only while `PreferredInput` is `Touch`).
   There is no gamepad binding yet. The client only fires `ReplicatedStorage.Remotes.Punch` with two booleans: is the player in the air, and are punch and jump both held.
   While the button is held, it fires again every `HoldRepeat` seconds, so **holding works like clicking fast**: the chain runs on.
   **The player cannot jump while the button is held.** `PunchInput` turns the Humanoid's `Jumping` state off for that time. The server ignores presses that come too early, as always.
2. **Server:** `PunchServer` decides whether the punch is allowed and which punch of the chain it is. The client never
   sends a target, position or damage.
3. After `HitDelay` (an uppercut: `Uppercut.HitDelay`), the server checks one box in front of the attacker, once. Every living character inside is hit one time.
4. Each hit deals damage through `HealthService.ApplyDamage`, then stuns the target.
   Punch 4 also pushes the target away and makes it limp for `KnockdownTime`. It is stunned for that whole time, then stands up.
5. If no damage was dealt (for example, a ForceField), there is no stun and no knockback.

Details:
- A punch into the front of a blocker (except a slam) does nothing to it and stuns the attacker. A blocking player cannot punch. See `block.md`.
- A missed punch still counts as a step of the chain.
- After a Volt Rush that stunned someone, or a Storm Field that caught someone, the next punch is punch 1 and `FinisherRest` does not apply (attribute `RestartPunchChain`, `skills.md`).
- A press up to `BufferTime` too early is kept and used as soon as the next punch is allowed. Earlier presses are ignored.
- Being stunned or dying during `HitDelay` cancels the punch. This also holds for the longer `Uppercut.HitDelay`.
- The attacker walks at `WalkSpeedMultiplier` of normal speed for `SlowTime` after the start of each punch, hit or miss.
  Jumping is only stopped while the punch button is held.
- **While down:** a target lying limp cannot be hit by punches 1 to 3, a normal punch 4 or an uppercut. A slam does hit it.
- **While getting up:** for `GetUpTime` after standing up, a hit deals its damage but does not stun or knock back.
  This includes a normal punch 4 and the uppercut, but not the slam, which has its full effect. The target can already walk, jump and punch back.
- During or just after a dash the box follows the attacker for a short time instead of being checked once. See `dash.md`.
- A press during a forward dash is kept and used when that dash ends with a hit. See `dash.md`.
- Walls do not block a hit: there is no line-of-sight check.

## Which punch 4 comes out
| When punch 4 starts | Result |
|---|---|
| Punch held for at least `Uppercut.HoldTime`, and jump held | Uppercut |
| Otherwise, pressed (or still held) in the air. Jumping needs the punch button released first | Slam |
| Otherwise | Normal punch 4: launches the target away |

The newest press before punch 4 decides, so a button released up to about 0.2 seconds earlier can still count as held.

**Looks of the normal punch 4:** a downward swipe with much stronger lightning than punches 1 to 3. Rocks and dust scatter where the target lands. See `visual-effects.md`.

## Slam (punches 1 to 3, release, jump, punch)
Punch 4 thrown while the attacker is in the air drives the target into the ground where it stands, instead of launching it.
It lies there for `Slam.KnockdownTime` (2 seconds, against 1.5 after a normal punch 4). Only another slam or the Shock Grab can hit it meanwhile.
- **When:** the attacker must be in the air (jumping or falling) when the button is pressed. Punches 1 to 3 in the air stay normal punches.
  If the press comes too early and waits for the chain, a second press after jumping also makes it a slam.
- **Server check:** the client's boolean is not enough. The server must also see the attacker off the ground, or more than 0.5 studs higher
  than at the press, at some moment between the press and the hit. Otherwise the punch is a normal punch 4.
- **Hitbox:** taller and lower than a punch, because the attacker can be 7 studs up. It reaches from 2.5 studs above to 9.5 studs below
  the attacker's centre, so it also hits targets standing lower.
- **Hits targets on the ground** (`Slam.HitsDown`, owner's rule): a target that is lying or getting up takes the full damage, and its
  `Slam.KnockdownTime` starts again from this hit. This holds whatever knocked it down, so it also hits a target in the air after an uppercut
  or a throw, and one that has just used the escape dash. A target held by a skill (`Grabbed`) still cannot be hit, except by the user of the Storm Field it floats in: then every punch deals only its damage (`skills.md`).
- `HitDelay` and `FinisherRest` are as in punch 4.
- **Repeating it:** there is no limit.
  - One attacker: missed punches count as steps, so the next slam can land about 2.7 seconds after the last one. The target stands up after 2,
    so it has about 0.7 seconds in which it can move, dash or punch. Blocking does not help against the slam.
  - Two or more attackers taking turns can keep a target down until it dies. Its only way out is the escape dash (30 seconds of cooldown).
- **Goes through a block** (`Slam.IgnoresBlock`): a blocker is hit as if it did not block, and the attacker is not stunned.
  Punches 1 to 3 are still stopped by a block and stun the attacker.
- **Escape dash:** works against a slam as against any knockdown, if it is off cooldown. See `dash.md`.
- The Counter Dummy never slams.
- **Looks:** the attacker tips over sideways, rolls once around its own long axis while the right arm comes down, and lands on the right hand, with lightning that follows the hand during the attack and a few small rocks where it lands. This goes on after the hit and does not lock the player. Rocks, pebbles and dust scatter where the target reaches the ground. See `visual-effects.md`.

## Uppercut (hold punch and jump)
Punch 4 while both buttons are held throws the target about 12 studs straight up. It lands after about 0.75 seconds.
- **Down time:** `Uppercut.KnockdownTime` (2.2 seconds) counts from the hit, flight included. The target cannot be punched meanwhile, not even in the air. A Volt Rush can hit it in the air (`skills.md`).
- **Targets on the ground cannot be picked up:** a lying target is not hit at all, and one that is getting up takes the damage only.
- **Holding from punch 1 works:** the attacker stays on the ground, because holding punch stops jumping. If jump was pressed first, the attacker
  finishes that jump. The hitbox is tall, so the uppercut also hits from the air.
- **A block stops it** and stuns the attacker, as with a normal punch 4. `Uppercut.IgnoresBlock` changes that.
- **Input:** the client decides whether both are held. Jump is read from `Humanoid.Jump`, which the default controls keep true while jump is
  held, even while jumping is turned off. It flickers at take-off and landing, so `PunchInput` ignores gaps of up to 0.1 seconds. The server cannot check it; it only selects the move.
- **Escape dash:** works against it, also in mid-air, if it is off cooldown. See `dash.md`.
- **Looks:** the attacker dips, turns once around the upright axis and swipes up with the right hand, followed by lightning. Rocks and dust scatter where the target falls back to the ground. See `visual-effects.md`.

## Where things are
| Path | Type | Role |
|---|---|---|
| `ReplicatedStorage.Shared.CombatConfig` | ModuleScript | All numbers, under `Punch` and `HitboxDebug` |
| `ReplicatedStorage.Client.PunchInput` | Script (RunContext Client) | Sends presses, shows the touch button |
| `ReplicatedStorage.Inputs.CombatContext.Punch` | InputAction | Bindings `Mouse` and `Touch` |
| `ReplicatedStorage.Remotes.Punch` | RemoteEvent | Client to server, two booleans: is the player in the air, are punch and jump both held |
| `ReplicatedStorage.Remotes.PunchSwipe` | RemoteEvent | Server to all clients: attacker character and punch 1 to 4. Starts the swipe, looks only (`visual-effects.md`) |
| `ReplicatedStorage.Remotes.SlamSwipe` | RemoteEvent | Server to all clients: attacker character. Starts the motion and lightning of the slam, looks only (`visual-effects.md`) |
| `ReplicatedStorage.Remotes.UppercutSwipe` | RemoteEvent | Server to all clients: attacker character. Starts the motion and lightning of the uppercut, looks only (`visual-effects.md`) |
| `ReplicatedStorage.Animations.Punch` | Folder | `Punch1` to `Punch4`, `Slam` and `Uppercut`, Animation objects with empty ids |
| `StarterGui.CombatGui.PunchButton` | TextButton | Touch button |
| `ServerScriptService.Combat.PunchServer` | Script | Chain, timing, hit check |
| `ServerScriptService.Combat.PunchHit` | ModuleScript | `PunchHit.Apply` (block check, damage, stun, knockback) and `PunchHit.PlayAnimation`. Shared with the counter dummy |
| `ServerScriptService.Combat.Hitbox` | ModuleScript | `Hitbox.GetTargets` |
| `ServerScriptService.Combat.Stun` | ModuleScript | `Stun.Apply`, `Stun.Clear`, `Stun.IsStunned` |
| `ServerScriptService.Combat.Knockback` | ModuleScript | `Knockback.Launch`, used by punch 4 and the forward dash. `Knockback.Slam`, used by the slam. `Knockback.Uppercut`, used by the uppercut. `Knockback.Recover`, used by the escape dash |
| `ServerScriptService.Combat.MoveSpeed` | ModuleScript | `MoveSpeed.Set`, the only place that changes `WalkSpeed` |
| `ServerScriptService.Combat.Ragdoll` | ModuleScript | `Ragdoll.Knockdown`, see `player-spawning.md` |

**Attributes** on a character Model. Each is `true` while active and otherwise not set. Clients may read them.
| Attribute | Active | Written only by |
|---|---|---|
| `Stunned` | While stunned | `Stun` |
| `KnockedDown` | While lying limp | `Ragdoll` |
| `Uppercut` | From an uppercut's hit until the target gets up | `Knockback` |
| `GettingUp` | For `GetUpTime` after standing up | `Ragdoll` |
| `Punching` | From the start of a punch until its hit check is over | `PunchServer` |

## Config (`CombatConfig`)
`Punch.Damage`, `Punch.WalkSpeedMultiplier`, `Punch.Slam.KnockdownTime`, `Punch.Slam.IgnoresBlock`, `Punch.Slam.HitsDown` and `Punch.Uppercut.KnockdownTime` were chosen by the owner. **Every other value is provisional** and may change after playtesting.

| Key | Value | Meaning |
|---|---|---|
| `Punch.Damage` | 3, 3, 4, 4 | Damage of punches 1 to 4 (14 in total) |
| `Punch.Interval` | 0.4 | Seconds from the start of one punch to the next |
| `Punch.HitDelay` | 0.15 | Seconds from the start of a punch to its hitbox |
| `Punch.HitStun` | 0.6 | Seconds the target is stunned after punches 1 to 3 |
| `Punch.FinisherRest` | 1.5 | Seconds from the start of punch 4 (also a slam or uppercut, hit or miss) to the next punch 1 |
| `Punch.ChainReset` | 1.5 | Seconds since the last punch started after which the chain restarts at punch 1 |
| `Punch.BufferTime` | 0.2 | How early, in seconds, a press is still accepted |
| `Punch.HoldRepeat` | 0.1 | Seconds between the presses the client sends while the button is held |
| `Punch.WalkSpeedMultiplier` | 0.5 | The attacker's walk speed while punching (0.5 = 50%) |
| `Punch.SlowTime` | 0.5 | Seconds the attacker stays slowed after the start of each punch |
| `Punch.HitboxSize` | 5, 5, 5 | Width, height and depth in studs |
| `Punch.HitboxDistance` | 3.5 | Studs from the attacker's centre to the box centre (reaches 1 to 6 studs ahead) |
| `Punch.KnockbackSpeed` | 25 | Studs per second away from the attacker |
| `Punch.KnockbackLift` | 10 | Studs per second upwards |
| `Punch.KnockbackTime` | 0.2 | Seconds the push lasts. The target lands about 15 studs away |
| `Punch.KnockbackSpin` | 2.5 | Radians per second, tips the target over during the push |
| `Punch.KnockdownTime` | 1.5 | Seconds from the hit until the target stands up. It is stunned for the same time, and only a slam or the Shock Grab can hit it |
| `Punch.GetUpTime` | 0.5 | Seconds after standing up in which hits deal damage but do not stun or knock back. The slam ignores this |
| `Punch.Slam.Damage` | 4 | Damage of the slam, instead of the last entry of `Punch.Damage` |
| `Punch.Slam.KnockdownTime` | 2 | Seconds from the hit until the target stands up |
| `Punch.Slam.IgnoresBlock` | true | `false` lets a block stop the slam like any other punch |
| `Punch.Slam.HitsDown` | true | `false` makes the slam miss lying targets and only damage those getting up, like any other punch |
| `Punch.Slam.HitboxSize` | 5, 12, 5 | Width, height and depth in studs |
| `Punch.Slam.HitboxDrop` | 3.5 | Studs the box centre is below the attacker's centre. `HitboxDistance` applies too |
| `Punch.Slam.DownSpeed` | 30 | Studs per second downwards |
| `Punch.Slam.PushSpeed` | 5 | Studs per second away from the attacker. The target lands 1 to 2 studs away |
| `Punch.Slam.PushTime` | 0.15 | Seconds the push lasts |
| `Punch.Slam.Spin` | 10 | Radians per second, lays the target flat during the push |
| `Punch.Uppercut.HitDelay` | 0.35 | Seconds from the start of an uppercut to its hitbox, instead of `Punch.HitDelay`. The motion has its own times, see `visual-effects.md` |
| `Punch.Uppercut.HoldTime` | 0.25 | Seconds the punch button must be held to count as held. Keeps a click in the air a slam |
| `Punch.Uppercut.Damage` | 4 | Damage of the uppercut, instead of the last entry of `Punch.Damage` |
| `Punch.Uppercut.KnockdownTime` | 2.2 | Seconds from the hit until the target stands up, flight included |
| `Punch.Uppercut.IgnoresBlock` | false | `true` lets it go through a block like the slam |
| `Punch.Uppercut.HitboxSize` | 5, 12, 5 | Width, height and depth in studs. |
| `Punch.Uppercut.HitboxDrop` | 3.5 | Studs the box centre is below the attacker's centre. `HitboxDistance` applies too |
| `Punch.Uppercut.UpSpeed` | 45 | Studs per second upwards |
| `Punch.Uppercut.PushSpeed` | 4 | Studs per second away from the attacker. The target lands about 2 to 7 studs away |
| `Punch.Uppercut.PushTime` | 0.15 | Seconds the push lasts |
| `Punch.Uppercut.Spin` | 2.5 | Radians per second, tips the target over during the push |
| `HitboxDebug.Visible` | true | **Set to `false` to hide every red box.** Hits still work |
| `HitboxDebug.ShowTime` | 0.15 | Seconds each red box stays visible |

Real timings can be a frame or two later than these values. Changes apply the next time Play starts.
Keep `HitStun` longer than `Interval`, or the target can escape between punches.
`Interval` + `Uppercut.HitDelay` - `HitDelay` is the time from punch 3 to the uppercut: 0.6 seconds, the same as `HitStun`. So the stun can end just before the uppercut hits, and the target can then block. A shorter `Uppercut.HitDelay` or a longer stun after punch 3 closes the gap (not decided yet).
Keep `FinisherRest` below about 1.65. Above that, punch 3 of the next chain lands after `GetUpTime` is over, so it stuns a slammed target
and the next slam becomes certain. A longer rest would then make repeated slams stronger.
Keep `SlowTime` longer than `Interval`, or the attacker speeds up briefly between punches.

## Adding the animations
1. Make them for **R6**. The moment of contact should be 0.15 seconds in (`HitDelay`), for the uppercut 0.35 (`Uppercut.HitDelay`).
   Punches 1 to 3 should read well within 0.4 seconds, because the next punch can start then.
2. Put each asset id in the `AnimationId` of `ReplicatedStorage.Animations.Punch.Punch1` to `Punch4`, `Slam` and `Uppercut`.
   The experience must have permission to use the animation asset, otherwise it will not play.
3. No code change is needed. An id in `Punch1` to `Punch4`, `Slam` or `Uppercut` switches off the scripted motion of that punch; the lightning stays. The server plays them at priority `Action`, not looped. An empty id is skipped.

The animation does not trigger the hit. If the contact moment differs, change `HitDelay`.

## Using hitboxes and stun from other scripts (server only)
```lua
local Combat = game:GetService("ServerScriptService").Combat
local Block = require(Combat.Block)
local EscapeCooldown = require(Combat.EscapeCooldown)
local Hitbox = require(Combat.Hitbox)
local HealthService = require(Combat.HealthService)
local Ragdoll = require(Combat.Ragdoll)
local Stun = require(Combat.Stun)

if Stun.IsStunned(character) or Block.IsBlocking(character) then return end
for _, target in Hitbox.GetTargets(character, boxCFrame, Vector3.new(5, 5, 5)) do
	if Block.Check(target, character, character:GetPivot().Position) then
		Stun.Apply(character, 0.5)
		continue
	end
	local dealt = HealthService.ApplyDamage(target, 0.75)
	if dealt > 0 then
		EscapeCooldown.CountHit(target, character) -- see dash.md
	end
	if dealt > 0 and not Ragdoll.IsGettingUp(target) then
		Stun.Apply(target, 0.6)
	end
end
```
- Characters with the attribute `Grabbed` (held by a skill) are never returned, except to the user of a Storm Field they float in, and `includeDown = true` as the fifth argument also returns lying ones. See `skills.md`.
- `Hitbox.GetTargets(attacker, cframe, size)` returns each living character in the box once, never the attacker
  and never a character that is knocked down, unless `includeDown` is `true`. `Hitbox.Follow` takes `includeDown` as its last argument.
  It also draws the red box, unless the optional fourth argument is `true`. For attacks that check many times, see `dash.md`.
- `Knockback.Launch(target, direction)` stuns the target, makes it limp and pushes it away, with the `Punch.Knock...` values.
  `direction` is a horizontal unit vector. Check `Ragdoll.IsGettingUp(target)` first.
- `Knockback.Slam(target, direction)` is the same but slams the target down on the spot, with the `Punch.Slam` values.
  It also works on a target that is lying or getting up.
- `Knockback.Uppercut(target, direction)` throws the target up, with the `Punch.Uppercut` values.
- `Knockback.Throw(...)` throws with any velocity, for skills. See `skills.md`.
- `Stun`, `Ragdoll.Knockdown` and `Knockback` do nothing to a character with the attribute `SuperArmor`.
- `Knockback.Recover(target, isUnprotected)` ends a launch early: no more push or stun, and the target stands up. With `isUnprotected = true` it gets no `GettingUp` protection.
- `MoveSpeed.Set(humanoid, "MyEffect", 0.5)` slows a character, and `MoveSpeed.Set(humanoid, "MyEffect", nil)` ends it.
  Several slowdowns multiply together. Values above 1 speed a character up, but do not count while any slowdown is active.
  `"Punch"`, `"Block"`, `"Skill"`, `"Stun"` and `"Run"` are already used as names. **Do not write `WalkSpeed` directly.**
- `Stun.Apply(character, seconds)` sets walk speed and jump to 0, then restores the values from before the stun.
  A new stun can extend a running one but never shorten it. Do not change jump values on a stunned character,
  because the change is lost when the stun ends.
- `Stun.Clear(character)` ends a running stun at once.
