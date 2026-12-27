# Skills

## Purpose
Runs the skills in slots `1` to `4` and `R`. Built so far, all for the first character (Tesla): slot 1, the **Shock Grab**, slot 2, the **Volt Rush**, slot 3, the **Storm Field**, slot 4, the **Volt Counter** (all on this page),
and slot `R`, the **lightning mode** (`lightning-mode.md`).
There is no character selection yet, so **every player has Tesla's skills**. Only the Shock Grab has an animation.

## Controls
`1`, or the on-screen `1` button above `DASH` (shown only while `PreferredInput` is `Touch`). There is no gamepad binding yet.
`2`, or the on-screen `2` button above the `1` button, for the Volt Rush.
`R` turns on the lightning mode.
`3`, or the on-screen `3` button above the `2` button, for the Storm Field.
`4`, or the on-screen `4` button above the `3` button, for the Volt Counter.

## Shock Grab (`ShockGrab`)
"Shock Grab" is a working name, not chosen by the owner.
1. **Wind-up** (`WindUp`): the area is shown in red. It is a square standing on one corner, and that corner is the user, so it widens
   ahead and ends in a point 30 studs away. The direction is where the body faces at the press.
2. **Pull:** everyone in the area at the end of the wind-up is hit, also characters that are knocked down or getting up.
   - The **nearest** one who does not block is held: pulled in front of the user, shocked for `HoldTime`, then thrown behind the user.
     It lies for 2 seconds, counted from the throw.
   - **Everyone else** flies past the user and lands behind. They lie for 1.3 seconds, counted from the pull.

Details:
- **Block:** works against it from the front. A blocker is not pulled and takes no damage, and the next nearest target is held instead.
  If somebody blocked and nobody is held, the user is stunned for `BlockedStun`. If somebody is held, the user is not stunned.
- **The user** cannot move, turn, jump, punch, dash or block from the press until the throw.
  In the air they fall straight down with normal gravity while the skill goes on, and a jump that is still rising ends at once.
  Losing health, being stunned or being knocked down during the wind-up cancels the skill.
- **While holding,** the user still takes damage but cannot be stunned or knocked down (attribute `SuperArmor`). If the user or the
  target dies, the hold ends and the target is free.
- **A held target** stays in front of the user, also while the user falls, so both reach the ground together.
- **The held target** cannot be hit by others (attribute `Grabbed`), cannot act and cannot use the escape dash. After the throw
  the escape dash works as after any knockdown.
- A user who is holding someone cannot be pulled by another Shock Grab, and only takes `OthersDamage` from it.
- **Cooldown:** starts at the press. Missing, being blocked or being interrupted costs the full cooldown. It continues through death.
- A press up to `Skills.BufferTime` before a punch's hit check or a dash is over is kept. While blocking, the button must be released first.
- A ForceField protects from the skill completely.
- Walls do not stop the pull (no line-of-sight check). The others land in front of a wall behind the user.
- The whole grab counts as one hit for the escape dash cooldown.
- Used in lightning mode it deals 50% more damage and ends the mode at the press.

## Volt Rush (`VoltRush`)
"Volt Rush" is a working name, not chosen by the owner. A combo extender: it stuns but does not knock down.
1. **Wind-up** (`WindUp`): the path ahead is shown in red. The direction is where the body faces at the press and does not change.
   While the player holds `S` (also with `A` or `D`, or the thumbstick pulled back) it is backward instead, away from where the camera looks. The user keeps facing the way the camera looks.
2. **Dash:** up to `Distance` along the path. The user is invisible and cannot be hit from the start of the dash until the skill ends. The first enemy in the way is hit, the user passes through it and stops `BehindDistance` behind it, facing it.
   Only one enemy is hit. Without a hit the user travels the whole distance.

**Combo:** 3 punches, `2`, 3 punches, then punch 4 (also as slam or uppercut). A hit that stuns restarts the punch chain, so the next punch is punch 1.
Punches 1 to 3, `2`, punches 1 to 4 deal 30 damage. Press `2` within about 0.25 seconds of punch 3 hitting: the punch stun is 0.6 seconds and the wind-up takes 0.3.
- **After an uppercut:** `2` within about 0.35 seconds of the hit catches the target in the air. It is brought down at once, standing, and is stunned for `HitStun` without get-up protection,
  so 4 more punches can follow. The rest after punch 4 (`Punch.FinisherRest`) does not apply after a Volt Rush that stunned someone.
