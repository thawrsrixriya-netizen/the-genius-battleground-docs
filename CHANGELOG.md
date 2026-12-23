# Changelog (newest first)

Entry format:
- Heading: `## YYYY-MM-DD (place version): short title`
- What changed and why
- Scripts, config keys, remotes and attributes added or changed
- Tested / not tested
- **Impact:** what other developers must know or change, or "none"

---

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
