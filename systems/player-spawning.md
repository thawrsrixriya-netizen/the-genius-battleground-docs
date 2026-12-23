# Player spawning and ragdoll

## Purpose
Every player plays as R6, whatever body type their own avatar uses. Dead characters fall over instead of standing still.

## How it works
- `Players.CharacterAutoLoads` is **false**. `PlayerSpawner` spawns players itself with
  `Player:LoadCharacterWithAvatarRulesAsync` and `AvatarType = R6`. The player keeps their own clothes and accessories.
- After death, the body goes limp and the player respawns after `Players.RespawnTime` (3 seconds in this place).
- If a character fails to load, the script writes a warning and tries again every 2 seconds.
- The experience's own Avatar Settings are not used for spawning. Changing the avatar type there has no effect.

## Scripts
| Path | Type | Role |
|---|---|---|
| `ServerScriptService.Players.PlayerSpawner` | Script | Spawns and respawns players as R6 |
| `ServerScriptService.Combat.Ragdoll` | ModuleScript | `Ragdoll.Apply(character)` |

There are no RemoteEvents, attributes or `CombatConfig` keys.

## Rules for other scripts
- **Do not call `Player:LoadCharacterAsync()`.** It uses the experience's avatar type, so the player could become R15.
- To react to a new character, use `Player.CharacterAdded` as usual.
- `Ragdoll.Apply(character)` (server only) swaps the R6 `Motor6D` joints, except `RootJoint`, for ball sockets and tips the
  body backwards. It cannot be undone, so use it only on dead characters. It is not suitable for a temporary knockdown.
- R6 part names: `Head`, `Torso`, `Left Arm`, `Right Arm`, `Left Leg`, `Right Leg`, `HumanoidRootPart`.