- **No endless loop for one attacker:** the skill has a 12-second cooldown, does not hit targets lying on the ground and does not stun targets that are getting up, and the combo ends in a knockdown.
  Until that knockdown the target cannot act at all (about 3 seconds), because the escape dash only works while lying. Using `1` instead of the last punch makes it longer. Two attackers were not checked.

Details:
- **Block:** works from the front. The dash stops in front of the blocker, who takes no damage, and the user is stunned for `BlockedStun` after stopping. A blocker hit from behind is hit normally.
- **Targets lying on the ground** are passed without a hit (unlike the Shock Grab). Only a target thrown up by an uppercut, with no ground within `AirHeight` below its centre, can be hit while knocked down. **Targets getting up** take the damage but no stun.
- **Being hit** during the wind-up cancels the skill. During the dash the user cannot be hit.
- **Cooldown:** starts at the press. Missing, being blocked or being interrupted costs all of it.
- **In the air** the user falls while dashing. The hitbox is tall, so it also hits a target on the ground from the top of a jump.
- **Walls** stop the dash, and nobody behind a wall is hit. With less than 2 studs of room behind the target, the user stops in front of it instead.
- **Camera:** after a hit on a forward dash the camera turns in 0.12 seconds to look at the target again, with and without shift lock. Otherwise shift lock would turn the body away from the target.
- A ForceField protects completely: the dash ignores that character. In lightning mode the damage is 9 and the mode ends at the press. The automatic dodge does not work against it.
- **Network delay:** the server works out the dash itself, so the hit does not depend on delay. The user can act again, and be hit again, once the server has seen them arrive, at most 0.5 seconds later. On their own screen they reappear on arrival.

## Storm Field (`StormField`)
"Storm Field" is a working name, not chosen by the owner. Slot 3, key `3`.
1. **Wind-up** (`WindUp`): the area is shown in red. Same shape as the Shock Grab, a square standing on the corner where the user is, about 25% larger: the far corner is 37 studs away.
2. **Pull** (`PullTime`): everyone in the area who does not block is pulled to one place `PullDistance` studs ahead of the user, also characters that are lying or getting up.
3. **Shock** (`ShockTime`): they float there, `FloatHeight` studs above standing, and take `Damage` in `ShockTicks` parts. The place does not move when the user walks away.
4. **Fling:** all of them are thrown outwards in a fan of `FlingAngle` degrees, away from where the user is at that moment, come down about 25 studs away and lie until `KnockdownTime` is over.
   A single target flies straight away from the user. If the user stands right below them, "away" is where the user faces.

Details:
- **The user** cannot move or act during the wind-up and the pull (0.7 seconds). After that the user is free: walking, punching, dashing and other skills all work while the field goes on.
  In the air they fall, as with every skill.
- **Being hit** during the wind-up cancels the skill. During the pull the user takes damage but cannot be stunned or knocked down (`SuperArmor`). After the pull the user can be stunned and knocked down
  as usual, and the field goes on by itself. If the user dies or leaves, everybody is let go at once without a fling.
- **Only the user can hit floating targets.** They count as standing on the ground below, so every punch and skill of the user reaches them. Attacks deal their damage but do not
  stun, move or knock down (punch 4, slam and uppercut included). They stay up until the fling.
  - `1` on floating targets deals 5 damage to each and holds nobody. `2` deals its 6 damage and restarts the punch chain.
  - The automatic dodge of the lightning mode still works against punches, as it does for any stunned character.
- **Punch chain:** when somebody is caught, the next punch is punch 1 and the rest after punch 4 does not apply, as after a Volt Rush. A miss or a block does not restart it.
  All 4 punches fit before the fling: walking up first (0.4 seconds) and then punching, the last one hits about 0.7 seconds before it. Punching while walking up slows the user, and then 3 hit.
