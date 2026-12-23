# Changelog (newest first)

Entry format:
- Heading: `## YYYY-MM-DD (place version): short title`
- What changed and why
- Scripts, config keys, remotes and attributes added or changed
- Tested / not tested
- **Impact:** what other developers must know or change, or "none"

---

## 2026-12-23 (place version 7): Switched players and the dummy from R15 to R6
- The owner chose R6 for all characters. The training dummy is now an R6 model, and every player spawns as R6 regardless of
  their own avatar. The dummy's health, timings, health bar and position are unchanged.
- R6 bodies stay standing when they die in this place, so a ragdoll was added. It is used by the dummy and by players.
- **Scripts added:** `ServerScriptService.Players.PlayerSpawner`, `ServerScriptService.Combat.Ragdoll`.
- **Scripts changed:** `ServerScriptService.Dummy.DummyServer` (R6 standing height, ragdoll on death).
- **Instances and properties:** `ServerStorage.Templates.Dummy` replaced; the old one is `ServerStorage.Backups.Dummy_R15`.
  `Players.CharacterAutoLoads` is now `false`.
- **Config keys, remotes and attributes:** none.
- **Tested in Play mode (one player):** players spawn as R6, and again after death and after falling into the void; decimal
  damage on the dummy and on a player; ragdoll on both; dummy respawn, void respawn and 15-second reset.
- **Not tested:** several players at once, a live (published) server, the retry when a character fails to load.
- **Impact:** make all animations for R6. Do not call `Player:LoadCharacterAsync()`; see `systems/player-spawning.md`.

## 2026-12-23 (place version 6): Training dummy and decimal damage
- Added one R15 training dummy in front of the spawn, as the first target for testing attacks. It has 100 health, a name
  and green health bar overhead, falls over at 0 health and respawns after 3 seconds. After 15 seconds without being hit
  or moved it heals to full and returns to its spawn point.
- Added a shared damage function that keeps decimals such as 0.25, 0.5 and 0.75.
- Corrected the game's name in the README to "The Genius Battlegrounds" (with an s). The repository name is unchanged.
- **Scripts added:** `ReplicatedStorage.Shared.CombatConfig`, `ServerScriptService.Combat.HealthService`,
  `ServerScriptService.Dummy.DummyServer`.
- **Instances added:** `ServerStorage.Templates.Dummy`, `Workspace.DummySpawns.DummySpawn1`, `Workspace.Dummies`.
- **Config keys added:** `MaxHealth`, `Dummy.RespawnTime`, `Dummy.ResetDelay`. **Remotes and attributes:** none.
- **Tested in Play mode (one player):** damage of 0.25, 0.5, 0.75 and 1.25, rejected invalid amounts, health bar, death and
  respawn, falling into the void, being pushed away, and the 15-second reset.
- **Not tested:** several players at once, real attacks (none exist yet), damage to players, more than one dummy.
- **Impact:** deal all damage through `HealthService.ApplyDamage` and put shared combat numbers in `CombatConfig`.
  See `systems/training-dummy.md`.

## 2026-12-23: Documentation repository created
- Added the README, working rules, changelog and change-report template. No game changes yet.
- **Impact:** none.
