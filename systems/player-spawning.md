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
| `ServerScriptService.Combat.Ragdoll` | ModuleScript | `Ragdoll.Apply(character)`, `Ragdoll.Knockdown(character, seconds)` |

There are no RemoteEvents, attributes or `CombatConfig` keys.

## Rules for other scripts
- **Do not call `Player:LoadCharacterAsync()`.** It uses the experience's avatar type, so the player could become R15.
- To react to a new character, use `Player.CharacterAdded` as usual.
- `Ragdoll.Apply(character)` (server only) swaps the R6 `Motor6D` joints, except `RootJoint`, for ball sockets and tips the
  body backwards. It cannot be undone, so use it only on dead characters. 
- `Ragdoll.Knockdown(character, seconds)` (server only) makes a living R6 character limp, then stands it up again.
  - It does not push the body or stop attacks. For a full knockback use `Knockback.Launch` (see `punch-chain.md`). Otherwise push it yourself and call
    `Stun.Apply` for the same time. Without a push the body may stay upright.
  - `Ragdoll.GetUp(character)` ends a running knockdown early. `GettingUp` follows as usual.
  - A new knockdown can extend a running one but never shorten it. If the character dies while down, it stays limp.
  - `Ragdoll.IsDown(character)` and `Ragdoll.IsGettingUp(character)` tell which phase it is in. See `punch-chain.md`.
  - While limp, `Humanoid.PlatformStand` is `true` and the arms and legs contain invisible `RagdollCollider` parts.
- R6 part names: `Head`, `Torso`, `Left Arm`, `Right Arm`, `Left Leg`, `Right Leg`, `HumanoidRootPart`.