- **Latecomers:** anyone else within `LateRadius` studs of the place (a red disc on the ground) is pulled in, takes the shocks that are left and is flung with the rest. Not in the last `PullTime` seconds.
  Blocking towards the user or towards the place prevents it. Nobody is caught twice by one field, and never the user.
- **Block:** a blocker is not pulled and takes no damage. If somebody blocked and nobody was caught, the user is stunned for `BlockedStun`. A plain miss does not stun.
- **Floating targets** cannot act or use the escape dash. After the fling the escape dash works as after any knockdown.
- A user who is holding someone with the Shock Grab cannot be pulled and only takes one shock (1.2 damage).
- A ForceField protects completely. A wall ahead brings the place closer, and a ceiling makes it lower.
- **Cooldown:** starts at the press. Missing, being blocked or being interrupted costs all of it.
- The whole field counts as one hit for the escape dash cooldown; punches on top count as usual.
- In lightning mode each shock is 1.8 instead of 1.2 (18 in total) and the mode ends at the press.
- **Combo:** `3` can follow punches 1 to 3, if pressed within about 0.15 seconds of the hit (punch stun 0.6, wind-up 0.4; calculated, not measured), or a Volt Rush.
  Highest combo measured: 4 punches (the last an uppercut), `2`, 4 punches, `3` on the lying target, 4 punches, `1`: 70 damage in 10.5 seconds. With 3 punches before `2` and before `3`: 62 damage in 9 seconds.
  Starting the first one in lightning mode would give about 77 (calculated). The target can only get away with the escape dash, while it is knocked down.
  It cannot be repeated because of the cooldowns (20, 15 and 12 seconds). Two attackers were not checked.

## Volt Counter (`VoltCounter`)
"Volt Counter" is a working name, not chosen by the owner. Slot 4, key `4`.
1. **Stance** (`StanceTime`): active from the moment the server gets the press. The user stands still, and a see-through blue ball shows it (`ShowAura`). It works against hits from every direction.
2. **Counter:** the first counterable attack that hits the user does nothing. Its attacker is held on the spot, and the user turns invisible and cannot be hit.
3. **Dashes** (`DashCount` in `DashTime`): the user dashes through the attacker again and again, `DashDamage` each time.
4. **Wind-up** (`PunchWindUp`): the user reappears `PunchDistance` in front of the attacker, looking at them, and draws back the right fist. The attacker is still held, and the user still cannot be hit.
5. **Punch and explosion:** `ExplosionDamage` and a knockdown of `KnockdownTime`, away from the user. The attacker takes 15 damage in total. The user may act after `PunchHoldTime`.

**Combo:** it is not meant to be continued. On open ground the attacker comes to rest about 45 studs away, about 46 from the user, so `1`, `2` and `3` used at once all miss (measured). They lie for 2 seconds, so a user who runs or dashes after them at once
can still catch them with `1` or `3`, which reach lying targets. A wall behind the attacker keeps them within reach.

**What it counters**
| Attack | Setting in `CombatConfig` | Now |
|---|---|---|
| Punches 1 to 4, slam, uppercut | `Punch.Counterable` | yes |
| Forward dash | `Dash.ForwardCounterable` | yes |
| Shock Grab, Volt Rush, Storm Field | `Skills.<Id>.Counterable` | yes |
| Volt Counter | `Skills.VoltCounter.Counterable` | no, otherwise two of them could answer each other without end |
| Ultimates and long-range skills (none yet) | `Skills.<Id>.Counterable` | leave it out or set it to `false` (rule from the owner) |

An attack that cannot be countered hits the user normally, and losing health, a stun or a knockdown ends the stance.

Details:
- **No hit:** the user is stunned for `MissStun`. The cooldown starts at the press and is always paid in full.
- **A countered attack stops completely**, also for everyone else it would have hit. A countered Storm Field lets everybody go without a fling, and an attacker who is holding someone with a Shock Grab lets them go.
- **The attacker** cannot move, act or block, and cannot be hit by others (`Grabbed`). In the air they fall. After the explosion the escape dash works as after any knockdown.
- **Everyone else** near a dash or within `ExplosionRadius` takes `OthersDamageMultiplier` of the damage: 0.625 for each dash that touches them and 2.5 from the explosion, which also knocks them down. The dashes do not stun them.
  Blocking towards the attacker in the middle stops all of it. Characters lying on the ground are not hit, and those getting up take damage only.
