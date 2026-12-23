# Training dummy and health

## Purpose
A target for testing attacks. It stands still, never fights back, can be knocked around, and resets itself.
This page also covers `HealthService`, the shared function for dealing damage to dummies and players.

## Behaviour
- R6 body, 100 health, one dummy 20 studs in front of the spawn, facing it.
- Overhead display: the name "Dummy" in white, with a thin green health bar under it. No health number is shown.
- **Death:** at 0 health it falls over (`Ragdoll.Apply`, see `player-spawning.md`), then a new dummy appears at the spawn point after 3 seconds.
- **Reset:** after 15 seconds without losing health or being moved, it heals to full and returns to its spawn point.
  Any new hit or movement restarts the 15 seconds. There is no gradual regeneration.
- If it falls into the void, it respawns the same way as after death.
- The server owns its physics (`SetNetworkOwner(nil)`), so apply knockback from the server.

## Where things are
| Path | Type | Role |
|---|---|---|
| `ReplicatedStorage.Shared.CombatConfig` | ModuleScript | Shared combat numbers |
| `ServerScriptService.Combat.HealthService` | ModuleScript | `ApplyDamage` |
| `ServerScriptService.Dummy.DummyServer` | Script | Spawns, resets and respawns dummies |
| `ServerStorage.Templates.Dummy` | Model (R6) | Template that is cloned; edit it to change the look |
| `ServerStorage.Backups.Dummy_R15` | Model | Old R15 template, unused |
| `ServerStorage.Templates.Dummy.Head.Overhead` | BillboardGui | `NameLabel`, and `Bar` containing `Fill` |
| `Workspace.DummySpawns` | Folder | Each part in it spawns one dummy (now: `DummySpawn1`) |
| `Workspace.Dummies` | Folder | Living dummies, filled at runtime |

There are no RemoteEvents and no attributes.

## Config (`CombatConfig`)
| Key | Value | Meaning |
|---|---|---|
| `MaxHealth` | 100 | Maximum health. Only the dummy reads it now; players still use Roblox's default, which is also 100 |
| `Dummy.RespawnTime` | 3 | Seconds from death to respawn |
| `Dummy.ResetDelay` | 15 | Seconds without a hit or movement before the reset |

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
- It does not check who attacks, range or cooldowns. The attack code must do that on the server.

## Adding or moving a dummy
In Edit mode, move `DummySpawn1`, or duplicate it inside `Workspace.DummySpawns`. The dummy stands on top of the part
and faces the part's front. Spawn parts are read once, when the server starts.
