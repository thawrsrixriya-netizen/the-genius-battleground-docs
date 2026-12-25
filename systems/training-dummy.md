# Training dummies and health

## Purpose
Targets for testing attacks. They stand still, can be knocked around, and reset themselves. There are four kinds:

| Name | Position | `DummyType` | Behaviour |
|---|---|---|---|
| Dummy | In front of the spawn | not set | Never blocks, never fights back |
| Block Dummy | 20 studs to the right of it | `"Block"` | Blocks all the time, never fights back |
| Counter Dummy | 20 studs to the left of it | `"BlockCounter"` | Blocks all the time and punches back once when attacked. The punch knocks the attacker down |
| Attack Dummy | 40 studs to the right of it | `"Attack"` | Punches every player who comes close, at a steady rhythm. Never blocks |

This page also covers `HealthService`, the shared function for dealing damage to dummies and players.

## Behaviour
- R6 body, 100 health, in a row 20 studs in front of the spawn.
- **Blocking** follows the rules in `block.md`: only the front is protected. A hit from behind lands, and the block returns when the stun ends.
- **Counter punch:** `CounterDelay` after being attacked, blocked or not, the Counter Dummy lowers its block, turns to the attacker and throws
  punch 4 of the chain (same wind-up, box, damage and knockdown as for a player: 4 damage, `Punch.KnockdownTime` = 1.5 seconds on the ground).
  If it is stunned or lying down, it answers once it can act again.
  Then it turns back and blocks. Its block is down for about 0.4 seconds.
- **Can the counter be avoided?** After punching its block from the front, no: the attacker is still stunned (`Block.PunchStun`) when the counter
  lands, so a block does not go up in time. After hitting it from behind there is time to block the counter.
- **Attack Dummy:** for practising blocks and counters. It turns to the nearest player within `AttackRange` and punches every `AttackInterval` seconds. Its name turns red `AttackWarning` seconds before the hit.
  It throws punches 1 to 4 with the damage, boxes and effects of a player's. The fourth is in turn the normal one, a slam and an uppercut (thrown from the ground). The slam goes through a block, as always.
  It waits while the player is lying, does not walk, and leaves everyone farther away alone. Stunned, held or lying it cannot punch, and it goes on afterwards from where it stands, until the reset brings it back.
- Overhead display: the name in white, with a thin green health bar under it. No health number is shown.
- **Death:** at 0 health it falls over (`Ragdoll.Apply`, see `player-spawning.md`), then a new dummy appears at the spawn point after 3 seconds.
- **Reset:** after 15 seconds without losing health or being moved, it heals to full and returns to its spawn point.
  Any new hit or movement restarts the 15 seconds. There is no gradual regeneration.
- If it falls into the void, it respawns the same way as after death.
- The server owns its physics (`SetNetworkOwner(nil)`), so apply knockback from the server.
  One exception: the first time a player comes within 15 studs of a dummy, that player gets its physics for 0.2 seconds (`wakeFor` in `DummyServer`).
  Without this, a player who joined after the dummy was spawned sees its first knockdown about a second late: it stands still, then falls. The engine causes the delay; we do not know why.
  A skill used on a dummy from farther away, before ever coming near it, can still show the delay.

## Where things are
| Path | Type | Role |
|---|---|---|
| `ReplicatedStorage.Shared.CombatConfig` | ModuleScript | Shared combat numbers |
| `ServerScriptService.Combat.HealthService` | ModuleScript | `ApplyDamage` |
| `ServerScriptService.Dummy.DummyServer` | Script | Spawns, resets and respawns dummies |
| `ServerScriptService.Dummy.BlockingDummy` | ModuleScript | `BlockingDummy.Run(dummy, counters)`: blocking and the counter punch |
| `ServerScriptService.Dummy.AttackingDummy` | ModuleScript | `AttackingDummy.Run(dummy, label)`: the punches of the Attack Dummy |
| `ServerStorage.Templates.Dummy` | Model (R6) | Template that is cloned; edit it to change the look |
| `ServerStorage.Backups.Dummy_R15` | Model | Old R15 template, unused |
| `ServerStorage.Templates.Dummy.Head.Overhead` | BillboardGui | `NameLabel`, and `Bar` containing `Fill` |
| `Workspace.DummySpawns` | Folder | Each part in it spawns one dummy (`DummySpawn1` to `DummySpawn4`). Its attribute `DummyType` picks the kind |
| `Workspace.Dummies` | Folder | Living dummies, filled at runtime |

There are no RemoteEvents. The only attribute is `DummyType` on the spawn parts.

## Config (`CombatConfig`)
| Key | Value | Meaning |
|---|---|---|
| `MaxHealth` | 100 | Maximum health. Only the dummy reads it now; players still use Roblox's default, which is also 100 |
| `Dummy.RespawnTime` | 3 | Seconds from death to respawn |
| `Dummy.ResetDelay` | 15 | Seconds without a hit or movement before the reset |
| `Dummy.CounterDelay` | 0.2 | Seconds from being attacked until the counter punch starts (provisional) |
| `Dummy.AttackRange` | 7 | Studs from the Attack Dummy within which it punches (provisional) |
| `Dummy.AttackInterval` | 1.5 | Seconds from one of its punches to the next (provisional) |
| `Dummy.AttackWarning` | 0.6 | Seconds its name is red before the hit (provisional) |

`DummyServer` also has two internal constants: `CHECK_INTERVAL` (0.1 s) and `MOVE_TOLERANCE` (0.5 studs).
Because of the check interval, timings can be about 0.1 s late.

## How to use it from other scripts (server only)
```lua
local HealthService = require(game:GetService("ServerScriptService").Combat.HealthService)
local dealt = HealthService.ApplyDamage(characterModel, 0.75)
```
- Works on any Model with a Humanoid. Returns the health actually removed.
- Returns 0 for a dead target, a missing Humanoid, or an amount that is zero, negative, NaN or infinite.
- Amounts are never rounded, so 0.25, 0.5 and 0.75 are exact.
- It uses `Humanoid:TakeDamage`, so a ForceField (such as spawn protection) blocks the damage.
- It does not check blocking: call `Block.Check` first (see `block.md`).
- It does not check who attacks, range or cooldowns. The attack code must do that on the server.

## Adding or moving a dummy
In Edit mode, move a spawn part, or duplicate it inside `Workspace.DummySpawns`. The dummy stands on top of the part
and faces the part's front. Spawn parts are read once, when the server starts.