- **Camera:** during the dashes the user's camera stays on the attacker, and glides back to the user at the end.
- **Two attackers:** the first one is caught. The second is a bystander.
- **Distance and walls:** there is no limit. From behind a wall, or from more than 60 studs away, the user appears beside the attacker at once. The dashes stop at walls, and the last one ends where there is ground.
- **Dying or leaving:** if the attacker dies or leaves, the punch and the explosion come at once. If the user does, the attacker is let go without one.
- **ForceField:** an attacker who has one, or who is held by someone else or invisible, is stopped but not caught. The stance goes on. A user with a ForceField does not counter, because the ForceField already stops the hit.
- **Two stances:** nothing happens, and both users are stunned.
- **Lightning mode:** the damage is 22.5 in total and the mode ends at the press, so the automatic dodge cannot take the hit away from the stance. The attacker's own automatic dodge does not work against it.
- It does not restart the punch chain. The whole skill counts as one hit for the escape dash cooldown, for each person hit.
- In the air the user falls during the stance. During the dashes they follow the attacker's height.

## Where things are
| Path | Type | Role |
|---|---|---|
| `ReplicatedStorage.Shared.CharacterKits` | ModuleScript | Which skill each character has in each slot, and its display name. `GetKit(player)` |
| `ReplicatedStorage.Shared.CombatConfig` | ModuleScript | Numbers, under `Skills` |
| `ReplicatedStorage.Client.SkillInput` | Script (RunContext Client) | Sends presses, ends the rise of a jump when any skill starts, fills the HUD slot, shows its cooldown and the touch button |
| `ReplicatedStorage.Client.SkillEffects` | Script (RunContext Client) | Draws the lightning of skills 2 to 4, and hands the Shock Grab over to `ShockLightning`. Looks only |
| `ReplicatedStorage.Client.ShockLightning` | ModuleScript | Draws the lightning of the Shock Grab (`visual-effects.md`). Looks only |
| `ServerScriptService.Combat.SkillServer` | Script | Permission, cooldown, starts the skill, cleans up after it |
| `ServerScriptService.Combat.Skills.ShockGrab` | ModuleScript | The skill itself |
| `ServerScriptService.Combat.Skills.VoltRush` | ModuleScript | The skill itself |
| `ServerScriptService.Combat.Skills.StormField` | ModuleScript | The skill itself. `Run` returns after the pull; the field runs on in its own thread |
| `ServerScriptService.Combat.Skills.VoltCounter` | ModuleScript | The skill itself |
| `ServerScriptService.Combat.Counter` | ModuleScript | Counter stances. `Counter.Check` is called by every attack, `Counter.Start` by a counter skill |
| `ReplicatedStorage.Client.SkillPose` | Script (RunContext Client) | Placeholder poses for missing animations, chosen by the attribute `SkillPose`. Only the end of the Volt Counter has one. Looks only |
| `ReplicatedStorage.Client.SkillCamera` | Script (RunContext Client) | Turns the camera when a skill turns its user around, and keeps it on the target while a skill moves its user to and fro |
| `ServerScriptService.Combat.SkillCast` | ModuleScript | Shared by skills: `Freeze(character, defer, look)` stops moving, turning and jumping but not falling, turns the user to `look` if given, and returns the facing and the Attachment with its constraints, `WindUp(character, seconds)` returns false when a hit cancels it, `WaitWhile`, `IsAlive` |
| `ServerScriptService.Combat.CombatAnimation` | ModuleScript | `CombatAnimation.Play(character, animation, looped)`. Skips an empty id |
| `ReplicatedStorage.Inputs.CombatContext.Skill1` | InputAction | Bindings `Keyboard` (1) and `Touch` |
| `ReplicatedStorage.Inputs.CombatContext.Skill2` | InputAction | Bindings `Keyboard` (2) and `Touch` |
| `ReplicatedStorage.Inputs.CombatContext.Skill3` | InputAction | Bindings `Keyboard` (3) and `Touch` |
| `ReplicatedStorage.Inputs.CombatContext.Skill4` | InputAction | Bindings `Keyboard` (4) and `Touch` |
| `ReplicatedStorage.Remotes.SkillTrail` | RemoteEvent | Server to all clients: a list of `{ from, to }` (Vector3), seconds. Draws lightning between fixed points |
| `ReplicatedStorage.Remotes.FocusCamera` | RemoteEvent | Server to the user's client: target Model, seconds. The camera follows the target for that long, or until the skill ends |
| `ReplicatedStorage.Remotes.TurnCamera` | RemoteEvent | Server to the user's client: Vector3, the direction the camera should look |
| `ReplicatedStorage.Remotes.Skill` | RemoteEvent | Client to server: the slot as a string, `"1"` to `"4"` or `"R"`, and optionally a Vector3, the direction of "back" while the player holds back |
| `ReplicatedStorage.Remotes.SkillEffect` | RemoteEvent | Server to all clients: user Model, target Model, seconds. Draws lightning between them |
| `ReplicatedStorage.Animations.Skills.ShockGrab` | Folder | `Cast`, `Hold`, `Held`, `Throw`, with empty ids |
| `ReplicatedStorage.Animations.Skills.VoltRush` | Folder | `Cast`, `Dash`, with empty ids |
| `ReplicatedStorage.Animations.Skills.StormField` | Folder | `Cast`, `Held`, with empty ids |
| `ReplicatedStorage.Animations.Skills.VoltCounter` | Folder | `Stance`, `Held`, `WindUp`, `Explode`, with empty ids |
| `StarterGui.CombatGui.Skill1Button`, `Skill2Button`, `Skill3Button`, `Skill4Button` | TextButton | Touch buttons |

**Attributes**
| Attribute | On | Meaning | Written only by |
|---|---|---|---|
| `UsingSkill` | character | The skill id from the press until the user may act again | `SkillServer` |
| `Grabbed` | character | `true` while held or floating. `Hitbox` skips such characters, except for the owner given to `Hitbox.SetFloating` | the skill |
| `SuperArmor` | character | `true` while it cannot be stunned or knocked down. `Stun`, `Ragdoll` and `Knockback` check it | the skill |
| `RestartPunchChain` | character | `true` after a Volt Rush that stunned someone or a Storm Field that caught someone. `PunchServer` then starts at punch 1 and clears it | `VoltRush`, `StormField`, `PunchServer` |
| `Vanished` | character | `true` during the dash. `Hitbox` skips such characters and `VanishEffect` hides them from others (`lightning-mode.md`) | `DashServer`, `VoltRush`, `VoltCounter` |
| `SkillHidden` | character | `true` while the user is hidden on their own screen | `VoltRush`, `VoltCounter` |
| `SkillShown` | character | `true` while others see the user although `Vanished` is set | `VoltCounter` |
| `SkillPose` | character | Name of the placeholder pose: `VoltCounterWindUp` or `VoltCounterExplode`. Not set when that animation has an id | `VoltCounter` |
| `Uppercut` | character | `true` on a target thrown up by an uppercut, until it gets up | `Knockback` |
| `Skill1ReadyAt`, `Skill2ReadyAt`, `Skill3ReadyAt`, `Skill4ReadyAt` | Player | When the skill in that slot is ready again, in `Workspace:GetServerTimeNow()` time | `SkillServer` |

## Config (`CombatConfig.Skills`)
Chosen by the owner: `WindUp`, `AreaSide`, `PullTime`, `HoldTime`, `ThrowKnockdownTime` and `OthersKnockdownTime`. `Cooldown` and the damage were
proposed and accepted for now. **Every other value is provisional.**

| Key | Value | Meaning |
|---|---|---|
| `BufferTime` | 0.3 | Seconds a press is kept while a punch or dash is still running. For all skills |
| `ShockGrab.Cooldown` | 15 | Seconds, from the press |
| `ShockGrab.WindUp` | 0.3 | Seconds from the press to the pull |
| `ShockGrab.AreaSide` | 21 | Studs, each side of the square. The far corner is 1.41 times as far |
| `ShockGrab.AreaHeight` | 8 | Studs, half above and half below the user's centre |
| `ShockGrab.PullTime` | 0.3 | Seconds until the held target is in front of the user |
| `ShockGrab.HoldDistance` | 3 | Studs between the two centres |
| `ShockGrab.HoldTime` | 2 | Seconds of shocking, after `PullTime` |
| `ShockGrab.ShockDamage` | 6 | Total over `HoldTime` |
| `ShockGrab.ShockTicks` | 8 | Parts `ShockDamage` is dealt in (0.75 each) |
| `ShockGrab.ThrowDamage` | 4 | Dealt at the throw |
| `ShockGrab.ThrowKnockdownTime` | 2 | Seconds from the throw until the target stands up |
| `ShockGrab.ThrowSpeed`, `ThrowLift`, `ThrowTime` | 35, 22, 0.25 | Studs per second backwards and upwards, seconds. It lands about 14 studs behind the user |
| `ShockGrab.OthersDamage` | 5 | Damage to everyone who is pulled but not held |
| `ShockGrab.OthersKnockdownTime` | 1.3 | Seconds from the pull until they stand up. About 1.1 seconds before the throw, so they can attack the user meanwhile |
| `ShockGrab.OthersFlyTime` | 0.3 | Seconds they are pushed |
| `ShockGrab.OthersDistance` | 10 | Studs behind the user where the push ends. They slide a few studs farther |
| `ShockGrab.OthersSpread` | 0.5 | Share of their sideways distance they keep |
| `ShockGrab.OthersLift`, `OthersEndSpeed` | 6, 12 | Studs per second upwards, and backwards when let go |
| `ShockGrab.ThrowSpin` | 4 | Radians per second, tips thrown targets over |
| `ShockGrab.BlockedStun` | 0.5 | Seconds the user is stunned when blocked with nobody held |
| `VoltRush.Cooldown` | 12 | Seconds, from the press |
| `VoltRush.WindUp` | 0.3 | Seconds from the press to the dash |
| `VoltRush.Distance` | 25 | Studs. A target's centre can be this far away; the user then stops 3 studs farther |
| `VoltRush.Speed` | 120 | Studs per second, so the whole distance takes about 0.2 seconds |
| `VoltRush.Damage` | 6 | |
| `VoltRush.HitStun` | 1 | Seconds the target is stunned, from the hit |
| `VoltRush.BehindDistance`, `FrontDistance` | 3, 3 | Studs between the two centres when stopping behind, or in front after a block or at a wall |
| `VoltRush.BlockedStun` | 0.5 | Seconds the user is stunned when blocked |
| `VoltRush.HitboxWidth`, `HitboxReach` | 4, 4 | Studs: width, and how far ahead of the user it reaches |
| `VoltRush.HitboxUp`, `HitboxDown` | 14, 10 | Studs the box reaches above and below the user's centre |
| `VoltRush.AirHeight` | 5 | Studs. An uppercut victim can be hit while no ground is this close below its centre |
| `StormField.Cooldown` | 20 | Seconds, from the press |
| `StormField.WindUp` | 0.4 | Seconds from the press to the pull |
| `StormField.AreaSide`, `AreaHeight` | 26, 8 | Studs, as for the Shock Grab |
| `StormField.PullTime` | 0.3 | Seconds until the targets float in place |
| `StormField.PullDistance` | 10 | Studs ahead of the user |
| `StormField.FloatHeight` | 4 | Studs above standing. Lowered from 12 by the owner so that punches from the ground reach |
| `StormField.ShockTime` | 2.5 | Seconds, after `PullTime` |
| `StormField.Damage`, `ShockTicks` | 12, 10 | Total damage, and the parts it is dealt in (1.2 every 0.25 seconds) |
| `StormField.LateRadius` | 8 | Studs around the place in which latecomers are pulled in |
| `StormField.FlingAngle` | 120 | Degrees of the fan |
| `StormField.FlingSpeed`, `FlingLift`, `FlingTime` | 38, 5, 0.25 | Studs per second outwards and upwards, seconds. They slide a few studs after landing |
| `StormField.FlingSpin` | 4 | Radians per second, tips them over |
| `StormField.KnockdownTime` | 1.5 | Seconds from the fling until they stand up |
| `StormField.BlockedStun` | 0.5 | Seconds the user is stunned when blocked with nobody caught |
| `VoltCounter.Cooldown` | 25 | Seconds, from the press |
| `VoltCounter.StanceTime` | 1 | Seconds the stance lasts |
| `VoltCounter.MissStun` | 0.5 | Seconds the user is stunned when nobody hit them |
| `VoltCounter.DashCount`, `DashTime` | 8, 1.2 | Number of dashes, and seconds for all of them together |
| `VoltCounter.DashDamage` | 1.25 | Each dash, to the caught attacker |
| `VoltCounter.DashRadius` | 8 | Studs from the attacker at which each dash ends |
| `VoltCounter.DashWidth` | 4 | Studs, width of the path in which others are hit |
| `VoltCounter.PunchWindUp` | 0.5 | Seconds from the last dash to the punch |
| `VoltCounter.PunchHoldTime` | 0.25 | Seconds from the punch until the user may act again |
| `VoltCounter.PunchDistance` | 3 | Studs from the attacker at which the user winds up |
| `VoltCounter.ExplosionDamage`, `ExplosionRadius` | 5, 12 | Damage to the caught attacker, and studs around them |
| `VoltCounter.OthersDamageMultiplier` | 0.5 | Share of the damage everyone else takes |
| `VoltCounter.KnockdownTime` | 2 | Seconds from the explosion until they stand up |
| `VoltCounter.KnockbackSpeed`, `KnockbackLift`, `KnockbackTime` | 75, 22, 0.3 | Studs per second outwards and upwards, seconds. They come to rest about 45 studs away |
| `VoltCounter.KnockbackSpin` | 4 | Radians per second, tips them over |
| `VoltCounter.ShowAura` | true | `false` hides the blue ball |
| `<Id>.Counterable` | see the Volt Counter | Whether a counter skill stops this skill. Missing counts as `false` |

For the Volt Counter the owner accepted `Cooldown`, `StanceTime`, `MissStun`, `DashCount`, `DashTime`, `DashDamage`, `ExplosionDamage`, `ExplosionRadius`, `OthersDamageMultiplier` and `KnockdownTime` from a proposal, and later asked for more dashes and a farther throw; the present `DashCount`, `DashDamage` and knockback are our numbers for that. The owner also asked for the wind-up of the punch; `PunchWindUp`, `PunchHoldTime` and `PunchDistance` are ours.
For the Storm Field the owner accepted `Cooldown`, `WindUp`, `AreaSide`, `PullDistance`, `ShockTime`, `Damage`, `ShockTicks` and `KnockdownTime` from a proposal and later asked for a lower `FloatHeight` and a longer `ShockTime` with the same total `Damage`.
For the Volt Rush the owner chose `Cooldown`, `WindUp`, `Distance`, `Damage`, `HitStun` and `BlockedStun` from a proposal, and later set `WindUp` to 0.3.

The red area follows `HitboxDebug.Visible`. If that is turned off, all three skills need another way to show their area during the wind-up.

## Adding the animations
**Shock Grab:** it already has an animation that does not use these ids. `StarterPlayer.StarterPlayerScripts.TGBStandingIdle` plays the keyframes in its StringValues `PairAttacker` (user) and `PairVictim` (held target). How it mixes with uploaded animations was not tested.

Make them for **R6** and put each asset id in the `AnimationId` in `ReplicatedStorage.Animations.Skills.ShockGrab`. No code change is needed.
| Name | On | Plays |
|---|---|---|
| `Cast` | user | Once, from the press. The pull comes 0.3 seconds in |
| `Hold` | user | Looped, from the pull to the throw (2.3 seconds) |
| `Held` | target | Looped, for the same time |
| `Throw` | user | Once, at the moment of the throw. The user can already move |

In `ReplicatedStorage.Animations.Skills.VoltRush`, both on the user: `Cast` plays once from the press (the dash starts 0.3 seconds in), and `Dash` plays once
from the start of the dash and is stopped when the user may act again (0.3 to 0.7 seconds). The user is invisible during the dash, so `Dash` is hardly seen.

In `ReplicatedStorage.Animations.Skills.StormField`: `Cast` plays once on the user from the press (the pull starts 0.4 seconds in, and the user can move 0.3 seconds later), and `Held` is looped on
each target from the pull to the fling (2.8 seconds, less for latecomers).

In `ReplicatedStorage.Animations.Skills.VoltCounter`: `Stance` is looped on the user during the stance (1 second at most), `Held` is looped on the caught attacker (1.7 seconds). The punch is two animations on the user, each played once:
- `WindUp`: 0.5 seconds (`PunchWindUp`), from the moment the user reappears. Draw back the fist and swing; the fist should land at the very end.
- `Explode`: 0.25 seconds (`PunchHoldTime`), from the explosion. Start with the arm stretched out and return to normal. A longer one plays on while the user can already move.

Until then `SkillPose` shows a simple pose for each of the two. Setting an id switches off the pose of that one only. If the wind-up should last longer or shorter, change `PunchWindUp`.

## Adding a skill
1. Add its numbers to `CombatConfig.Skills.<Id>`. `Cooldown` is required.
2. Create the ModuleScript `ServerScriptService.Combat.Skills.<Id>` with `Run(character, defer, context)`. It may wait, and the user cannot act until it
   returns. Pass every undo step to `defer(function() ... end)`: these always run at the end, also after an error.
   - Multiply all damage by `context.DamageMultiplier` (1.5 in lightning mode, otherwise 1).
   - The cooldown starts at the press. If it should start later, set `StartsOwnCooldown = true` on the module and call `context.StartCooldown()` once.
   - A skill that stays on calls `context.SetActiveFor(seconds)`, and `context.SetActiveFor(nil)` when it ends early. The HUD slot lights up meanwhile.
   - Rule from the owner: no skill may hold its user in the air. Use `SkillCast.Freeze` to keep the user in place; it lets them fall.
     Anything that must stay near the user has to follow their height, as `grab` in `ShockGrab` does.
   - `context.Heading` is a horizontal unit vector while the player held back at the press, otherwise nil. Use it for skills that can go backward.
   - A skill that lets the user go on punching after a full chain sets the attribute `RestartPunchChain` on them when it hits. This also ends the rest after punch 4.
3. Put it in a slot in `CharacterKits`.
4. For a new slot, add `ReplicatedStorage.Inputs.CombatContext.Skill<slot>` (bindings `Keyboard` and `Touch`) and `StarterGui.CombatGui.Skill<slot>Button`.

Every skill must follow the rules for attacks: `Counter.Check` (below), `Block.Check` (`block.md`), `HealthService.ApplyDamage`, `EscapeCooldown.CountHit` (`dash.md`).

**Counter rule for every attack, ultimates included:** set `Counterable` in its config, and call this once with all targets, before `Block.Check` and before any damage:
```lua
if Counter.Check(targets, character, config.Counterable) then
	return -- the whole attack ends; release everyone it holds
end
```
A skill that keeps catching people later (as the Storm Field does) calls it again for each of them. If the attack makes its user invisible, pass a function as the fourth argument that ends this (see `VoltRush`), otherwise the user cannot be caught.
A skill that gives its user `SuperArmor` must end when the user gets the attribute `Grabbed` (see `isHolding` in `ShockGrab`).

Useful here:
- `Hitbox.GetTargets(attacker, cframe, size, hideBox, includeDown)`: `includeDown = true` also returns characters that are knocked down.
- `Knockback.Throw(target, speed, endSpeed, pushTime, spin, knockdownTime)` throws with any velocity. It also works on a lying target.
- `Hitbox.SetFloating(target, owner, lift)`: lets only `owner` hit a `Grabbed` target that floats `lift` studs up, as if it stood on the ground. `Hitbox.SetFloating(target)` ends it.
- `Knockback.Drop(target, height, speed)` brings a standing target in the air down by `height` studs.
