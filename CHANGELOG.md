# Changelog (newest first)

Entry format:
- Heading: `## YYYY-MM-DD (place version): short title`
- What changed and why
- Scripts, config keys, remotes and attributes added or changed
- Tested / not tested
- **Impact:** what other developers must know or change, or "none"

---

## 2026-12-29 (place version 189): legs together in the dash, soft start of walking
- Requested by the owner after version 186: the legs were spread too far apart in the dash and should be close together as in the clip, and the start of walking from standing should be soft.
- **Dash:** both legs now trail behind the body, close together, through the whole dash. The gap between the legs in the first pose is about 10 degrees to the side for left and right (62 before) and about 20 for forward and back (114 and 82 before). The lean of the body, the arms and all times are the same. The pose of a forward dash that hits comes from `TGBStandingIdle` and still has its legs apart.
- **Start of walking:** the body went from standing into the walk within one frame (up to about 58 degrees). It now glides over; the largest step in the tests was 26 degrees per frame, the same size as the steps of the run itself.
- **Looks only:** speed, distance, damage, hit timing, stun, cooldowns and remotes are unchanged.
- **Our choices, not approved yet:** the exact leg angles and `WalkTime`.
- **Scripts changed:** `ReplicatedStorage.Client.DashPose` (leg angles), `StarterPlayer.StarterPlayerScripts.TGBStandingIdle` (see Impact). The versions before are in `ServerStorage.Backups.Combat_v186`. **Attribute added:** `WalkTime` 0.16 on `ReplicatedStorage.Effects.DashBlend`. **Config keys and remotes:** none.
- **Tested in Play mode (one player, no simulated delay, real keys, joint angles logged in every frame, stills of the poses next to the clip):** starting to walk and to run, all four dashes from the first step, a left dash while running and running on. No errors.
- **Not tested:** the slam during a dash, the escape dash and lightning mode with the new leg angles, a second player watching, simulated delay, a phone, shift lock, first person. Judged from numbers and stills, not in motion.
- **Note:** versions 187 and 188 were not saved by us. No script except the two above differs from version 186.
- **Impact:** `TGBStandingIdle`, which was not made by us, got three small changes: it notes when the standing pose ends because the character starts to walk (`s.walks`) and then calls `DashBlend.Start(c,"WalkTime")`. Reload it before editing it further.

## 2026-12-29 (place version 186): new dash poses after the owner's clip
- Requested by the owner after version 183: the dash did not look good; it should look like the dash in their clip instead.
- **Left and right (from the clip):** the body tips about 45 degrees into the direction of the dash and goes down, the outer leg kicks out almost level, the outer arm swings up and out, the other leg is tucked back, the head stays almost upright. The pose is there after about 0.1 seconds, holds briefly, eases into a slide by the end of the dash, and then rises over 0.5 seconds into standing or 0.3 into walking and running, quick at first and then slower. Left mirrors right.
- **Forward and back (our interpretation, the clip shows neither):** the same style. Forward: a deep lean ahead with one leg trailing and the right arm drawn back, which punches at the end. Back: a lean backwards with the left leg and arm trailing in front. The pose of the hit is still the one in `TGBStandingIdle`.
- **Escape dash:** the same poses by direction, without the punch. In lightning mode the forward dash has no punch pose either, because the backhand comes there.
- **Looks only:** speed, distance, duration, damage, hit timing, stun, cooldowns and remotes are unchanged. Punch, slam and uppercut lie on top of the new pose and do not wait for it.
- **Our choices, not approved yet:** all angles and times.
- **Script added:** `ReplicatedStorage.Client.DashPose` (ModuleScript). **Folder added:** `ReplicatedStorage.Effects.DashPose` with `SideLean`, `ForwardLean`, `BackLean`, `RecoverTime`, `MoveRecoverTime`. **Attribute changed:** `InTime` of `ReplicatedStorage.Effects.DashBlend` 0.13 to 0.1. **Config keys and remotes:** none.
- **Scripts changed:** `ReplicatedStorage.Client.SwipePose` (passes `Restore` and `Update` on to `DashPose`), `ReplicatedStorage.Client.MovementAnimation` (goes on below side dashes too), `StarterPlayer.StarterPlayerScripts.TGBStandingIdle` (see Impact), `ReplicatedStorage.Client.DashBlend` (a comment). The versions before are in `ServerStorage.Backups.Combat_v183`.
- **Tested in Play mode (one player, no simulated delay, real keys, joint angles logged in every frame, stills of the logged poses compared with the clip):** all four directions from standing or a step, right and back while going on walking, right in a jump, forward missing and hitting the Dummy, a punch during a right dash, the uppercut with a right dash during it (still turns; jump was held by a test script), escape dash back and left, lightning mode left and forward. No errors. After version 185 only the comment in `DashBlend` changed.
- **Not tested:** the slam during a dash with the new poses, a hit that knocks the player down during a dash, a second player watching, simulated delay, a phone, shift lock, first person, slopes. Nobody has judged the feel in motion yet.
- **Known, not changed:** when a standing character starts to walk, the body snaps into the walk within one frame (up to about 58 degrees). It is visible just before a dash when the direction key and `Q` are pressed almost together.
- **Note:** version 184 was not saved by us. No script except the ones above differs from version 183.
- **Impact:** in `TGBStandingIdle`, which was not made by us, one line changed: `dashClips` has only `Forward` now, so the keyframes `R6__Dashleft` are no longer shown. The forward clip is covered by `DashPose` until the dash hits. To change how a dash looks, edit `DashPose`, not those keyframes.

## 2026-12-29 (place version 183): smoother dash motion
- Requested by the owner: keep the dash animation about the same, but make it smoother.
- **What was wrong:** the pose changed at once at the start and the end of a dash (a joint turned 35 to 60 degrees within one frame), it began about 0.07 seconds after the key, and in a back dash the default run animation played at up to 4 times its speed, so the legs flickered.
- **Now:** at the start, the end and the hit of a dash the body goes on from the pose it is in and glides into the next one. The corners between the keyframes of the forward, left and right poses are rounded off; their first and last pose and their length are the same. The pose starts without waiting for the server. The back dash and the escape dash use the game's own run pose, with calm steps (2 step cycles per second at most). No braking steps after a dash.
- **Looks only:** speed, distance, duration, damage, hit timing, stun, cooldowns and remotes are unchanged. The forward dash still takes 0.40 seconds, 0.27 in lightning mode.
- **Our choices, not approved yet:** `InTime` 0.13, `OutTime` 0.26, `ImpactTime` 0.08 and `KeySmoothing` 0.025 seconds (attributes of `ReplicatedStorage.Effects.DashBlend`), and `DASH_RATE` 2 in `MovementAnimation`.
- **Script added:** `ReplicatedStorage.Client.DashBlend` (ModuleScript). **Folder added:** `ReplicatedStorage.Effects.DashBlend`. **Attribute added:** `Direction` on `HumanoidRootPart.DashAttachment` (own client only). **Config keys and remotes:** none.
- **Scripts changed:** `ReplicatedStorage.Client.SwipePose` (passes `Restore` and `Update` on to `DashBlend`), `ReplicatedStorage.Client.DashInput` (one line, sets `Direction`), `ReplicatedStorage.Client.MovementAnimation` (back and escape dash), `StarterPlayer.StarterPlayerScripts.TGBStandingIdle` (see Impact). The versions before are in `ServerStorage.Backups.Combat_v179`.
- **Tested in Play mode (one player, no simulated delay, real keys, joint angles logged in every frame):** forward dash from standing, walking and running, hitting the Dummy from 25 and from 6 studs, and missing; left, right and back dash from standing or moving, ending in standing and in moving on; a side dash in a jump; a punch during a side dash; the slam with a side dash right after it (still plays in full); escape dash forward and to the right; lightning mode: forward dash with a hit, right and back dash. The poses were also looked at in still pictures. No errors. What is left is a first step of up to about 35 degrees per frame when arms and legs are far from the new pose, getting smaller from there.
- **Not tested:** the uppercut during a dash, the escape dash back and left, a second player watching, simulated delay, a phone, shift lock, first person. Nobody has judged the feel in motion yet.
- **Also in this version, not by us:** `TGBStandingIdle` got a pose for the wind-up of the Volt Rush (`R6_skill2_Rig`) while we were working. It is in the export because it is in the same script. We neither changed nor tested it. Versions 180 to 182 were not saved by us.
- **Impact:** `TGBStandingIdle` was not made by us and was changed in these places: it rounds off the dash keyframes when it loads, asks `DashBlend.GetDirection` instead of reading `Dashing`, leaves the way into and out of a dash to `DashBlend`, keeps the standing pose during the stun after a missed forward dash, and calls `DashBlend.Update()` after the pose of the impact. Reload the script before editing it further. For looks, use `DashBlend.GetDirection(character)` instead of the attribute `Dashing`. A script that writes the joints of a player must still call `SwipePose.Restore()` before and `SwipePose.Update()` after it; that now covers the dash too.

## 2026-12-27 (place version 179): lightning mode turns on more slowly, arms open downwards
- Requested by the owner after version 177: it was too fast, and the arms should open as in their drawing: out to both sides and slanting down, hands below the shoulders.
- **Arms:** open to 53 degrees away from straight down (100 before, above level), the same on both sides, pointing much less backwards. The hands start closer to the body and never rise above the shoulders. The body stays more upright in the air.
- **Slower (gameplay change):** `Skills.LightningMode.WindUp` 1.0 to 1.6 seconds. The hands are out at 0.30, the arms open softly until about 0.77 and the body is up at 0.86, it floats until 1.22, the hand is on the ground at 1.39, the mode is on at 1.6. The low pose then lasts 0.22 seconds and standing up 0.45. The user stands still, and can be hit and cancelled, 0.6 seconds longer than in version 177 and 1.0 longer than in version 175.
- **Our choices, not approved yet:** the exact numbers. The arm shape and the slower speed are the owner's request.
- **Unchanged:** the right hand on the ground, the lightning, duration, cooldown, cancel on a hit, dashes and damage.
- **Script changed:** `ReplicatedStorage.Client.ModePose` (softer opening, new pose and defaults). **Config changed:** `Skills.LightningMode.WindUp`. **Attributes changed** on `ReplicatedStorage.Effects.ModeStart`: `HandOutAt`, `OpenAt`, `FallAt`, `LandAt`, `LandHold`, `ReturnTime`, `ArmAngle`, `ArmBack`, `LeanBack`. The previous versions of all three are in `ServerStorage.Backups.Combat_v177`. **Added:** nothing. **Remotes:** none.
- **Tested in Play mode (one player, no simulated delay, real keys):** from standing, running (and running on afterwards), in shift lock (checked that it was on) with a forward dash right after, in a fall from 190 studs, in a jump, cancelled by a punch of the Attack Dummy, dying in the wind-up, the first press after the respawn, and a punch while standing up. Arm angle measured from the front: 52 to 54 degrees on both sides while it floats. No errors, no lightning left behind; longest frame 41 ms. The speed was judged from the logged times and still pictures, not by watching it move.
- **Not tested:** a second player watching, simulated delay, a phone, first person, slopes and stairs, a jump or a block right after the mode turns on (tested in version 177).
- **Note:** version 178 was not saved by us. All scripts were the same as in version 177.
- **Impact:** turning the mode on takes 0.6 seconds longer.

## 2026-12-27 (place version 177): animation and lightning for turning lightning mode on (`R`)
- Requested by the owner: from the normal standing pose with the hands in the pockets, take the hands out, open the arms, float up a little while the electricity catches, and come down propped on a hand.
- **Now:** the hands come out of the pockets with a small dip (0 to 0.18 seconds), the arms fly open while the body floats up about 1.4 studs (to 0.42), it hangs there with lightning at both hands (to 0.62), drops onto the right hand (to 0.78) and stays low until the mode is on (1.0). After that it holds the pose for 0.18 seconds and stands up in 0.35. Walking, jumping, attacking, dashing, blocking or a skill ends the pose at once.
- **Electricity:** it appears on the arms and legs from 0.24 seconds on and goes straight over into the electricity of the mode. Ragged bolts follow both hands until the body comes down. No lightning at the landing, only a few small rocks. If the wind-up is cancelled, pose and electricity are gone within 0.1 seconds.
- **Gameplay change:** `Skills.LightningMode.WindUp` 0.6 to 1.0 seconds, because we judged 0.6 too short for the whole motion (not tried in Play). The owner allowed a longer time; **the exact number is our choice**. The user stands still, and can be hit and cancelled, 0.4 seconds longer. Duration (20 seconds, counted after it), cooldown, cancel on a hit, dashes and damage are unchanged.
- **Looks only otherwise:** only `Motor6D.Transform` moves, so the root part and the hitboxes stay on the ground while the body floats.
- **Our choices, not approved yet:** all values in `ReplicatedStorage.Effects.ModeStart` and `ModeLanding`, and that "propped on a hand" means the right hand on the ground, as after the slam.
- **Pressed in the air:** the arms open while falling, without the extra float, and the hand goes down only when the feet reach the ground.
- **Scripts added:** `ReplicatedStorage.Client.ModePose` (ModuleScript), `ReplicatedStorage.Client.ModeEffect` (Script, client). **Scripts changed:** `ReplicatedStorage.Client.SwipePose` (passes `Restore` and `Update` on to `ModePose`), `ReplicatedStorage.Client.LightningLimbs` (starts early), `ReplicatedStorage.Shared.CombatConfig`. The previous versions are in `ServerStorage.Backups.Combat_v175_BeforeModeStart`.
- **Instances added:** `ReplicatedStorage.Effects.ModeStart`, `ReplicatedStorage.Effects.ModeLanding`. **Config keys, remotes and character attributes added:** none.
- **Tested in Play mode (one player, no simulated delay, real keys):** from standing, walking and running, after pressing `Shift` for shift lock (that it was on was not checked), in a jump, in a fall from 190 studs; walking on, a forward dash, a punch, a jump and a block right after the mode turned on; cancelled by a punch of the Attack Dummy; dying in the wind-up and pressing `R` again after the respawn. Joint positions were logged in these runs, and pictures of the phases looked at from the front, the side and behind. In the landing pose hand and feet are within 0.07 studs of the ground. No errors, no lightning left behind; longest frame 37 ms. Two mistakes found and fixed on the way: no landing pose after a high fall, and a jerk back into the crouch when punching while standing up. Both were tested again; walking, the jump before `R`, the dash and the hit by the dummy were tested only before these two small fixes.
- **Not tested:** a second player watching, simulated delay, a phone, first person, slopes and stairs (the landing pose is made for flat ground), a real animation in `Activate`, a wind-up of 0.6 seconds with the new motion.
- **Note:** version 176 was not saved by us. All scripts were the same as in version 175.
- **Impact:** turning the mode on takes 0.4 seconds longer. A script that writes the joints of a player must still call `SwipePose.Restore()` before and `SwipePose.Update()` after it; that now covers this pose too.

## 2026-12-27 (place version 175): clear lightning for the Shock Grab (skill 1)
- Requested by the owner: the friend had started on the effects of skill 1, but the lightning was hard to see.
- **What was wrong:** the lightning was still the first simple version: one thin bolt and five short sticks around the target. While the target is held right in front of the user there was almost nothing to see, and the strong `PointLight` coloured the target the same as the lightning.
- **Now:** ragged, broken lightning that keeps changing shape, in the style and colours of the punch swipe. Wind-up: sparks on the right arm. Pull: three bolts with forks from the hand to the target (two, with fewer sparks, to each of the others). Hold: lightning crawls over the held target, jumps off it and strikes the ground around it, far enough out to be seen from behind the user. Throw: one burst of 0.3 seconds, which also covers the moment where the pose of the held target jumps upright. The light is weaker, so the target keeps its colour.
- **Animation: not changed.** The friend's pair animation (reach, pull, hold with a writhing target, throw over the shoulder) looks good.
- **Looks only:** damage, range, times, cooldown, blocking and hitboxes are unchanged. The lightning of skills 2 to 4 is unchanged.
- **Our choices, not approved yet:** all values in `ReplicatedStorage.Effects.ShockGrab`.
- **Script added:** `ReplicatedStorage.Client.ShockLightning` (ModuleScript). **Script changed:** `ReplicatedStorage.Client.SkillEffects` (hands the Shock Grab over to it). **Instances added:** `ReplicatedStorage.Effects.ShockGrab`. **Config keys, remotes, attributes on characters:** none. The previous `SkillEffects` is in `ServerStorage.Backups.Combat_v147_BeforeShockLightning`.
- **Found in the game and not documented before.** Changes since version 147 that we did not make; we assume they are the friend's work. We did not change any of them, and exported the current scripts:
  - **Skill 1 animation:** `TGBStandingIdle` plays keyframes stored in its StringValues `PairAttacker` (user) and `PairVictim` (held target). It does not use `ReplicatedStorage.Animations.Skills.ShockGrab`.
  - **Skill 1 ground:** `GroundImpact` raises three rings of rock slabs around the held target (`Workspace.ShockCrater`), and `ShockGrab` fires `Remotes.GroundImpact` with `"Slam"` when the thrown target lands.
  - **Forward dash is faster (gameplay):** in `CombatConfig.Dash`, `Forward.Duration` 0.67 to 0.40, `LaunchDelay` 0.4 to 0.24, `ForwardHitDelay` 0.3 to 0.18. The dash of lightning mode is divided by 1.5 on top of that.
  - **Dash looks and sounds:** dash poses in `TGBStandingIdle` (`R6__Dash`, `R6__Dashleft`), new LocalScript `StarterPlayer.StarterPlayerScripts.DashImpactAudio` (sounds, dust, ring), sparks on a target hit by the forward dash (`LightningLimbs`), smoke at impacts (`GroundImpact`).
  - **Recoil** of a target hit by a punch or a forward dash (`TGBStandingIdle`).
  - **Remotes added:** `ReplicatedStorage.DashPunchImpact` (server to all clients: target), `ReplicatedStorage.TGBPunchRecoil` (server to all clients: target, attacker). **Character attribute added:** `ForwardImpactAt` (server time of a forward dash hit), written by `DashServer`.
  - **Workspace:** a Christmas tree, a piano and some loose effect parts and decals. Their two scripts (blinking lights, piano music) were read and are harmless.
- **Tested in Play mode (one player, no simulated delay, real keys):** a hit on one target (10 damage), three targets (10, 5, 5), a miss, a blocked cast, a cast into the Counter Dummy's stance, a cast in lightning mode (15 damage), a cast cancelled by damage in the wind-up, the target dying and the user dying during the hold. Afterwards no lightning was left and there were no errors. The Storm Field still draws its old lightning. 412 instances with one target, 702 with three; longest frame 29 ms in all tests except one of 63 ms in the run with the deaths and the respawn. Pictures from videos, from behind and from the side.
- **Not tested:** a second player (as a target or watching), simulated delay, a phone, more than three targets, the lightning of skills 2 and 4 after the change. The friend's other changes listed above were not tested on their own.
- **Impact:** the look of skill 1's lightning is now set in `ReplicatedStorage.Effects.ShockGrab`, not in `SkillEffects`. Please add a changelog entry for each change, especially for gameplay numbers such as the dash times.

## 2026-12-25 (place version 147): the forward dash in lightning mode is 50% faster
- Requested by the owner after version 146.
- **Now, only while the mode is on:** the forward dash covers the same 35 studs at 1.5 times the speed: at most 0.45 seconds instead of 0.67. Everything in it happens that much sooner, also the earliest moment it can hit: 0.2 seconds after the start instead of 0.3, and 0.27 instead of 0.4 for a target that was close at the start (`Dash.LaunchDelay`). Otherwise the attacker would arrive and stand there invisible, waiting for the hit.
- **Unchanged:** distance, damage (3.9), blocking, `ForwardMissStun`, cooldown, the side and back dashes of the mode, and every dash outside it.
- **Our choice, not approved yet:** that the earliest hit comes sooner too.
- **Backhand:** at this speed the default run animation left the body tipped forward by up to 61 degrees, and the hand went down and back instead of across. The whole body now has its own pose during the backhand: upright, right leg in front.
- **Config key added:** `Skills.LightningMode.ForwardDashSpeedMultiplier` (1.5). **Attribute added:** `Stance` (22) on `ReplicatedStorage.Effects.Backhand`. **Remote:** `Remotes.Dash` now also gets `true` as second argument for a forward dash in the mode; the server uses the faster times only then and only while the mode is on.
- **Scripts changed:** `ReplicatedStorage.Client.DashInput`, `ReplicatedStorage.Client.SwipePose` (`StartFrom` can take a stance), `ReplicatedStorage.Client.BackhandEffect`, `ServerScriptService.Combat.DashServer`, `ReplicatedStorage.Shared.CombatConfig`. The previous versions are in `ServerStorage.Backups.Combat_v146`.
- **Tested in Play mode (one player, no simulated delay, real keys):** in the mode, hits (3.9 damage) seen 0.28 seconds after the press from 17 studs (0.37 from 18 studs in version 146) and 0.33 from 28 studs (0.60 before), a target close at the start, a blocked dash and misses (34 to 35 studs, stun as before). The body was back 0.07 to 0.15 seconds before the hit was seen. Normal dashes without the mode keep their time (0.67 seconds, 34 studs), and a held punch combo its damage. A hit looked at frame by frame in a video; torso upright within 2 degrees in four dashes. No errors.
- **Not tested:** a second player (as a target or watching), simulated delay, a phone. With delay a target has even less time to react.
- **Impact:** none.

## 2026-12-25 (place version 146): lightning and a backhand for the forward dash in lightning mode
- Requested by the owner: in the `R` mode the forward dash gets the effect of the mode's other dashes, and the attack as the body comes back is a backhand.
- **Now, only while the mode is on:** the body turns into static, becomes a bolt along the path and comes back through static about 0.05 to 0.2 seconds before the hit is seen. The right hand then sweeps from the left out to the right with strong lightning behind it. No rocks and wind. On a miss the same happens at the end of the dash, and also when the hit is blocked. If the attacker is stunned or knocked down before the body is back, it just reappears, without the backhand. Outside the mode the forward dash is unchanged.
- **Looks only:** distance, speed, hit time, damage (3.9 in the mode), blocking, the stun after a miss and the cooldown are unchanged. The dash still does not use up one of the 3 lightning dashes. **The hidden attacker can be hit and blocked as before**, unlike in the side and back dashes; opponents see only the bolt.
- **Our choices, not approved yet:** all values in `ReplicatedStorage.Effects.Backhand`, and the backhand on a miss or a block.
- **Scripts added:** `ReplicatedStorage.Client.BackhandEffect` (Script, client). **Scripts changed:** `ReplicatedStorage.Client.DashInput`, `DashEffect`, `LightningDashEffect`, `VanishEffect`, `SwipePose` (new `StartFrom` and `GetSwingEnd`; normal punches as before), `ServerScriptService.Combat.DashServer`. The previous versions are in `ServerStorage.Backups.Combat_v144`.
- **Remote added:** `ReplicatedStorage.Remotes.Backhand` (client to server: the body is back; server to the other clients: the character). **Character attribute added:** `LightningForward` (`"Hidden"`, `"Shown"`, not set outside such a dash; written by `DashServer`). **Player attribute added, own client only:** `BackhandAt`. **Instances added:** `ReplicatedStorage.Effects.Backhand`. **Config keys:** none.
- **Tested in Play mode (one player, no simulated delay, real keys):** in the mode, hits from 8, 18, 26 and 28 studs (3.9 damage each, seen 0.05 to 0.18 seconds after the body is back), a blocked dash and misses (stun as before), and a forward dash right after a side lightning dash; without the mode, normal dashes with rocks and wind (3 damage) and a held punch combo (3, 3, 4, 4, arm moves as before). A stun in the middle of the dash, set by a test script. One hit looked at frame by frame in a video from behind. No errors, nothing left behind. 722 instances per backhand, longest frame during the dash 24 ms.
- **Not tested:** what a second player sees (the server's part and the drawing were only tried on their own), simulated delay, a phone, first person, a target that dodges or counters, a forward dash with which the mode ends.
- **Note:** version 145 was not saved by us.
- **Impact:** a script that hides or shows characters should also look at `LightningForward`. An animation in `ReplicatedStorage.Animations.Dash.ForwardHit` replaces the movement of the backhand, but starts when the dash locks on, while the body is still hidden in the mode.

## 2026-12-25 (place version 144): the slam and the uppercut keep their motion and lightning during a dash
- Reported by the owner with a recording: the fourth punch sometimes had no motion and no lightning.
- **Cause:** it was a slam pressed in the air during a side dash. `SlamPose` treated every dash as an interruption and ended the slam at once, although its hit still landed. This was so since the slam got its motion (version 137). `UppercutPose` (version 141) had the same rule.
- **Now:** a dash that is on, or starts, before the attack is over no longer ends the motion or the lightning. A dash that starts later, for example in the landing pose, still ends the motion.
- Looks only: damage, hitboxes and times are unchanged. Punches 1 to 3 and the normal punch 4 were not affected.
- **Scripts changed:** `ReplicatedStorage.Client.SlamPose`, `ReplicatedStorage.Client.UppercutPose`. **Config keys, remotes, attributes:** none. The previous versions are in `ServerStorage.Backups.Combat_v142`.
- **Tested in Play mode (one player, no simulated delay, no target; presses sent by a test script through the real input actions):** the fault was reproduced first (no lightning in a slam during a side dash, a slam with a side dash right after its start, and a slam during a back dash). After the change all three show the full tilt, roll and lightning. A plain slam, a normal punch 4 with and without a side dash, and an uppercut with and without a dash show theirs too. Still pictures of a slam in a side dash. No errors.
- **Not tested:** video at real speed, real keys, a second player, simulated delay. The invisible dashes of lightning mode still hide the motion and lightning of punches, because the attacker is invisible.
- **Note:** version 143 was not saved by us.
- **Impact:** none.

## 2026-12-25 (place version 142): the uppercut turns more slowly and hits later
- Requested by the owner: the turn of version 141 was too fast to see. They agreed to a longer time before the hit.
- **Now:** the uppercut hits 0.35 seconds after its start instead of 0.15. The turn takes 0.35 seconds instead of 0.15, and the hand swipes up from 0.28 to 0.46 seconds. The whole motion takes 0.76 seconds. Punches 1 to 3, the normal punch 4 and the slam keep 0.15.
- **Known, not decided yet:** the stun of punch 3 (`Punch.HitStun`, 0.6 seconds) now ends at the same moment as the uppercut hits. In 14 held combos on the Dummy without delay, the stun ran out first in 2, by 0.02 seconds. In one of those the target was holding block and stopped the uppercut. A late click or network delay makes the gap larger. `HitStun` was not changed.
- **Unchanged rules:** being stunned, knocked down or killed before the hit cancels the uppercut, and there is now more time for it. A block pressed meanwhile goes up after the hit check, and no skill can start. `FinisherRest` (1.5) still counts from the start, so the rest after the hit is 0.2 seconds shorter.
- **Config key added:** `Punch.Uppercut.HitDelay` (0.35). **Attributes** of `ReplicatedStorage.Effects.UppercutSwipe`: `WindUp` 0.06 to 0.08, `TurnTime` 0.15 to 0.35, `SwingDelay` 0.11 to 0.28, `SwingTime` 0.11 to 0.18.
- **Scripts changed:** `ReplicatedStorage.Shared.CombatConfig`, `ServerScriptService.Combat.PunchServer`, `ServerScriptService.Dummy.AttackingDummy` (starts its uppercut earlier, so that its hits keep their rhythm). **Remotes:** none. The previous versions are in `ServerStorage.Backups.Combat_v141`.
- **Tested in Play mode (one player, no simulated delay):** uppercut combos with the mouse button held and with presses sent by a test script (hit 0.35 to 0.37 seconds after the start), the 14 combos above, a normal combo (hit after about 0.16 seconds as before), an uppercut cancelled by a stun, and the attacking dummy through three finishers (its rhythm stayed the same). Still pictures of the sequence. No errors.
- **Not tested:** video at real speed, a real jump key together with punch, a slam after this change, a second player, simulated delay, a dash during the longer wind-up, an uppercut in the air or while walking.
- **Impact:** an uppercut animation needs its contact at 0.35 seconds, not 0.15. Scripts that time an uppercut must use `Punch.Uppercut.HitDelay`.

## 2026-12-25 (place version 141): the uppercut has a motion and lightning
- Requested by the owner, who chose the version with a turn: the attacker dips, turns once around the upright body like a spinning top and swipes up with the right hand out of the turn. Lightning like the other normal attacks.
- **Motion:** 0.06 seconds to dip, one full turn to the left within 0.15 seconds with the right hand low, and from 0.11 to 0.22 seconds the right hand swipes through the front and up past the head while the body stretches. The left hand is in the pocket. Back to normal 0.52 seconds after the start.
- **Lightning:** four ragged bolts follow the right hand around the body and up, with forks, small lightning, and long lightning that bends upwards. The hand stops drawing at the top, and the rest fades in 0.18 seconds. Lightning mode has a stronger version. The rocks and dust where the target lands are unchanged.
- Looks only: damage, hitbox, hit time (0.15 seconds), launch height and time on the ground are unchanged. The attacker is not locked for longer.
- **Our choices, not approved yet:** all values, the direction of the turn, the left hand in the pocket, the stronger version in lightning mode.
- **Scripts added:** `ReplicatedStorage.Client.UppercutPose` (ModuleScript), `ReplicatedStorage.Client.UppercutEffect` (Script, client), `ReplicatedStorage.Client.HandLightning` (ModuleScript: the drawing code that was in `SlamEffect`, now shared by the slam and the uppercut). **Scripts changed:** `ReplicatedStorage.Client.SlamEffect` (uses `HandLightning`; same look), `ReplicatedStorage.Client.SwipePose` (`Restore` and `Update` include the uppercut), `ServerScriptService.Combat.PunchHit` (`PlayAnimation` fires the new remote for an uppercut). The previous versions are in `ServerStorage.Backups.Combat_v140`.
- **Remote added:** `ReplicatedStorage.Remotes.UppercutSwipe` (server to all clients: attacker character). **Instances added:** `ReplicatedStorage.Effects.UppercutSwipe`, `ReplicatedStorage.Effects.UppercutSwipeLightning`; attributes in `systems/visual-effects.md`. **Config keys, character attributes:** none.
- **Tested in Play mode (one player, no simulated delay):** on the Dummy, a combo with the mouse button really held and jump held by a test script (damage 3, 3, 4, 4; hit 0.17 seconds after the start as measured, like the punches before it; target thrown up about 12 studs and down for 2.2 seconds; its rocks still appear), and three punches with a slam (3, 3, 4, 4; down for 2 seconds; look as before). Started by a test script, looks only: an uppercut with the attribute `Mode` set, and one cut short by a stun. Still pictures of each sequence. No errors, nothing left behind. 503 parts per uppercut (673 in the mode).
- **Not tested:** video of the movement at real speed, a real jump key together with punch, a second player, simulated delay, a phone, an uppercut in the air, through a block or while walking, a Volt Rush right after it, a real animation in the slot `Uppercut`.
- **Impact:** none for scripts that already call `SwipePose.Restore()` and `SwipePose.Update()`. A real animation in `ReplicatedStorage.Animations.Punch.Uppercut` replaces the motion without a code change; the lightning then follows the hand of that animation. The slam and the uppercut share the limit of 6 effects on screen. The lightning parts are now in `Workspace.HandLightning` instead of `Workspace.SlamEffects`.

## 2026-12-25 (place version 140): slam lightning only during the attack, small rocks at the landing
- Requested by the owner: the electricity stayed on the hand until the landing. It should stand out only during the attack; a few small rocks are enough when the attacker lands.
- **Now:** the right hand draws lightning until the arm has come down (200 degrees of the roll, about 0.2 seconds after the start). It fades in 0.18 seconds, and what is left at the landing disappears at once. The lightning over the ground is gone; six small rocks scatter where the hand lands instead. In lightning mode the same, with the stronger lightning. The electricity on the arms and legs in that mode is separate and stays.
- Unchanged: the motion, the rocks, pebbles and dust where the target lands, damage, hitboxes and all times of the attack.
- **Our choices, not approved yet:** all values.
- **Scripts changed:** `ReplicatedStorage.Client.SlamEffect`, `ReplicatedStorage.Client.GroundImpact` (can now also play an effect at a place). **Instances added:** `ReplicatedStorage.Client.GroundImpact.PlayAt` (BindableEvent), `ReplicatedStorage.Effects.SlamLanding`. **Attributes** of `ReplicatedStorage.Effects.SlamSwipe` and `SlamSwipeLightning`: `FadeTime` 0.42 to 0.18 and 0.5 to 0.22, `AttackAngle` (200) added to the first, `GroundTime` and `GroundLength` removed. **Config keys, remotes:** none. The previous versions are in `ServerStorage.Backups.Combat_v139`.
- **Tested in Play mode (one player, no simulated delay):** three punches and a slam on the Dummy with real mouse input, the jump started by a test script (damage 3, 3, 4, 4; hit 0.15 seconds after the start; target down for 2 seconds; its rocks still appear). Started by a test script, looks only: a slam on the ground with the attribute `Mode` set, and one cut short by a stun (no small rocks). Still pictures of the sequence from behind. No errors, nothing left behind.
- **Not tested:** video of the movement at real speed, a second player, simulated delay, a phone, slams on slopes or from high places.
- **Impact:** none. Client scripts can use `PlayAt` for rocks at any place, see `systems/visual-effects.md`.

## 2026-12-25 (place version 139): the slam rolls around the body's own axis
- Requested by the owner: no flip. The body stays tipped as in the drawing and turns around its own long axis, the line from the head to the hips, until it reaches the ground, and then lands normally.
- **Now:** the attacker tips 70 degrees to the left with the right arm up and stays tipped while rolling once around that line. The roll itself brings the right arm down in front for the hit, and the lightning follows the hand around the body. Then the body straightens and lands with the right hand on the ground. This replaces the cartwheel of version 138.
- The landing is simpler: the left arm stays low, and the hand is on the ground for 0.16 seconds instead of 0.24.
- Looks only. Damage, hitboxes, hit time and all other rules are unchanged.
- **Our choices, not approved yet:** the direction of the roll (right arm down in front), the simpler landing pose, all values.
- **Scripts changed:** `ReplicatedStorage.Client.SlamPose`, `ReplicatedStorage.Client.SlamEffect` (a comment only). **Attributes** of `ReplicatedStorage.Effects.SlamSwipe`: `TurnDelay` 0.14 to 0.06, `LandHold` 0.24 to 0.16, `SwingTime` removed. **Config keys, remotes:** none. The previous versions are in `ServerStorage.Backups.Combat_v138`.
- **Tested in Play mode (one player, no simulated delay):** three punches and a slam on the Dummy with real mouse input, the jump started by a test script (damage 3, 3, 4, 4; hit 0.15 seconds after the start; target down for 2 seconds), and a slam on the ground started by a test script. The tilt stayed at 70 degrees during the roll. Still pictures of the whole sequence from behind. No errors, nothing left behind.
- **Not tested:** video of the movement at real speed, and everything listed as not tested for version 137. The look in lightning mode and a slam cut short were not tried again.
- **Known:** a foot can dip into the ground for a moment at the landing.
- **Impact:** none.

## 2026-12-25 (place version 138): the slam turns like a cartwheel
- Requested by the owner: the turn of version 137 was around the wrong axis. The body should turn in the plane of the drawing.
- **Now:** the body tips over to the left, the right arm hammers down for the hit, and the body goes on tipping the same way, over the head, until it is upright again, like a cartwheel seen from behind. Then it lands on the right hand as before. After the hit the right arm swings out to the side, in one line with the left one, so the lightning runs in a circle around the body. In version 137 it turned around an upright axis.
- Looks only. Times, lightning values, damage, hitboxes and all other rules are unchanged.
- **Our choice, not approved yet:** the direction, to the left as seen from behind.
- **Scripts changed:** `ReplicatedStorage.Client.SlamPose`, `ReplicatedStorage.Client.SlamEffect` (a comment only). **Config keys, remotes, attributes:** none added; `Tilt` of `ReplicatedStorage.Effects.SlamSwipe` is now also where the turn begins, and the hop and the turn times count for the rest of the circle. The previous versions are in `ServerStorage.Backups.Combat_v137`.
- **Tested in Play mode (one player, no simulated delay):** three punches and a slam on the Dummy with real mouse input, the jump started by a test script (damage 3, 3, 4, 4; hit 0.15 seconds after the start; target down for 2 seconds), and a slam on the ground started by a test script. Still pictures of the whole sequence from behind. No errors, nothing left behind.
- **Not tested:** video of the movement at real speed, and everything listed as not tested for version 137. The look in lightning mode and a slam cut short were not tried again.
- **Impact:** none.

## 2026-12-25 (place version 137): the slam has a motion and lightning, and punch 4 is stronger to look at
- Requested by the owner, with a drawing: in the slam the attacker tips over sideways in the air, hammers down, turns once all the way round and lands with the right hand on the ground, with an effect that follows the hand. The slam and the normal punch 4 should both have more of an effect than punches 1 to 3.
- **Slam, motion:** 0.08 seconds to tip 70 degrees to the left with the right arm up, the arm hammers down until the hit, then the body turns 360 degrees around an upright axis while it falls. It lands low on the right hand and stands up again. The whole motion takes about 0.9 seconds after a press near the top of a jump and longer after an early press.
- **Slam, lightning:** four ragged bolts follow the right hand on its whole way, with forks, small and long lightning around them. Where the hand lands, bolts run over the ground for 0.35 seconds. The rocks, pebbles and dust where the target lands are unchanged.
- **Normal punch 4:** more and thicker bolts, more small lightning, five long bolts, a brighter light and a slower fade. Punches 1 to 3 are unchanged.
- **Lightning mode:** the slam and punch 4 each have a still stronger version.
- Looks only: damage, hitboxes, hit time, rest and time on the ground are unchanged. The attacker is not locked for longer.
- **Our choices, not approved yet:** all values, the direction of the turn, the bolts over the ground, the stronger slam in lightning mode, and that the red line in the drawing is the axis of the turn.
- **Scripts added:** `ReplicatedStorage.Client.SlamPose` (ModuleScript), `ReplicatedStorage.Client.SlamEffect` (Script, client). **Scripts changed:** `ServerScriptService.Combat.PunchHit` (`PlayAnimation` fires the new remote for a slam), `ReplicatedStorage.Client.SwipePose` (`Restore` and `Update` include the slam), `ReplicatedStorage.Client.SwipeEffect` (one punch can have its own values). The previous versions are in `ServerStorage.Backups.Combat_v135`.
- **Remote added:** `ReplicatedStorage.Remotes.SlamSwipe` (server to all clients: attacker character). **Instances added:** `ReplicatedStorage.Effects.SlamSwipe`, `ReplicatedStorage.Effects.SlamSwipeLightning`, `ReplicatedStorage.Effects.SwipeLightning.Swipe4`, new attributes and a `Light` in `ReplicatedStorage.Effects.Swipe.Swipe4`; see `systems/visual-effects.md`. **Config keys, character attributes:** none.
- **Tested in Play mode (one player, no simulated delay):** on the Dummy with real mouse input: a held combo (damage 3, 3, 4, 4) and three punches with a slam (3, 3, 4, 4; hit 0.15 seconds after the start, target down for 2 seconds). The jump itself was started by a test script. Started by a test script, looks only: slams early in a jump, near the ground and on the ground, a slam cut short by a stun, and the versions for lightning mode with the attribute `Mode` set by script. Still pictures of the whole sequence from behind. No errors, nothing left behind. 503 parts per slam (673 in the mode), 426 per punch 4 (552 in the mode); longest frame 35 ms, including the work of the test itself.
- **Not tested:** video of the movement at real speed, a second player, simulated delay, a phone (lower `ArcCount`, `ClawCount` and `StrikeCount` if it is slow), slams from high places or on slopes, shift lock, first person, a slam through a block, a dash or skill during the landing, a real animation in the slot `Slam`.
- **Note:** version 136 was not saved by us.
- **Impact:** none for scripts that already call `SwipePose.Restore()` and `SwipePose.Update()`. A real animation in `ReplicatedStorage.Animations.Punch.Slam` replaces the motion without a code change; the lightning then follows the hand of that animation.

## 2026-12-25 (place version 135): stronger swipe effect in lightning mode
- Requested by the owner: a normal attack that has the 30 % damage bonus of the `R` mode gets more of an effect than usual.
- **Now:** while the mode is on, the swipe of punches 1 to 4 has more and thicker bolts, more forks and small lightning around it, a brighter light, a slower fade, and long lightning that shoots outwards. The eighth punch that hits ends the mode, so the next swipe looks normal again. Looks only: damage, timing, hitboxes and the movement of the body are unchanged, and so is the swipe outside the mode.
- **Details:** every swipe in the mode shows it, also one that misses or is blocked, although such a punch does not use up one of the 8. The slam, the uppercut and the forward dash get the bonus too, but still have no swipe, because the owner mentioned only the normal attack.
- **Our choices, not approved yet:** all values, and the same blue-white as the normal swipe.
- **Script changed:** `ReplicatedStorage.Client.SwipeEffect`. **Instances added:** `ReplicatedStorage.Effects.SwipeLightning` with its attributes, see `systems/visual-effects.md`. **Config keys, remotes, character attributes:** none; it reads the existing attribute `Mode`. The previous script is in `ServerStorage.Backups.Combat_v134`.
- **Tested in Play mode (one player, no simulated delay):** with real input on the Dummy: a combo without the mode (damage 3, 3, 4, 4, normal look), then `R` and two combos (3.9, 3.9, 5.2, 5.2 each, strong look for all 8), then normal swipes again. Hits land about 0.15 seconds after the swipe starts, as before. Still pictures from behind; for these the attribute `Mode` was set by a test script. No errors, nothing left behind. About 410 parts per swipe instead of 226; average frame time on the PC unchanged, longest frame 29 ms.
- **Not tested:** a second player, several attackers in the mode at once, simulated delay, a phone (lower `ArcCount` and `BranchCount` if it is slow), blocked punches in the mode, video of the movement.
- **Impact:** none.

## 2026-12-25 (place version 134): electricity on the arms and legs in lightning mode
- Requested by the owner: while the mode of `R` is on, electricity clings to the arms and legs. Nothing for the moment `R` is pressed yet. This is a first version that the owner will adjust.
- **Now:** ragged bolts crawl over both arms and both legs and small sparks jump off, from when the mode turns on (after the 0.6 seconds of standing still) until it ends for any reason. Then they fade in 0.2 seconds. They disappear with the body during lightning dashes. Looks only; the rules of the mode are unchanged.
- **Our choices, not approved yet:** the same blue-white as the swipe, a weak flickering light around the character, and all values.
- **Script added:** `ReplicatedStorage.Client.LightningLimbs` (Script, client). **Instances added:** `ReplicatedStorage.Effects.LightningLimbs` with its attributes, see `systems/visual-effects.md`. **Config keys, remotes, character attributes:** none; it reads the existing attribute `Mode`.
- **Tested in Play mode (one player, no simulated delay):** with real keys: `R`, walking, a left, a back and a right lightning dash (no electricity while the body is hidden, gone after the third), ending by using skill 3, and ending when the 20 seconds ran out. With the attribute set by a test script: death and the look in still pictures from several sides. No errors, nothing left behind. 416 parts for one character and no measurable change in frame time on the PC. The final script differs from the one in these tests only in default values that the attributes override; it was checked once more with the attribute set by a test script.
- **Not tested:** how it looks to a second player, the dashes seen by others, several players in the mode at once, a phone (lower `BoltCount` and `ArcCount` if it is slow), first person, ending by the automatic dodge or the eighth punch, punches and block in the mode, video of the movement.
- **Note:** version 133 has the same effect; version 132 appeared without a save by us.
- **Impact:** none.

## 2026-12-25 (place version 131): the swipe is raw electricity instead of clear claw marks
- Requested by the owner: version 129 looked too much like a drawn claw. It should look like electricity without such a clear shape, with lightning scattered around.
- **Now:** three ragged bolts follow the hand. Each starts, ends and lies somewhere else in every swipe, is uneven in thickness, has gaps and forks, and breaks apart while it fades. Up to 16 small bolts flicker in the air around the swipe. Looks only; the movement of the body, damage, timing and hitboxes are unchanged.
- **Script changed:** `ReplicatedStorage.Client.SwipeEffect`. **Attributes** on `ReplicatedStorage.Effects.Swipe`: new `Gaps` (0.07), `BranchCount` (7), `ArcCount` (16), `ArcSpread` (2.2), `ArcLength` (1.8); removed `SparkCount`; changed `ClawCount` 4 to 3, `ClawSpacing` 0.75 to 0.8, `ClawWidth` 0.16 to 0.11, `GlowWidth` 0.42 to 0.3, `Jitter` 0.12 to 0.34, `FadeTime` 0.22 to 0.28. All provisional. **Config keys, remotes:** none. The previous script and values are in `ServerStorage.Backups.Combat_v129`.
- **Tested in Play mode (one player, no simulated delay):** held combos with real input on the Dummy (damage 3, 3, 4, 4) and while walking, looked at in video frames. No errors, nothing left behind. At most 452 parts at once with one attacker, and no measurable change in frame time on the PC.
- **Not tested:** several attackers at once, a phone (there are more parts than before; lower `ArcCount` if it is slow), and everything listed as not tested for version 129.
- **Note:** version 130 appeared without a save by us.
- **Impact:** none.

## 2026-12-25 (place version 129): normal punches are swipes with electric claws
- Requested by the owner: an electric effect for the normal attack that looks like claws, done with one hand, as a swipe instead of a punch.
- **Now:** punches 1 to 4 swipe with the right hand, and four jagged claw marks of lightning follow the hand and fade. Sparks play around the hand, and the surroundings light up. The left arm and the legs go on standing or walking, so the left hand stays in the pocket. Looks only: damage, timing, hitboxes and chain rules are unchanged.
- **Our choices, not approved yet:** each punch swipes in another direction (down to the left, back up to the right, level to the left, straight down with marks 25 % larger); the dummies that punch show it too.
- **Unchanged:** the slam and the uppercut have no swipe and no claws, and still no motion of their own. Neither has the punch of the forward dash.
- **Scripts added:** `ReplicatedStorage.Client.SwipePose` (ModuleScript), `ReplicatedStorage.Client.SwipeEffect` (Script, client). **Scripts changed:** `ServerScriptService.Combat.PunchHit` (`PlayAnimation` fires the new remote), `ReplicatedStorage.Client.MovementAnimation` and `StarterPlayer.StarterPlayerScripts.TGBStandingIdle` (which we did not make). The last two go on during a swipe instead of stopping at `Punching`, and call `SwipePose.Restore` and `SwipePose.Update`. The previous versions are in `ServerStorage.Backups.Combat_v128`.
- **Remote added:** `ReplicatedStorage.Remotes.PunchSwipe` (server to all clients: attacker character, punch 1 to 4). **Instances added:** `ReplicatedStorage.Effects.Swipe` with its attributes, see `systems/visual-effects.md`. **Config keys, character attributes:** none.
- **Tested in Play mode (one player, no simulated delay):** a held combo on the Dummy with real mouse input (damage 3, 3, 4, 4; hits 0.16 to 0.17 seconds after each punch starts, as before), a combo while walking, the Attack Dummy's punches 1 to 4, one punch into the Block Dummy, an uppercut with real input, a slam started by a test script (both without claws). Video frames looked at. No errors, and no parts left behind.
- **Not tested:** a second player, simulated delay, a phone, the Counter Dummy, lightning mode, punches during dashes, skills started during a swipe, being hit during a swipe, a real punch animation in the slots, other avatars.
- **Impact:** a script that writes the arm, torso, neck or hip joints of a standing or walking character must call `SwipePose.Restore()` before and `SwipePose.Update()` after it writes, or it hides the swipe. When a real animation is put into `Punch1` to `Punch4`, the swipe pose of that punch switches off by itself and the claws stay.

## 2026-12-25 (place version 128): arms closer to the body in the jump
- Requested by the owner: the arms spread too wide in the jump.
- **Now:** the sideways angles of both arms going up, coming down and landing are 60 % of what they were (the widest was 45 degrees and is now 27). How high the arms go, the legs and the jump height are unchanged. Looks only.
- **Script changed:** `ReplicatedStorage.Client.MovementPose` (only `Jump`). **New attribute** on `ReplicatedStorage.Effects.Movement.Jump`: `ArmSpread` (0.6; 1 is the old width). **Config keys, remotes:** none. The previous script and values are in `ServerStorage.Backups.Combat_v127`.
- **Tested in Play mode (one player, no simulated delay):** video of jumps while walking and from standing still, from the front and the back, compared with the old width. With real keys: jump from standing, walking and running. No errors.
- **Not tested:** long falls, other avatars and outfits, attacks and skills in the air, a second player, a phone.
- **Impact:** none.

## 2026-12-25 (place version 127): the arm with the hand in the pocket swings a little
- Requested by the owner: the walk looked odd because the hand in the pocket did not move at all.
- **Now:** the left arm keeps a quarter of its normal swing, in time with the steps and opposite to the right arm. The hand stays at the pocket and moves about 0.25 studs to the front and back. The right arm, the torso, the run and the speeds are unchanged. Looks only.
- **Scripts changed:** `ReplicatedStorage.Client.MovementPose` (`Build`; type `Direction` has the new fields `pocketSwing` and `pocketPivot`) and `ReplicatedStorage.Client.MovementAnimation` (reads the two attributes). **New attributes** on `ReplicatedStorage.Effects.Movement.Pocket`: `Swing` (0.25) and `SwingPivot` (1.2). **Config keys, remotes:** none. The previous scripts and values are in `ServerStorage.Backups.Combat_v125`.
- **Tested in Play mode (one player, no simulated delay):** video of walking from the left side, the front left, the front and the back left; the arm turns at most 3.1 degrees per frame. With real keys: walk, jump, run mode on and off, block and stop. No errors.
- **Not tested:** other avatars and outfits, attacks and skills after this change, a second player, a phone.
- **Impact:** none. A script that calls `MovementPose.Build` itself must pass the two new fields; only `MovementAnimation` does so now.

## 2026-12-25 (place version 125): pocket hand further out
- Requested by the owner: the hand in the pocket sank into the body completely; the front-to-back position was right.
- **Now:** the arm, the wrist and the back of the hand are visible beside the jacket, and only the fingers are inside. The front-to-back position is unchanged. Looks only.
- **Attributes changed** on `ReplicatedStorage.Effects.Movement.Pocket`: `Side` 0.45 to 0.72, `Down` 0.74 to 0.82. **Script changed:** `ReplicatedStorage.Client.MovementPose` (only the default values in `Pocket`, the same as the attributes). **Config keys, remotes:** none.
- **Tested in Play mode (one player, no simulated delay):** close-up video of walking from the left side, the front left, the front and the back left; `Side` 0.65, 0.8 and 1.0 were compared too (from 0.8 up the open fingers show). With real keys: walk, jump, run mode on and off, block and stop. No errors.
- **Not tested:** other avatars and outfits, attacks and skills after this change, a second player, a phone.
- **Impact:** none.

## 2026-12-25 (place version 123): no fingertip below the jacket
- Correction of version 122: a close look showed a speck of the fingertip at the hem of the jacket while the left leg swings back. The hand is now 0.1 studs higher.
- **Attribute changed:** `Down` on `ReplicatedStorage.Effects.Movement.Pocket`, 0.84 to 0.74. **Script changed:** `ReplicatedStorage.Client.MovementPose` (only the default values in `Pocket`, now the same as the attributes). **Config keys, remotes:** none.
- **Tested in Play mode (one player, no simulated delay):** 36 close-up video frames of walking from the left side, the front left, the front and the back left: nothing pokes out. No errors.
- **Not tested:** the same as for version 122.
- **Impact:** none.

## 2026-12-25 (place version 122): hand in the pocket further back
- Requested by the owner: the hand in the pocket was too far to the front and did not look like a hand in a pocket.
- **Now:** the forearm lies further back along the side of the body and more of it is visible, and the hand goes in at the hem of the jacket. Before, the arm went into the belly, so it looked cut off. Looks only; the right arm, the run and the speeds are unchanged.
- **Script changed:** `ReplicatedStorage.Client.MovementPose` (only `Pocket`). **Attributes** on `ReplicatedStorage.Effects.Movement.Pocket`: `Side` (0.45), `Down` (0.84), `Back` (0.32) and `ShoulderBack` (0.1) replace `Forward`, `In`, `Down` (0.27) and `Shift`. The previous scripts and values are in `ServerStorage.Backups.Combat_v120`. **Config keys, remotes:** none.
- **Tested in Play mode (one player, no simulated delay):** walking looked at in video frames from the left side, the front left, the front and the back left, with the back accessory hidden: the hand does not poke out. With real keys: walking, a jump, run mode on and off, stopping, walking right and backwards with shift lock; no errors.
- **Not tested:** avatars with other arms, trousers or bulky clothing (the hand could show), block, attacks and skills after this change, a second player, a real phone, simulated delay, a live (published) server.
- **Note:** version 121 appeared without a save by us.
- **Impact:** none.

## 2026-12-25 (place version 120): left hand in the pocket while walking
- Requested by the owner: while walking, not running, the left hand is in the pocket and the right arm moves as before.
- **Now:** at walking speed (16 and slower) the left arm stays at the body with its hand in the pocket. In run mode (24) both arms swing as before. Looks only.
- **Our choices, not approved yet:** the hand also stays in the pocket when walking sideways and backwards; it comes out for a jump and goes back in after landing; when stopping it goes straight to the standing pose. Attacks and block are unchanged, there both arms move as before.
- **Scripts changed:** `ReplicatedStorage.Client.MovementPose` (an 11th number in every pose, `POCKET`; the new function `Pocket`; the field `pocket` in the type `Direction`), `ReplicatedStorage.Client.MovementAnimation`. The previous scripts are in `ServerStorage.Backups.Combat_v119`.
- **Instance added:** `ReplicatedStorage.Effects.Movement.Pocket` with the attributes `Forward`, `In`, `Down`, `Shift`. **Attribute added:** `Pocket` on `Slow`, `Walk` (1) and `Run` (0). **Config keys, remotes:** none.
- **Tested in Play mode (one player, no simulated delay):** walking looked at in video frames from the front left, the left side and the back left: the hand does not poke out. With real keys: walking, stopping, a jump, run mode on and off, walking right and backwards with shift lock, block; no errors.
- **Not tested:** avatars with other arms, trousers or bulky clothing (the hand could show), a thumbstick barely moved, attacks and skills after this change, a second player, a real phone, simulated delay, a live (published) server.
- **Impact:** code that builds its own pose for `MovementPose` needs 11 numbers, and `MovementPose.Build` needs `pocket` in the direction (only `MovementAnimation` does so today).

## 2026-12-25 (place version 119): the head moves with the body
- Reported by the owner with a recording: the head looked odd while walking and running.
- **Cause:** the head was held almost still. While running the body leans 30 to 43 degrees and twists with the arms, but the head only nodded 9 to 13 degrees and did not twist or tilt at all, so it seemed to float above the body.
- **Now:** the head follows half of the body's lean, twist and tilt and still mostly looks ahead: about 15 to 21 degrees of nodding while running, and up to about 11 degrees left and right. This also applies to the stop, the jump and the landing. Looks only.
- **Our choice, not approved yet:** the share, one half.
- **Scripts changed:** `ReplicatedStorage.Client.MovementPose` (`Build`, and the new field `head` in the type `Direction`), `ReplicatedStorage.Client.MovementAnimation` (passes it on). **Attribute added:** `HeadFollow` (0.5) on `ReplicatedStorage.Effects.Movement`. The previous scripts are in `ServerStorage.Backups.Combat_v118`. **Config keys, remotes:** none.
- **Tested in Play mode (one player, no simulated delay, real key presses):** walking, running, a jump while running, stopping, and running left and backwards with shift lock; angles measured in every frame and 20 frames of a video looked at; no errors.
- **Not tested:** other values of `HeadFollow`, large hats or hair, attacks and skills after this change, a second player, a real phone, simulated delay, a live (published) server.
- **Impact:** code that calls `MovementPose.Build` must now also set `head` in the direction (only `MovementAnimation` does so today).

## 2026-12-25 (place version 118): walking and running no longer stutter
- Reported by the owner with a recording: walking and running looked jerky.
- **Cause:** the timing of the poses, not the frame rate (steady 60 frames per second) and not another animation. Copied from the reference clip, each pose was held for up to about 8 frames and then snapped to the next: at 24 studs per second a leg jumped up to 38 degrees in one frame, and the body dropped from 43 to 18 degrees and back within about 8 frames, twice per cycle.
- **Now:** legs, arms, body and hips move in even waves. The widest leg and arm positions, the greatest lean, the step length and the real speed are the same as before. Largest change in one frame while running: leg 15 instead of 38 degrees, body 2.5 instead of 11.5, arm 21 instead of 33 (calculated at 60 frames per second).
- **Our choices, not approved yet:** the body straightens less between steps than in the clip (to 30 instead of 18 degrees while running), because the full movement is what jerked.
- **Script changed:** `ReplicatedStorage.Client.MovementPose` (only `Bake`). **Attributes changed** in `ReplicatedStorage.Effects.Movement`: `LeanUpright` (`Slow` 2 to 3, `Walk` 8 to 14, `Run` 18 to 30) and `Snap` (0.7 to 0.4, 1.1 to 0.5, 1.7 to 0.7). The previous script and values are in `ServerStorage.Backups.Combat_v116`. **Config keys, remotes:** none.
- **Tested in Play mode (one player, no simulated delay, real key presses):** walking and running measured frame by frame and looked at in consecutive video frames; the planted foot slides about 3 to 4 studs per second (median). Run mode, a jump while running, stopping, and with the shift lock key pressed left, backwards, a block and a back dash: speeds as before (16, 24, 8 while blocking), no errors.
- **Not tested:** how sideways, backwards, the jump and the stop look (only that they run without errors; the stop and jump poses were not changed), a second player, a real phone, slopes and stairs, simulated delay, a live (published) server.
- **Note:** version 117 appeared without a save by us.
- **Impact:** none.

## 2026-12-25 (place version 116): walking, running, stopping and jumping
- Requested by the owner: movement like in a reference clip, made directly in Studio.
- **Now:** players have their own walk, run, stop, jump and landing, also sideways and backwards. The run leans far forward with both arms swinging. Looks only: speed, hitboxes, damage and hit detection are unchanged. Full rules: `systems/movement-animation.md`.
- **Our choices, not approved yet:** all numbers; normal walking (16) looks like the jog of the clip; attacks, block and dashes without an animation still show the default Roblox walk; no slowing steps when stopping, because the character stops at once.
- **Scripts added:** `ReplicatedStorage.Client.MovementAnimation`, `ReplicatedStorage.Client.MovementPose`. **Script changed:** `StarterPlayer.StarterPlayerScripts.TGBStandingIdle`, which we did not make: two lines turn its run off, its standing pose is unchanged. The previous version is in `ServerStorage.Backups.Combat_v113`. In `scripts/` one data name in it is shortened to `Run3`, because it contained what looks like a username.
- **Instances added:** `ReplicatedStorage.Effects.Movement` with its attributes; the empty animation slots `Walk`, `Stop` and `Jump` in `ReplicatedStorage.Animations.Movement`. **Attribute read:** `OldRun` on `TGBStandingIdle` (not set). **Config keys, remotes:** none.
- **Tested in Play mode (one player, no simulated delay):** run mode, jump and stop with real keys; block, back dash, lightning mode with its dash, skills 1 to 4 and a held punch chain with real keys: the run gives way and comes back, no errors; knockdown, death and respawn, caused by a test script.
  The root stays at its height, and the torso stays on the root on the server. While running forward the planted foot slides about 2 of 24 studs per second (median), sideways and backwards about 4. 60 frames per second on the laptop with one player.
  How it looks: pictures of the run, walk, stop, jump, sideways, diagonal and backwards, the main ones compared with stills of the clip. Test ids in the slots `Stop` and `Jump`, and `Enabled` off; Studio showed one message about an empty animation id when the test cleared an id during Play.
- **Not tested:** how it looks to a second player, several players at once, a real phone, shift lock with its key (facing was set by a test script), the slot `Walk`, the slot `Run` with real run mode, slopes and stairs, simulated delay, a live (published) server.
- **Note:** versions 114 and 115 appeared without a save by us.
- **Impact:** a real animation for walking, running, stopping or jumping goes into its slot and replaces that move. A new attack without an animation should set one of the attributes listed in `systems/movement-animation.md`, or the character keeps running during it. Client scripts should not measure from the torso, head or limbs of a moving player.

## 2026-12-25 (place version 113): static and lightning for the dashes of lightning mode
- Requested by the owner: the dash after pressing `R` becomes lightning, clearer than the lightning of skill 4. At the start the body turns into static like an old TV and disappears into lightning; the same at the end.
- **Now:** where a side or back dash of lightning mode starts, a figure of static stands for 0.25 seconds and collapses into a line, like a TV that is turned off. A bright bolt with a blue glow follows the path of the hidden body. At the end static covers the body for 0.25 seconds and thins out. The bolt is 0.4 studs thick plus the glow (skill 4: 0.15, no glow).
- Looks only. Distance, speed, the 0.4 seconds between two dashes and the time the user cannot be hit are unchanged. The static at the end is drawn over a body that can already be hit. The dash is now easy to see for opponents, as the owner asked.
- **Our choices, not approved yet:** the forward dash in lightning mode keeps the rocks and wind. All values are provisional.
- **Script added:** `ReplicatedStorage.Client.LightningDashEffect`. No existing script was changed. **Instances added:** `ReplicatedStorage.Effects.LightningDash` with its attributes, `Bolt`, `Glow`, `Body`, `Light` and `Pixels`. **Config keys, remotes, attributes on characters or players:** none.
- **Tested in Play mode (one player, no simulated delay, real key presses):** dashes right (27 studs) and back (37.5 studs), two back dashes in a row, left, dying during a dash (the body is visible again, nothing left over), the forward dash in the mode (rocks and wind only) and skill 2 (no effect).
  How it looks: screenshots of a side dash, with a test script moving the character. The laptop held 60 frames per second in that loop.
- **Tested only in part:** what other players see. A temporary copy of an earlier version of the script treated the own character as another player's and drew every dash; how that looks was not checked in screenshots.
- **Not tested:** two real players, several lightning dashes at once, a real phone, simulated delay, a live (published) server.
- **Impact:** none for other scripts.

## 2026-12-25 (place version 111): rocks and wind for the dash
- Requested by the owner: rocks lined up along the path of the dash, and wind that follows the player.
- **Now:** small rocks pop up from the ground in two rows, left and right of the path, as the character passes. They sink back after 0.9 seconds. Six pale streaks of wind trail behind the character during the dash. Looks only: distance, speed, timing and hits of the dash are unchanged.
- **Our choices, not approved yet:** all four normal dashes and the escape dash have it. The lightning dashes do not, because the player is invisible and the effect would give them away. The dashes of skills 2 and 4 do not. In the air there is only wind. All values are provisional.
- **Script added:** `ReplicatedStorage.Client.DashEffect`. **Script changed:** `ReplicatedStorage.Client.DashInput` (four lines that set the new attribute). The previous `DashInput` is in `ServerStorage.Backups.Combat_v105`.
- **Instances added:** `ReplicatedStorage.Effects.Dash` with its attributes, `Rocks` and `Wind`. **Attribute added:** `DashVisible` on the Player, own client only. **Config keys, remotes:** none.
- **Tested in Play mode (one player, no simulated delay, real key presses):** the four directions (35, 25, 18 and 18 studs as before), a side dash in a jump (rocks only near the ground), a dash cut short by a knockdown, the escape dash, a forward dash that stops at the Dummy and hits it, a lightning dash and skill 2 (no effect). Nothing was left in Workspace afterwards.
  How it looks: screenshots in each direction, with a test script moving the character. During that loop the laptop held 59 frames per second, against 60 when idle.
- **Tested only in part:** what other players see. A temporary copy of the script treated the own character as another player's; it drew the same effect with slightly fewer rocks (26 instead of 32 for a forward dash).
- **Not tested:** two real players, several players dashing at once, slopes and Terrain, a real phone, simulated delay, a live (published) server.
- **Impact:** none for other scripts. A new kind of dash made in `DashInput` only shows the effect if it sets `DashVisible` too.

## 2026-12-25 (place version 105): dummies no longer freeze at their first knockdown
- Found while testing version 104, not requested by the owner: the first time a dummy was knocked down after starting Play, it stood still for 0.5 to 1.4 seconds on the player's screen before it fell, and the rocks came late or not at all.
- **Cause, as far as we could find:** on the server the dummy falls at once, and neither side drops frames, so it is not the laptop and not our knockdown code.
  Only dummies that were already there when the player joined do it, once each; a dummy spawned afterwards does not. Why the engine shows it late is not known.
- **Fix:** the first time a player comes within 15 studs of a dummy, that player gets its physics for 0.2 seconds, then the server takes it back. Damage and timing are unchanged.
- **Script changed:** `ServerScriptService.Dummy.DummyServer`. The previous version is in `ServerStorage.Backups.Combat_v104`. Config keys, remotes, attributes: none.
- **Tested in three fresh Play sessions (one player, no simulated delay, remotes fired by a test script):** all first knockdowns now show within 0.12 to 0.32 seconds, on all four dummies with the normal punch 4 and on two with a slam and an uppercut; the Attack Dummy still punches the player.
- **Not tested:** two players, whether the same happens with another player's character who has stood still since before you joined, a first hit on a dummy from more than 15 studs away, simulated delay, a live (published) server.
- **Impact:** a dummy's physics can belong to a player for a moment. Knockback from the server still works, because every knockdown takes the physics back first.

## 2026-12-25 (place version 104): rocks when a knocked back target lands
- Requested by the owner: the same rocks for the normal knockback, when the target falls to the ground.
- **Now:** where the target of a normal punch 4 first lands, 10 rocks and a little dust scatter, once. No pebble ring. The slam and the uppercut are unchanged. Looks only.
- **Our choices, not approved yet:** the punch of the forward dash has the rocks too, because it is the same knockback. Throws by skills do not. The values start as a copy of the uppercut's.
- **Script changed:** `Knockback`. The previous version is in `ServerStorage.Backups.Combat_v103`.
- **Instances added:** `ReplicatedStorage.Effects.Knockback`, with its own attributes, `Rocks` and `Burst`. **Remote:** `GroundImpact` now also sends `"Knockback"`. **Config keys:** none.
- **Tested in Play mode (one player and dummies, no simulated delay):** real punch chains (seven, remotes fired by a test script) and one forward dash punch (remote only, without the dash movement).
  With `Knockback` called by a test script: the player as target, a fall from a platform 20 studs up, a slam in the air after a knockback (only the slam's 24 pieces); how it looks, in screenshots.
- **Known limit:** the first knockdown after starting Play is seen about 0.9 seconds late on the client, and once in three tries it was not seen at all, so there were no rocks. The late fall was already there with the slam in version 102. Cause not known, not fixed. See `systems/visual-effects.md`.
- **Not tested:** a target thrown against a wall, a second player, a real phone, simulated delay, a live (published) server.
- **Impact:** none.

## 2026-12-25 (place version 103): rocks when the target of an uppercut lands
- Requested by the owner: rocks for the uppercut too, when the target falls to the ground, but only the inner ones.
- **Now:** where the target lands, 10 rocks and a little dust scatter, once. No pebble ring. Nothing at the launch. The slam looks as before. Looks only.
- **Our choices, not approved yet:** the dust stays with the rocks; the values start as a copy of the slam's. There are no rocks when the target is caught or grabbed in the air by a skill, or gets away with an escape dash. A target slammed out of the air makes only the slam's effect.
- **Scripts changed:** `Knockback`, `ReplicatedStorage.Client.GroundImpact`. The previous `Knockback` is in `ServerStorage.Backups.Combat_v102`; the previous `GroundImpact` is only in this repository (version 102).
- **Instances added:** `ReplicatedStorage.Effects.Uppercut`, with its own attributes, `Rocks` and `Burst`. **Remote:** `GroundImpact` now also sends `"Uppercut"`. **Config keys:** none.
- **Tested in Play mode (one player and dummies, no simulated delay):** two real punch chains ending in an uppercut and one followed by the Volt Rush in the air, which gave no rocks (remotes fired by a test script).
  With `Knockback` called by a test script: the player as target, a dead target, a slam in the air (only the slam's 24 pieces), a target that recovers in the air and one given `Grabbed` in the air (no rocks); how it looks, in screenshots.
- **Not tested:** a real Shock Grab or Storm Field catching the target in the air (in four tries neither reached it, so `Grabbed` was set by hand), the escape dash with its key, a low ceiling, a second player, a real phone, simulated delay, a live (published) server.
- **Impact:** none.

## 2026-12-25 (place version 102): pebbles around the slam rocks
- Requested by the owner: small bits of rock flying up around the outside as well.
- **Now:** 14 pebbles, much smaller than the rocks, fly up in a ring 3 to 4.5 studs around the impact. The 10 rocks and the dust are unchanged. Looks only.
- **Our choices, not approved yet:** all numbers of the pebbles. The limit on screen is now 120 pieces instead of 60, because each impact has 24.
- **Fixed:** the rocks could still fly before the body fell, when a player's screen showed the fall late (seen once, on the first slam after starting Play). They now wait until the body lies. The fix described under version 101 was not enough.
- **Script changed:** `ReplicatedStorage.Client.GroundImpact`. The previous version is in `ServerStorage.Backups.Combat_v101`.
- **Attributes added** on `ReplicatedStorage.Effects.Slam`: `PebbleCount`, `PebbleScale`, `PebbleRadius`, `PebbleSpeed`, `PebbleLift`. **Config keys, remotes:** none.
- **Tested in Play mode (one player and dummies, no simulated delay):** three real punch chains with a slam after the fix (remotes fired by a test script): the rocks came as the body landed. Before the fix, with `Knockback.Slam` called by a test script: a 20-degree slope, a platform 5 studs wide, nine slams at once (120 pieces, about 60 frames per second on the laptop), nothing left over, screenshots.
- **Not tested:** the late fall itself again (it did not come back), a second player, a real phone, simulated delay, Terrain, a target lying on another character, a live (published) server.
- **Impact:** none.

## 2026-12-25 (place version 101): rocks scatter when a slam lands
- Requested by the owner: some rock debris when the slam hits the ground. This is the first effect the owner can edit in Studio without code.
- **Now:** where the target of a slam reaches the ground, 10 small rocks and a little dust scatter and are gone after 1.2 seconds. The rocks take the colour of the ground. Looks only: damage, timing and hit detection are unchanged. Full rules: `systems/visual-effects.md`.
- **Our choices, not approved yet:** all numbers and shapes; no effect on a missed slam; a target slammed in the air makes the rocks when it lands; at most 60 rocks at once and none beyond 200 studs from the camera.
- **Script added:** `ReplicatedStorage.Client.GroundImpact`. **Script changed:** `Knockback`. The previous version is in `ServerStorage.Backups.Combat_v97`.
- **Remote added:** `GroundImpact` (server to clients: effect name, target character). **Instances added:** `ReplicatedStorage.Effects.Slam` with `Rocks` and `Burst`.
- **Attributes added:** on `Effects.Slam`: `RockCount`, `RockScale`, `RockSpeed`, `RockLift`, `RockTime`, `MatchGround`; on its emitter `Dust`: `EmitCount`. **Config keys:** none.
- **Tested in Play mode (one player and dummies, no simulated delay):** a real punch chain ending in a slam (remotes fired by a test script; there the rocks came 0.1 seconds too early, fixed afterwards and checked in the cases below); the Attack Dummy slamming the player; how it looks, in screenshots.
  With `Knockback.Slam` called by a test script: standing, lying and dead targets, after an uppercut, from 60 studs up, on a green Grass platform, a target with `SuperArmor` and one that recovers in the air (no effect, as intended), nine slams at once (60 rocks, no slower than without them on the laptop), nothing left over afterwards.
- **Not tested:** the real punch chain again after that fix, a missed slam (follows from the code), how it looks to a second player, a real phone, simulated delay, Terrain, slopes and platform edges, a target lying on another character, a live (published) server. After the last test only the fallback value of `RockSpeed` in the script was changed to match the attribute.
- **Note:** versions 98 to 100 appeared without a save by us.
- **Impact:** none for other scripts. To add a similar effect to another attack, see `systems/visual-effects.md`.

## 2026-12-25 (place version 97): Volt Counter winds up its final punch
- Requested by the owner: the final hit came too fast, and the user should draw back a fist first.
- **Now:** after the last dash the user reappears 3 studs in front of the attacker (8 before), draws back the right fist for 0.5 seconds and punches. The explosion and the throw come with the punch. The user may act 0.25 seconds after it.
  All that time the attacker stays held, and the user is visible but cannot be hit. Damage, dashes and throw are unchanged.
- **Our choices, not approved yet:** the three numbers and the pose. From the hit that is countered until the user is free it now takes about 2 seconds instead of about 1.4.
- **Placeholder pose:** the new script `SkillPose` moves the joints on every client. It replaces no animation: as soon as `WindUp` or `Explode` in `ReplicatedStorage.Animations.Skills.VoltCounter` has an id, that animation plays instead (lengths in `systems/skills.md`).
- **Scripts added:** `ReplicatedStorage.Client.SkillPose`. **Scripts changed:** `CombatConfig`, `VanishEffect`, `Skills.VoltCounter`. The previous versions are in `ServerStorage.Backups.Combat_v86`.
- **Config keys added** (`Skills.VoltCounter`): `PunchWindUp` 0.5, `PunchHoldTime` 0.25, `PunchDistance` 3. **Animation added:** `WindUp`, with an empty id. **Attributes added:** `SkillPose`, `SkillShown`. **Remotes:** none.
- **Tested in Play mode (one player and dummies, no simulated delay):** 15 damage, of which 5 with the punch; a punch at the user during the wind-up does nothing; `1`, `2` and `3` right after it miss; the attacker dies or leaves, and the user dies, during the wind-up;
  the pose and all attributes are gone afterwards; a bystander; the `4` key against the Attack Dummy; how the pose looks from the side and from behind.
- **Not tested:** how it looks to another player (`SkillShown` only matters there), simulated delay, a real animation in `WindUp`, a live (published) server.
- **Note:** the game also has `StarterPlayer.StarterPlayerScripts.TGBStandingIdle`, which we did not add or change and which has no page here. It poses standing and running players, and stops by itself during skills, so the two do not collide.
- **Impact:** animations for the end of the Volt Counter are now two: `WindUp` and `Explode`. A script that hides characters with `Vanished` must show them while `SkillShown` is set.

## 2026-12-25 (place version 86): Volt Counter dashes more often and throws farther
- Requested by the owner, without numbers: more and faster dashes, and a farther throw so that a combo cannot easily go on.
- **Now:** 8 dashes instead of 5 in the same 1.2 seconds, 1.25 damage each instead of 2, so the total stays 15. The attacker comes to rest about 45 studs away instead of about 18, which is about 50 studs from the user. Bystanders are thrown just as far.
- **Our choices, not approved yet:** the numbers, and that the camera of the user now stays on the attacker during the dashes and glides back at the end. Following the user through 8 dashes would have shaken the view.
- **Fixed:** the user did not always face the attacker at the end, because the turn took longer than the last dash. The skill now also waits for the turn (at most 0.5 seconds, as before for the position).
- **Scripts changed:** `CombatConfig`, `SkillCamera`, `Skills.VoltCounter`. The previous versions are in `ServerStorage.Backups.Combat_v83`.
- **Config keys changed** (`Skills.VoltCounter`): `DashCount` 5 to 8, `DashDamage` 2 to 1.25, `KnockbackSpeed` 35 to 75, `KnockbackLift` 15 to 22, `KnockbackTime` 0.25 to 0.3. **Remote added:** `FocusCamera`. **Attributes:** none.
- **Tested in Play mode (one player and dummies, no simulated delay):** 15 damage; `1`, `2` and `3` used at once on the thrown attacker all miss on open ground; `3` catches one who was thrown against a wall 20 studs away, and one the user has come within 28 studs of while they were still lying;
  a player who was countered was thrown 41 studs; the camera position during the dashes and its return; the `4` key against the Attack Dummy; a bystander.
- **Not tested:** running after the attacker with real keys, a respawn or a leaving attacker while the camera is on them, shift lock, how it looks to another player, simulated delay, a live (published) server.
- **Note:** versions 84 and 85 appeared without a save by us.
- **Impact:** none.

## 2026-12-25 (place version 83): Attack Dummy
- Requested by the owner, who could not try the Volt Counter alone: a dummy that attacks. It stands 40 studs to the right of the plain dummy and punches any player within 7 studs every 1.5 seconds. Full rules: `systems/training-dummy.md`.
- **Our choices, not approved yet:** the position, the range, the rhythm, the red name 0.6 seconds before each hit, that it does not walk, and that its fourth punch is in turn the normal one, a slam and an uppercut.
- **Script added:** `ServerScriptService.Dummy.AttackingDummy`. **Scripts changed:** `CombatConfig`, `DummyServer`. The previous versions are in `ServerStorage.Backups.Combat_v82`.
- **Config keys added:** `Dummy.AttackRange`, `Dummy.AttackInterval`, `Dummy.AttackWarning`. **Remotes:** none. **Attribute value added:** `DummyType` = `"Attack"`. **Instance added:** `Workspace.DummySpawns.DummySpawn4`.
- **Tested in Play mode (one player):** 12 punches in a row with the right damage and rhythm, all three kinds of fourth punch; a player who stays away is left alone; blocking with the `F` key stops it and stuns it for 0.5 seconds; the Volt Counter with the `4` key (15 damage);
  the Volt Counter against its normal fourth punch, slam and uppercut (skill started by a test script), which were not tested in version 82; the return to its place with full health. The other three dummies stand as before.
- **Not tested:** two players near it, killing it, a live (published) server.
- **Impact:** none.

## 2026-12-25 (place version 82): Volt Counter on 4
- Requested by the owner: a counter skill. The user stands in a stance for 1 second. Whoever hits them in it is held while the user, invisible, dashes through them 5 times in 1.2 seconds (2 damage each),
  and is then blown away by an explosion (5 damage, 12 studs, 2 seconds down). People near take half the damage and can block it. Without a hit the user is stunned for 0.5 seconds. 25 seconds of cooldown. Full rules: `systems/skills.md`.
- **What it counters** (chosen by the owner): everything except ultimates and long-range skills. This is a setting of each attack, `Counterable`. Now on: all punches with slam and uppercut, the forward dash, and the skills `1`, `2` and `3`.
- **Our choices, not approved yet:** the name; a countered attack stops completely, also for its other targets; the Volt Counter itself cannot be countered; there is no distance limit, and from behind a wall or from more than 60 studs away the user appears beside the attacker;
  with two attackers only the first is caught, the second counts as a bystander; if the caught attacker dies or leaves, the explosion comes at once; dashes do not stun bystanders, only the explosion knocks them down; bystanders who are lying are not hit;
  a see-through blue ball shows the stance until there is an animation; an attacker with a ForceField or who is held by someone else is stopped but not caught.
- **Scripts added:** `ServerScriptService.Combat.Counter`, `ServerScriptService.Combat.Skills.VoltCounter`.
  **Scripts changed:** `CombatConfig`, `CharacterKits`, `SkillEffects`, `PunchHit`, `DashServer`, `Skills.ShockGrab`, `Skills.VoltRush`, `Skills.StormField`. The previous versions are in `ServerStorage.Backups.Combat_v80`.
- **Config keys added:** everything under `Skills.VoltCounter`; `Punch.Counterable`, `Dash.ForwardCounterable`, and `Counterable` in `Skills.ShockGrab`, `Skills.VoltRush` and `Skills.StormField`.
  **Remote added:** `SkillTrail`. **Attribute added:** `Skill4ReadyAt` (Player).
- **Instances added:** `Inputs.CombatContext.Skill4`, `Animations.Skills.VoltCounter` (`Stance`, `Held`, `Explode`, empty ids), `StarterGui.CombatGui.Skill4Button`.
- **Tested in Play mode (one player and dummies; the `4` key once, otherwise skills started by a test script, no simulated delay):**
  - The player as the user: a countered punch; `1`, `2` and `3` countered, also with a third person in their area; a Storm Field that pulls the user in later, also while its owner is holding someone with `1` or is in a stance of their own; two attackers in the same frame; bystanders and a blocking bystander;
    a wall between the two; a narrow corner; a small platform 30 studs up; both in the air; no hit; two stances facing each other; an attacker with a ForceField; an attack with `Counterable = false`; an attacker who dies or is removed; 22.5 damage with the lightning mode multiplier; a bystander in lightning mode (no dodge).
  - A dummy as the user and the player as the attacker, with real keys: forward dash, `2`, `3` and a punch.
  - A dummy as the user who dies or is removed in the middle: the attacker was let go.
  - In every case nobody stayed held, stunned, invisible or slowed.
- **Not tested:** player against player, how the invisibility looks to another player, simulated delay, a countered slam and uppercut, `4` pressed while really in lightning mode, the escape dash cooldown, the touch button, uneven ground, a live (published) server.
- **Known limits:** the camera follows the user through the five quick dashes. The rules of `1` and `3` let them pick up a target that is lying, so they can also follow a Volt Counter (not measured).
- **Note:** version 81 appeared without a save by us.
- **Impact:** every new attack must call `Counter.Check` before `Block.Check`, and every new skill that may be countered needs `Counterable = true` (`systems/skills.md`). Leave it out for ultimates and projectiles. Animation slots `Animations.Skills.VoltCounter.Stance`, `Explode` (user) and `Held` (attacker), R6.

## 2026-12-25 (place version 80): Storm Field shocks longer and restarts the punch chain
- Requested by the owner, for the Storm Field (`3`): the punch chain restarts as after a Volt Rush, and the shock lasts 2.5 seconds instead of 1.5, so that there is time to punch. The total damage stays 12.
- **Now:** when somebody is caught, the next punch is punch 1 and the rest after punch 4 does not apply. A miss does not restart the chain. The damage is 10 shocks of 1.2 instead of 6 of 2; latecomers still take only the shocks that are left.
- **Scripts changed:** `CombatConfig`, `Skills.StormField`. The previous versions are in `ServerStorage.Backups.Combat_v77`. **Config keys changed** (`Skills.StormField`): `ShockTime` 1.5 to 2.5, `ShockTicks` 6 to 10.
  **Remotes and attributes:** none added; `StormField` now also sets `RestartPunchChain`.
- **Tested in Play mode (one player and a dummy, remotes fired by a test script, no simulated delay):** 12 damage in total; all 4 punches hit before the fling when walking up first, 3 when punching while walking up; no waiting after punch 4 when `3` follows it;
  a miss does not restart the chain; two full combos, 62 and 70 damage (the most measured before was 52, with fewer punches). The combos are in `systems/skills.md`.
- **Not tested:** latecomers and lightning mode with the new times, and the same as in version 77.
- **Note:** versions 78 and 79 appeared without a save by us.
- **Impact:** the `Held` animation of the Storm Field now loops for 2.8 seconds.

## 2026-12-25 (place version 77): Storm Field on 3
- Requested by the owner: a skill that pulls everyone in an area like the Shock Grab's to a place ahead, keeps them floating and shocked for 1.5 seconds, and flings them apart.
  The user can move and hit them meanwhile, nobody else can, and whoever comes near is pulled in too. 12 damage, 20 seconds of cooldown, 0.4 seconds of wind-up. Full rules: `systems/skills.md`.
- **Float height:** first 12 studs, as high as an uppercut. The owner found that too high to punch, so it is now 4. The uppercut is unchanged.
- **Our choices, not approved yet:** the name; latecomers are caught within 8 studs, not in the last 0.3 seconds, and blocking towards the user or the field prevents it; a floating target takes damage from the user's attacks but nothing moves or stuns it
  (so `1` only deals 5 damage to it, and punch 4 does not launch it); hits on the user after the pull do not stop the field; if the user dies or leaves, everybody is let go;
  the user is stunned for 0.5 seconds when somebody blocked and nobody was caught; the fan is 120 degrees wide.
- **Script added:** `ServerScriptService.Combat.Skills.StormField`. **Scripts changed:** `CombatConfig`, `CharacterKits`, `Hitbox`. The previous versions are in `ServerStorage.Backups.Combat_v74`.
- **Function added:** `Hitbox.SetFloating(character, owner?, lift?)`. **Config keys added:** everything under `Skills.StormField`. **Remotes:** none. **Attribute added:** `Skill3ReadyAt` (Player).
- **Instances added:** `Inputs.CombatContext.Skill3`, `Animations.Skills.StormField` (`Cast`, `Held`, empty ids), `StarterGui.CombatGui.Skill3Button`.
- **Tested in Play mode (one player and dummies; the `3` key once, otherwise remotes fired by a test script):**
  - With the final height of 4: one and three targets; walking up and landing four punches from the ground, with the target's body inside the real punch box; a latecomer moving in; use in a jump;
    a combo with `2` and `1` (52 damage); the HUD slot.
  - Only with the earlier height of 12: nine targets; blockers at the start, near the field and letting go of the block; another character's hitbox does not find a floating target; the user hit in the wind-up, hit in the pull, knocked down and killed during the field; targets dying or removed in the air;
    `1` and `2` on floating targets; lightning mode (18 damage); a target with `SuperArmor`; a miss; only a blocker. In all of them everybody came down.
- **Not tested:** player against player, two attackers, a slam or an uppercut on a floating target, simulated delay, walls and ceilings, the touch button, the user leaving the game, the dodge of a floating target in lightning mode, a live (published) server.
- **Known limit:** when used high in the air (tried from 20 studs), it can miss targets on the ground, because the area is only 8 studs high.
- **Note:** versions 75 and 76 appeared during this work without a save by us.
- **Impact:** animation slots `Animations.Skills.StormField.Cast` (user) and `Held` (targets), R6. `Hitbox.GetTargets` can now return a `Grabbed` character to the one attacker who lifted it. Such a target has `SuperArmor`, so stuns and knockback do nothing to it.

## 2026-12-25 (place version 74): Volt Rush wind-up 0.3 seconds
- Requested by the owner: 0.4 seconds left too little time to press `2` in a combo. The punch stun stays at 0.6 seconds.
- **Script changed:** `ReplicatedStorage.Shared.CombatConfig`. **Config key changed:** `Skills.VoltRush.WindUp`, 0.4 to 0.3. Remotes and attributes: none.
- **New time to press `2`:** within about 0.25 seconds of punch 3 hitting (was 0.15), and within about 0.35 seconds of an uppercut hitting (was 0.2).
- **Tested in Play mode (one player and a dummy, remotes fired by a test script, no simulated delay):** after punch 3, `2` pressed 0.24 seconds after the hit connects with the target stunned the whole time; at 0.30 and 0.35 it still hits,
  but the stun ends just before, so a real player could get away. After an uppercut, 0.28, 0.35 and 0.38 seconds connect and 0.45 misses. All follow-up punches landed after every hit.
- **Not tested:** the same as in version 73.
- **Impact:** the `Cast` animation of the Volt Rush has 0.3 seconds before the dash.

## 2026-12-25 (place version 73): Volt Rush goes backward, hits in the air and hides its user
- Requested by the owner, for the Volt Rush (`2`):
  - Holding `S` at the press dashes backward (away from where the camera looks), with the same distance and rules.
  - The hitbox reaches higher, so it hits someone thrown up by an uppercut. Targets lying on the ground are still not hit.
  - The user is invisible and cannot be hit during the dash.
  - The wind-up is 0.4 seconds instead of 0.2. A hit during it still cancels the skill.
- **Our choices, not approved yet:** a target caught in the air is brought down at once, standing and stunned for the normal 1 second, so punches can go on; it gets no get-up protection.
  The rest after punch 4 is waived after a Volt Rush that stunned someone, otherwise the punches after an uppercut would come too late. Going backward, the user keeps facing the way the camera looks.
  `S` together with `A` or `D`, or the thumbstick pulled back, also counts as back.
- **Timing with 0.4 seconds (measured with dummies):** 3 punches, `2`, 3 punches, punch 4 still connects, but `2` must be pressed within about 0.15 seconds of punch 3 hitting (the punch stun is 0.6 seconds).
  After an uppercut, `2` must be pressed within about 0.2 seconds of the hit, or the target has fallen too low.
- **Scripts changed:** `CombatConfig`, `PassThrough`, `SkillInput`, `VanishEffect`, `SkillServer`, `SkillCast`, `Ragdoll`, `Knockback`, `PunchServer`, `Skills.VoltRush`. The previous versions are in `ServerStorage.Backups.Combat_v70`.
- **Config keys** (`Skills.VoltRush`): `WindUp` 0.2 to 0.4; `HitboxHeight` and `HitboxDrop` replaced by `HitboxUp` (14) and `HitboxDown` (10); `AirHeight` (5) added.
- **Remote changed:** `Skill` has an optional second argument, the backward direction (Vector3).
- **Attributes added:** `SkillHidden` and `Uppercut` (character). `Vanished` is now also set by `VoltRush`.
- **Functions changed:** `SkillCast.Freeze(character, defer, look?)`, `Ragdoll.GetUp(character, isUnprotected?)`, `Knockback.Recover(target, isUnprotected?)`, `PassThrough.Start(character, radius, includeLimp?)`; new `Knockback.Drop(target, height, speed)`; skills get `context.Heading`.
- **Tested in Play mode (one player and dummies):** backward with real `S` and `2` keys, with and without shift lock; backward into a blocker (0.5 seconds of stun, no damage); 3 punches, `2`, 3 punches, punch 4;
  uppercut, `2`, 4 punches; both combos also with a simulated mobile connection (about 120 ms ping); a lying target is not hit; the user is found by hitboxes during the wind-up and not during the dash;
  damage 0.35 seconds into the wind-up cancels the skill (health was taken by a test script, not by a punch).
- **Not tested:** player against player, how the invisibility looks to another player, two attackers, touch, a wall behind a backward dash, lightning mode with this version, a live (published) server.
- **Known issue:** dashing over a lying body lifts the user by about 3 studs for a moment.
- **Note:** versions 71 and 72 appeared during this work without a save by us.
- **Impact:** the `Cast` animation of the Volt Rush now has 0.4 seconds before the dash. Code that reads `HitboxHeight` or `HitboxDrop` of the Volt Rush must use the new keys.

## 2026-12-25 (place version 70): Volt Rush on 2
- Requested by the owner, who chose it from three proposals: a skill that continues a combo. After 0.2 seconds the user dashes 25 studs ahead through the first enemy, deals 6 damage,
  stuns it for 1 second without a knockdown and ends up behind it, facing it. 12 seconds of cooldown. A block stops it and stuns the user for 0.5 seconds. Full rules: `systems/skills.md`.
- **Our choices, not approved yet:** the name; the speed (120 studs per second); a hit restarts the punch chain at punch 1, because otherwise the punch after the skill would already be punch 4;
  the camera turns with the user after a hit; lying targets are not hit and targets getting up are not stunned, so the combo cannot be repeated endlessly; walls stop the dash;
  a hit during the wind-up cancels it, as with the Shock Grab.
- **Scripts added:** `ServerScriptService.Combat.Skills.VoltRush`, `ReplicatedStorage.Client.SkillCamera`.
- **Scripts changed:** `CombatConfig`, `CharacterKits`, `SkillCast` (`Freeze` also returns its Attachment), `Hitbox` (the function returned by `ShowAttached` takes `true` to remove the box at once),
  `PunchServer` (restart of the chain). The previous versions are in `ServerStorage.Backups.Combat_v66`.
- **Config keys added:** everything under `Skills.VoltRush`. **Remote added:** `TurnCamera`. **Attributes added:** `RestartPunchChain` (character), `Skill2ReadyAt` (Player).
- **Instances added:** `Inputs.CombatContext.Skill2`, `Animations.Skills.VoltRush` (`Cast`, `Dash`, empty ids), `StarterGui.CombatGui.Skill2Button`.
- **Tested in Play mode (one player and dummies; the `2` key once, otherwise remotes fired by a test script):** 3 punches, `2`, 3 punches, punch 4 with the target stunned the whole time, also with
  shift lock and a slam at the end; the same combo three times with a simulated mobile connection (about 120 ms ping); a miss; a block from the front; a blocker hit from behind; a hit from a jump; a fall from
  high up; a wall in front of and behind the target; two targets in a row; a hit during the wind-up; a lying target and one getting up; 9 damage in lightning mode, which then ended; the HUD slot.
  Some of these ran before the last edits, which changed the hitbox height, how long the server waits for the user to arrive (at most 0.5 seconds) and how long the user passes through others.
- **Not tested:** player against player, a moving target, the uppercut as the end of the combo, being stunned during the dash, two attackers, uneven ground, the touch button, a live (published) server.
- **Note:** versions 67 to 69 appeared during this work without a save by us.
- **Impact:** animation slots `Animations.Skills.VoltRush.Cast` and `Dash` (R6, on the user). A skill that should let a combo go on sets `RestartPunchChain` (`systems/skills.md`).

## 2026-12-25 (place version 66): Skills used in the air let the user fall
- Requested by the owner: whatever skill is pressed in the air, the user must come down to the ground instead of being held in the air. Applies to the Shock Grab (`1`),
  lightning mode (`R`) and every later skill that uses `SkillCast.Freeze`.
- **Now:** the user falls straight down with normal gravity while the skill goes on. Moving, turning and jumping stay blocked. The target held by the Shock Grab
  follows the user's height, so both land. Timings, damage and area size are unchanged.
- **Our choice, not approved yet:** a jump that is still rising ends when the skill starts, so the fall begins at once. Without this the user kept rising during the wind-up
  and the Shock Grab passed over a target on the ground.
- **Scripts changed:** `ServerScriptService.Combat.SkillCast`, `ServerScriptService.Combat.Skills.ShockGrab`, `ReplicatedStorage.Client.SkillInput`.
  The previous versions are in `ServerStorage.Backups.Combat_v63`. **Config keys, remotes and attributes:** none.
- **Tested in Play mode (one player and dummies, simulated keys, positions logged):** `1` in a jump with the nearest dummy held, shocked and thrown (10 damage); `1` from 60 studs up with a held
  dummy, both on the ground after about 1 second and the throw as usual; `R` in a jump while walking: on the ground after about 0.3 seconds, no sideways movement, the mode starts.
  The `R` test, `1` on the ground, and `1` in a jump with a second dummy thrown behind the user were done before the last edit, which only changed how the held target follows.
- **Not tested:** player against player (a held player instead of a dummy), network delay, being hit while falling, uneven ground, the touch button, a live (published) server.
- **Note:** the place was already at version 63 before this work. Versions 62 and 63 are not ours and not documented here; the map then had a piano, a Christmas tree and a model
  "R6 [Dummy]" that we did not add or change. Versions 64 and 65 appeared during this work without a save by us; what made them is not known.
- **Impact:** a new skill must not hold its user in the air. Use `SkillCast.Freeze`, and let anything held near the user follow their height (`systems/skills.md`).

## 2026-12-24 (place version 61): Slower lightning dashes
- Requested by the owner after playing it: the side and back dashes of the lightning mode were too fast.
- **Config key changed:** `Skills.LightningMode.DashSpeedMultiplier` 2 to 1.5. The distance is unchanged, so a side dash now takes 0.3 seconds instead of 0.225 and a back dash 0.4 instead of 0.3.
  The invisible and safe time follows automatically. The interval stays at 0.4 seconds, so two back dashes can now follow each other almost without a break.
- **Script changed:** `ReplicatedStorage.Shared.CombatConfig` only. The previous version is in `ServerStorage.Backups.Combat_v59`. **Remotes and attributes:** none.
- **Tested in Play mode (one player):** one side dash and two back dashes in a row, with distance, time, and the time in which no attack can hit measured.
- **Not tested:** the list under version 58 still applies.
- **Note:** version 60 was saved in the same Team Create session, but not by this change. All documented scripts were compared with `scripts/` afterwards and match.
- **Impact:** none.

## 2026-12-24 (place version 59): Lightning mode lasts 20 seconds
- Requested by the owner after playing it: 10 seconds ended too soon.
- **Config key changed:** `Skills.LightningMode.Duration` 10 to 20. The cooldown stays at 25 seconds from the end of the mode, and so do all other rules and limits.
- **Script changed:** `ReplicatedStorage.Shared.CombatConfig` only. The previous version is in `ServerStorage.Backups.Combat_v58`. **Remotes and attributes:** none.
- **Tested in Play mode (one player):** the mode ends by itself after 20 seconds, the 25-second cooldown starts then, and the HUD slot counts down from 20.
- **Not tested:** the list under version 58 still applies.
- **Impact:** none.

## 2026-12-24 (place version 58): Lightning mode on R
- Requested by the owner. `R` turns on a 10-second mode after standing still for 0.6 seconds. In it: up to 3 side or back dashes that go 50% farther at twice the speed,
  invisible and safe from every attack; 8 punches (or forward dash hits) with 30% more damage; one skill with 50% more damage; a 30% wider block; one automatic dodge that
  stuns the attacker for 0.5 seconds. The third dash, the eighth punch, a skill or the dodge ends it. The cooldown of 25 seconds starts when it ends. Full rules: `systems/lightning-mode.md`.
- **Proposed by us, the owner did not object:** 10 seconds, 25 seconds, the dash distance and speed, the 0.5-second stun.
- **Our choices, not approved yet:** a hit during the 0.6 seconds cancels it and costs the full cooldown; only punches that hit count, once per punch; the slam and uppercut are stronger too;
  the forward dash keeps its normal cooldown; lightning dashes while walking turn run mode on; the damage is exactly 3.9 and 5.2, not rounded to 0.25; the dodge also works
  while stunned or lying; the name "Lightning" on the HUD.
- **Scripts added:** `ServerScriptService.Combat.Skills.LightningMode`, `ServerScriptService.Combat.SkillCast` (moved out of `ShockGrab`), `ReplicatedStorage.Client.VanishEffect`.
- **Scripts changed:** `CombatConfig`, `CharacterKits`, `CombatHud`, `DashInput`, `RunInput`, `SkillInput`, `AttackPose`, `Block`, `DashServer`, `Hitbox`, `PunchHit`, `SkillServer`, `ShockGrab`.
  The previous versions are in `ServerStorage.Backups.Combat_v57`.
- **Config keys added:** everything under `Skills.LightningMode`. **Remote changed:** `Dash` has an optional second argument, `true` for a lightning dash.
- **Attributes added:** `Mode`, `ModeDashesLeft`, `Vanished` (character); `SkillRActiveUntil`, `SkillRReadyAt`, `Vanishing`, `LightningDashAt` (Player).
- **Instances added:** `Inputs.CombatContext.SkillR`, `Animations.Skills.LightningMode.Activate` (empty id), `StarterGui.CombatGui.SkillRButton`.
- **Tested in Play mode (one player and dummies; simulated keys and clicks):** turning it on, standing still, `R` again during the mode, the end by time and by death, the cooldown after both and
  after respawning; a hit in the wind-up; `R` while knocked down; three lightning dashes with the distances measured, one during the normal side cooldown, one pressed too early, a normal
  dash right after the third, one against a thin wall; no hit found during a dash; a forward dash plus seven punches ending the mode, with one miss in between; the Shock Grab with
  one held (15) and one other (7.5); the HUD slot. With a test script that made a dummy punch the player: the dodge against punches 1, 3 and 4, slam and uppercut, a second hit at the
  same moment, a slam while lying, block angles 0, 110 and 125 degrees in the mode and 85 and 95 without it, a slam into the block, and an enemy Shock Grab. A forward dash into a dummy in the mode.
- **Not tested:** player against player, how other players see the invisible dash, network delay, the touch button, a gamepad, the mode with shift lock on, a live (published) server.
- **Known:** the client still moves its own character, so a cheating client can move itself anyway (`systems/dash.md`).
- **Impact:** animation slot `ReplicatedStorage.Animations.Skills.LightningMode.Activate` (R6, once, 0.6 seconds). New punch-like attacks must call `LightningMode.TryDodge`, and new skills must
  multiply their damage by `context.DamageMultiplier`. `Run` of a skill gets a third argument, `context`. `Hitbox.GetTargets` no longer returns characters with `Vanished`.

## 2026-12-24 (place version 57): The escape dash turns run mode on
- Requested by the owner. Every escape dash the server allows turns run mode on, with or without a movement key held (our reading). `Ctrl` turns it off as before.
- **Script changed:** `ReplicatedStorage.Client.RunInput` only. It also listens to the existing remote `EscapeDash`. The previous version is in
  `ServerStorage.Backups.Combat_v56`. **Config keys, remotes and attributes:** none.
- **Tested in Play mode (one player, simulated keys):** an escape dash without a movement key after the Counter Dummy's punch, running afterwards and `Ctrl` to stop; left and back
  dashes while walking, which were not tested in version 56.
- **Not tested:** an escape dash with a movement key held or refused by its cooldown, player against player, network delay, a live (published) server.
- **Impact:** none.

## 2026-12-24 (place version 56): A dash while walking turns run mode on
- Requested by the owner. If the player is moving when a dash starts, run mode turns on at once, so they run when the dash ends. `Ctrl` turns it off as before.
- **Our reading:** any dash direction counts. A dash from standing still, a dash refused by its cooldown and the escape dash do not turn it on.
- **Script changed:** `ReplicatedStorage.Client.RunInput` only. It reacts to the attributes `MainDashReadyAt` and `SideDashReadyAt`, which `DashInput` already sets.
  The previous version is in `ServerStorage.Backups.Combat_v55`. **Config keys, remotes and attributes:** none.
- **Tested in Play mode (one player, simulated keys):** a dash from standing still, right and forward dashes while walking, a dash refused by its cooldown, `Ctrl` afterwards,
  and running again after the stun of a missed forward dash.
- **Not tested:** left and back dashes, the escape dash, player against player, network delay, a live (published) server.
- **Impact:** keep `DashInput` setting those two attributes only at the start of a normal dash.

## 2026-12-24 (place version 55): Run mode and shift lock
- Requested by the owner. `Ctrl` turns run mode on and off, `Shift` turns shift lock on and off. The look and position of the shift lock marker follow the owner's reference picture.
- **Proposed by us, not approved yet:** running at 24 studs per second (normal is 16); punching and blocking pause the run, so they still slow the player to 8;
  running works in every direction; both modes stay on after a respawn; the body does not turn with the camera while stunned, held or using a skill.
- **Scripts added:** `ServerScriptService.Combat.RunServer`, `ReplicatedStorage.Client.RunInput`, `ReplicatedStorage.Client.ShiftLock`.
- **Scripts changed:** `ServerScriptService.Combat.MoveSpeed` (multipliers above 1 do not count while a slowdown is active), `ReplicatedStorage.Shared.CombatConfig`.
  The previous versions are in `ServerStorage.Backups.Combat_v54`.
- **Config keys added:** `Run.SpeedMultiplier`, `ShiftLock.CameraOffset`. **Remote added:** `Run`. **Attribute added:** `RunMode` (Player).
- **Instances added:** `Inputs.CombatContext.Run` and `.ShiftLock`, `Animations.Movement.Run` (empty id), `StarterGui.ShiftLockGui`.
  **Property changed:** `StarterPlayer.EnableMouseLockOption` is now false, so that Roblox's own shift lock does not react to `Shift` as well.
- **Tested in Play mode (one player, dummies, simulated keys and clicks):** both keys on and off, left and right; speeds while walking, running, punching, blocking and
  after each; with shift lock on: a side dash, a forward dash that locks on, a held four-punch chain, the Shock Grab while the camera turns, a punch into the
  Counter Dummy (stun, knockdown and getting up); respawning with both on; first person; a wall behind the player; typing in a text box and in the chat;
  the run animation slot with a stand-in animation; the marker compared with the picture.
- **Not tested:** turning the camera with a real mouse (a test script turned it), being held by another player's Shock Grab, the uppercut, slam and escape dash with
  shift lock on, player against player, network delay, a live (published) server.
- **Not built:** touch and gamepad buttons for both.
- **Impact:** animation slot `ReplicatedStorage.Animations.Movement.Run` (R6, looped). Client scripts must not write the camera and mouse properties listed in
  `systems/movement.md`. Existing calls of `MoveSpeed.Set` need no change.

## 2026-12-24 (place version 54): Longer rest after punch 4
- Requested by the owner instead of a limit on repeated slams: the rest after the fourth punch is a little longer. The owner left the number to us.
- **Config key changed:** `Punch.FinisherRest` 1.2 to 1.5. It applies to a normal punch 4, a slam and an uppercut, hit or miss.
- A target slammed again and again by one attacker now stands for about 0.7 seconds between slams instead of 0.4.
- **Script changed:** `ReplicatedStorage.Shared.CombatConfig` only. The previous version is in `ServerStorage.Backups.Combat_v53`. **Remotes and attributes:** none.
- **Tested in Play mode (one player, plain dummy, presses sent by a test script as fast as the server accepts them):** four slams in a row, an uppercut and
  a normal punch 4, with the times measured.
- **Not tested:** the list under version 53 still applies.
- **Known:** two attackers taking turns can still keep a target down until it dies, unless it uses the escape dash.
- **Impact:** do not raise `FinisherRest` above about 1.65 without reading the note in `systems/punch-chain.md`.

## 2026-12-24 (place version 53): Slam hits targets on the ground
- Requested by the owner: the slam has its full effect (4 damage and a fresh 2 seconds down) on a target that is lying and on one that has just got up.
  Before, it missed lying targets and only damaged those getting up. Punches 1 to 4 and the uppercut keep the old rules, and a target held by
  the Shock Grab still cannot be hit.
- A slam on a lying target does not spin it, because the spin would tip the body up again.
- **Scripts changed:** `ServerScriptService.Combat.PunchServer`, `PunchHit`, `Hitbox` (`Hitbox.Follow` has a new optional last argument `includeDown`),
  `Knockback` (`Slam`), `ReplicatedStorage.Shared.CombatConfig`. The previous versions are in `ServerStorage.Backups.Combat_v52`.
- **Config key added:** `Punch.Slam.HitsDown` = true. **Remotes and attributes:** none.
- **Tested in Play mode (one player; presses sent by a test script):** four slams in a row on the plain dummy, each repeat landing about 0.4 seconds after it
  stood up; a slam on the dummy lying after a Shock Grab; an uppercut on it lying (misses); a slam with an open dash on a lying dummy; a slam through
  the Block Dummy's block. With a dummy as the attacker, started by a test script: a player slammed three times while lying, normal punch and uppercut missing
  the lying player, no hit while `Grabbed` is set, punch 4 while getting up (damage only), a slam while getting up (full), and the escape dash after three slams.
- **Not tested:** player against player, two real attackers, network delay, the touch button, a slam on a target in the air, a live (published) server.
- **Known:** there is no limit on repeating it. Two attackers taking turns can keep a target down until it dies, unless it uses the escape dash. See `systems/punch-chain.md`.
- **Impact:** lying is no longer safe from every punch. New calls of `Knockback.Slam` do not need to check `Ragdoll.IsGettingUp`. Existing calls need no change.

## 2026-12-24 (place version 52): Shock Grab pulls faster, others stay down longer
- Requested by the owner: the wind-up and the pull take 0.3 seconds each, and the targets that are not held lie for 1.3 seconds instead of 1.
- **Config keys changed** (`Skills.ShockGrab`): `PullTime` 0.4 to 0.3, `OthersKnockdownTime` 1 to 1.3. `WindUp` was already 0.3.
  Our addition to match: `OthersFlyTime` 0.4 to 0.3, so that everyone is pulled for the same time.
- From the press to the throw it now takes about 2.7 seconds. The others stand up about 1.1 seconds before the throw.
- **Script changed:** `ReplicatedStorage.Shared.CombatConfig` only. The previous version is in `ServerStorage.Backups.Combat_v51`. **Remotes and attributes:** none.
- **Tested in Play mode (one player, dummies):** one held and two others pulled from up to 28 studs, with the times measured.
- **Not tested:** the list under version 50 still applies.
- **Impact:** the looped animations `Hold` and `Held` now run for 2.3 seconds.

## 2026-12-24 (place version 51): Shock Grab reaches farther and holds longer
- Requested by the owner after playing it: the pull takes 0.4 seconds, the shock lasts 2 seconds, the area is 50% larger, and the total damage stays the same.
- **Config keys changed** (`Skills.ShockGrab`): `AreaSide` 14 to 21 (reaches 30 studs instead of 20), `PullTime` 0.15 to 0.4, `HoldTime` 1 to 2. Our additions to match:
  `ShockTicks` 4 to 8 (0.75 damage each, 6 in total as before) and `OthersFlyTime` 0.35 to 0.4, so that everyone is pulled for the same time.
- The wind-up stays at 0.3 seconds. From the press to the throw it now takes about 2.8 seconds.
- **Script changed:** `ReplicatedStorage.Shared.CombatConfig` only. The previous version is in `ServerStorage.Backups.Combat_v50`. **Remotes and attributes:** none.
- **Tested in Play mode (one player, dummies):** one held and two others pulled from up to 28 studs, one target just outside the area, damage and times.
- **Not tested:** the list under version 50 still applies.
- **Impact:** the looped animations `Hold` and `Held` now run for 2.4 seconds.

## 2026-12-24 (place version 50): First skill, the Shock Grab, and a skill system
- Requested by the owner. Pressing `1` shows a square area ahead for 0.3 seconds, then pulls everyone in it. The nearest is held and shocked for 1 second, thrown
  behind the user and lies for 2 seconds. The others fly behind the user and lie for 1 second. It also picks up targets that are lying, and it can be blocked.
- It is slot 1 of the first character (Tesla). There is no character selection yet, so every player has it.
- **Accepted by the owner for now:** area side 14 studs, 10 damage for the held target (6 shock, 4 throw), 5 for the others, 15 seconds of cooldown.
- **Our choices, not approved yet:** the name "Shock Grab", the key `1`; if the nearest target blocks, the next nearest is held; the user is stunned for
  0.5 seconds only when somebody blocked and nobody is held; while holding, the user takes damage but cannot be stunned; an interrupted wind-up costs the full cooldown;
  used in the air, the user hovers until the throw.
- **Scripts added:** `ReplicatedStorage.Shared.CharacterKits`, `ReplicatedStorage.Client.SkillInput`, `ReplicatedStorage.Client.SkillEffects`,
  `ServerScriptService.Combat.SkillServer`, `ServerScriptService.Combat.CombatAnimation`, `ServerScriptService.Combat.Skills.ShockGrab`.
- **Scripts changed:** `CombatConfig`, `DashInput`, `PunchInput`, `PunchServer`, `DashServer`, `Block`, `Hitbox`, `Knockback` (new `Throw`), `Stun`, `Ragdoll`.
  The previous versions are in `ServerStorage.Backups.Combat_v49`.
- **Config keys added:** everything under `Skills`. **Remotes added:** `Skill`, `SkillEffect`. **Attributes added:** `UsingSkill`, `Grabbed`, `SuperArmor` (character),
  `Skill1ReadyAt` (Player). **Instances added:** `Inputs.CombatContext.Skill1`, `Animations.Skills.ShockGrab` (four empty ids), `StarterGui.CombatGui.Skill1Button`.
- **Tested in Play mode (one player and dummies):** one held with three others pulled, and one just outside the area; walking and jumping while using it; only a blocker in
  the area; the nearest blocking and the next one held; the counter punch hitting the user during the hold; damage during the wind-up; a lying target; punch, dash and block
  during the hold; a target and a user dying during the hold; a miss; a press right after a punch; use in the air; a wall behind the user; the HUD slot and cooldown.
  With a dummy as the user: a player being held and thrown, the escape dash refused in the hold and working after the throw, and a player as one of the others.
  A four-punch chain and a forward dash still work.
- **Not tested:** player against player, network delay, the touch button, spawn protection, two Shock Grabs at the same time, using it right after a dash, a live (published) server.
- **Impact:** animation slots `Cast`, `Hold`, `Held` and `Throw` in `ReplicatedStorage.Animations.Skills.ShockGrab` (R6, see `systems/skills.md`). New attacks should not start
  while `UsingSkill` is set. `Hitbox.GetTargets` no longer returns characters with `Grabbed`. Existing calls need no change.

## 2026-12-24 (place version 49): Combat HUD with dash cooldowns
- Requested by the owner, from a sketch and a recording: skill slots, an `R` slot, an ultimate bar and a cooldown area at the bottom centre of the screen.
- **Works now:** round cooldown icons for the forward/back dash, the side dash and the escape dash.
- **Placeholders:** the four skill slots, the `R` slot and the ultimate bar. Nothing fills them and no keys are bound, because no skills or ultimates exist yet.
- **Our choices, not approved yet:** the colours, the down arrow for a back dash, the arrow with a line under it for the escape dash, new icons
  being added on the right, and the HUD at the top of the screen on touch.
- **Scripts added:** `ReplicatedStorage.Client.CombatHud` (ModuleScript), `ReplicatedStorage.Client.DashCooldownHud`.
- **Script changed:** `ReplicatedStorage.Client.DashInput` (only publishes its two cooldowns as attributes). The previous version is in `ServerStorage.Backups.Combat_v47`.
- **Instance added:** `StarterGui.CombatHud`. **Attributes added** (Player, own client only): `MainDashReadyAt`, `MainDashDirection`, `SideDashReadyAt`,
  `SideDashDirection`. **Config keys and remotes:** none.
- **Tested in Play mode (one player):** icons after real forward, back, left, right and escape dashes with simulated keys, with all three showing at once; the wedge,
  the shrinking, the sliding and the refill flash, by setting the attributes from a test script; a dash after dying and respawning; the
  slot and ultimate functions with test values; the layout at 1920x1080 and on a simulated iPhone 7.
- **Not tested:** the escape icon getting shorter from five real hits (only simulated), network delay, a real phone, tablets, gamepad, player against
  player, a live (published) server.
- Version 48 has no entry here.
- **Impact:** new skills can show themselves through the functions in `systems/combat-hud.md`. Do not rename the instances inside `StarterGui.CombatHud`.

## 2026-12-24 (place version 47): No jumping while punch is held
- Requested by the owner. While the punch button is held, the player cannot jump. Holding jump as well still gives the uppercut, now from the ground.
- **Changes the slam input again:** a slam now needs the punch button released, then a jump, then a click in the air. Holding punch and
  tapping jump no longer slams.
- Punches 1 to 3 are back to the normal hitbox while both buttons are held. The tall one from version 46 was only needed because the attacker kept jumping.
- **Scripts changed:** `ReplicatedStorage.Client.PunchInput` (turns the Humanoid's `Jumping` state off while the button is held),
  `ServerScriptService.Combat.PunchServer`, `ReplicatedStorage.Shared.CombatConfig` (comment only). The previous versions are in `ServerStorage.Backups.Combat_v46`.
- **Config keys, remotes and attributes:** none.
- **Tested in Play mode (one player, simulated key and mouse input, plain dummy):** no jump at five moments of a held chain, nor with the left mouse
  button held; jumping works again after release; uppercut with both held, on the ground and when jump was pressed first; slam by release, jump, click.
- **Not tested:** the touch and gamepad jump buttons, dying while holding punch, player against player, network delay, a live (published) server.
- **Impact:** scripts that need to stop or allow jumping should not switch the `Jumping` state on the client, because `PunchInput` uses it.

## 2026-12-24 (place version 46)
: Uppercut, punch 4 while holding punch and jump
- Requested by the owner. If the punch button and jump are **both held** when punch 4 comes out, it throws the target straight up instead of
  launching it. The target is down for 2.2 seconds (owner's number), and a target lying on the ground cannot be picked up (owner's rule).
- **Changes the slam input of version 43:** with punch held, jump must now be released before punch 4 to get a slam. If jump is still held, it
  is an uppercut. A separate click in the air is always a slam, even with jump held, unless that button is held for 0.25 seconds or more.
- Punches 1 to 3 use the tall uppercut hitbox while both are held. The attacker keeps jumping then, and in the first test punch 3 passed over the target.
- **Proposals, not approved yet:** 4 damage, about 12 studs high, a block stops it and stuns the attacker (as for a normal punch 4), and the
  2.2 seconds count from the hit, so about 0.75 of them are flight.
- **Scripts changed:** `ReplicatedStorage.Client.PunchInput`, `ReplicatedStorage.Shared.CombatConfig`, `ServerScriptService.Combat.PunchServer`,
  `PunchHit`, `Knockback` (new `Uppercut`). The previous versions are in `ServerStorage.Backups.Combat_v43`.
- **Config keys added:** everything under `Punch.Uppercut`. **Remote changed:** `ReplicatedStorage.Remotes.Punch` carries a second boolean, whether
  punch and jump are both held. **Instance added:** `ReplicatedStorage.Animations.Punch.Uppercut` (empty id). **Attributes:** none.
- **Tested in Play mode (one player, simulated key and mouse input):** holding both from the start and only from after punch 3 on the plain dummy;
  holding punch with a short jump (slam); clicking in the air with jump held (slam); holding punch alone (normal punch 4); an uppercut into the
  front of the Block Dummy (blocked, attacker stunned) and from behind (hits); nothing found while the target lies; a target getting up (damage
  only); a player being thrown up, landing and getting up; the escape dash in mid-air. The last four were started by a test script.
- **Not tested:** player against player, network delay, the touch and gamepad jump buttons, an uppercut during or just after a dash, low ceilings,
  the Counter Dummy, a live (published) server.
- Versions 44 and 45 have no entries here. Before this change every script was still the same as in version 43.
- **Impact:** a new animation slot, `ReplicatedStorage.Animations.Punch.Uppercut` (R6, contact 0.15 seconds in). The optional last argument of
  `PunchHit.Apply` and `PunchHit.PlayAnimation` is now `"Slam"`, `"Uppercut"` or nil instead of a boolean. Calls without it need no change.

## 2026-12-24 (place version 43): Slam goes through blocks, hold to punch
- Requested by the owner after the slam was added: the target lies for 2 seconds instead of 2.5, a block does not stop the slam, and holding the
  punch button does the same as clicking fast.
- A slammed blocker takes the damage and the knockdown, and the attacker is not stunned. Punches 1 to 3 are still blocked.
- **Scripts changed:** `ReplicatedStorage.Client.PunchInput`, `ServerScriptService.Combat.PunchHit`, `ReplicatedStorage.Shared.CombatConfig`.
  The previous versions are in `ServerStorage.Backups.Combat_v42`.
- **Config keys:** `Punch.Slam.KnockdownTime` = 2 (chosen by the owner), new `Punch.Slam.IgnoresBlock` = true (owner's rule), new
  `Punch.HoldRepeat` = 0.1 (provisional). **Remotes and attributes:** none added. `Remotes.Punch` now fires about 10 times per second while held.
- **Tested in Play mode (one player, mouse):** holding through a whole chain on the plain dummy at the normal pace, holding with a jump after
  punch 3 for a slam, also with the real Space key held, no more presses after release, a slam through the Block Dummy's block, and the 2 seconds.
- **Not tested:** the touch button, player against player, network delay, holding during a dash or a block, slamming the Counter Dummy,
  a live (published) server.
- **Known:** holding against someone who blocks punches 1 to 3 gives no slam, because punch 4 starts as soon as the attacker's stun ends, before
  they can jump. Release, jump, then punch.
- **Impact:** none for other scripts. New attacks must still call `Block.Check`; only the slam ignores its result.

## 2026-12-24 (place version 42): Slam as an airborne fourth punch
- Requested by the owner. After punches 1 to 3, jumping and punching again slams the target into the ground instead of launching it, and the
  target lies longer. This is the "downslam" known from other battlegrounds games.
- **All numbers are proposals and not approved yet:** 4 damage (same as punch 4) and 2.5 seconds on the ground (punch 4: 1.5).
- **Scripts changed:** `ServerScriptService.Combat.PunchServer`, `PunchHit` (new optional argument `isSlam`), `Knockback` (new `Slam`),
  `ReplicatedStorage.Client.PunchInput`, `ReplicatedStorage.Shared.CombatConfig`. The previous versions are in `ServerStorage.Backups.Combat_v39`.
- **Config keys added:** everything under `Punch.Slam`. **Remote changed:** `ReplicatedStorage.Remotes.Punch` now carries one boolean, whether
  the player is in the air. **Instance added:** `ReplicatedStorage.Animations.Punch.Slam` (empty id). **Attributes:** none.
- **Tested in Play mode (one player):** the slam on the plain dummy with the jump 0.02 seconds after punch 3, shortly before punch 4 and at the
  same moment as punch 4; the normal four-punch chain; a slam into the front of the Block Dummy; a slam on a target getting up (damage only);
  a player being slammed, lying down and getting up; the escape dash out of a slam. The clicks were real input, but the jumps were started by a
  test script, and the hits on the player and on the target getting up were made by calling `PunchHit.Apply`.
- **Not tested:** player against player, network delay, the touch button, a slam during or just after a dash, uneven ground, a live (published) server.
- Versions 39 to 41 have no entries here. At version 39 every script was still the same as in version 38.
- **Impact:** a new animation slot, `ReplicatedStorage.Animations.Punch.Slam` (R6, contact 0.15 seconds in). Scripts that call
  `PunchHit.Apply`, `PunchHit.PlayAnimation` or `Knockback.Launch` need no change.

## 2026-12-24 (place version 38): Escape dash while knocked down
- Requested by the owner. Pressing dash while lying knocked down makes the player get up at once and dash away. It does not work during a plain stun.
  It never punches and has its own cooldown of 30 seconds. While that runs, every 5 hits the player takes remove 1 second, up to 10 seconds.
- That hits **taken** count, not hits dealt, is our reading of the owner's request. `Dash.Escape.CountHits` switches it.
- **Script added:** `ServerScriptService.Combat.EscapeCooldown`.
- **Scripts changed:** `ServerScriptService.Combat.DashServer`, `PunchHit`, `Knockback` (new `Recover`), `Ragdoll` (new `GetUp`) and `Stun` (new `Clear`),
  `ReplicatedStorage.Client.DashInput`, `ReplicatedStorage.Shared.CombatConfig`. The previous versions are in `ServerStorage.Backups.Combat_v36`.
- **Config keys added:** everything under `Dash.Escape`. **Remote added:** `ReplicatedStorage.Remotes.EscapeDash`.
  **Attributes:** new `EscapeReadyAt` on the Player; `Dashing` can now also be `"Escape"`.
- **Tested in Play mode (one player, Counter Dummy):** escape dashes in all four directions, in the air and on the ground, and with `F` held; a press
  while the cooldown runs does nothing; 5 real hits removed 1 second. The 10-second maximum was checked by calling the module directly.
  A normal forward dash and the four-punch chain on the plain dummy still work.
- **Not tested:** player against player, network delay, the touch button, `CountHits = "Landed"`, dying while escaping, a live (published) server.
- Version 37 has no entry here.
- **Impact:** every new attack or skill must call `EscapeCooldown.CountHit(target, attacker)` for each target it damaged (see `systems/dash.md`).

## 2026-12-24 (place version 36): Counter Dummy knocks the attacker down
- Requested by the owner, as preparation for an escape dash. The counter punch of the `Counter Dummy` is now punch 4 of the chain instead of
  punch 1: it launches the attacker and leaves them lying for 1.5 seconds. Its damage is therefore 4 instead of 3.
- **Script changed:** `ServerScriptService.Dummy.BlockingDummy` (new local constant `counterStep`). **Config keys, remotes and attributes:** none.
- **Tested in Play mode (one player):** a punch and a forward dash into its block, and a punch from behind, each followed by the knockdown and
  getting up; blocking the counter after hitting from behind. Holding `F` after a punch into its block does not help: the attacker is still
  stunned when the counter lands.
- **Not tested:** the Block Dummy and plain dummy (their code did not change), network delay, a live (published) server.
- The previous entry is for version 25. At version 34 every script was still identical to it; versions 26 to 33 have no entries here.
- **Impact:** none. The counter follows the numbers of the last punch in `CombatConfig.Punch`.

## 2026-12-23 (place version 25): Block and two blocking dummies
- Requested by the owner. Holding `F` blocks attacks from the front: no damage, stun or knockback. A punch into a block stuns the attacker
  for 0.5 seconds. A forward dash into a block counts as a missed dash and gives the miss stun. Hits from behind land normally.
- A blocking player walks at 50% speed and must release the button to punch or dash.
- Two new dummies next to the plain one: `Block Dummy` only blocks, `Counter Dummy` blocks and punches back once when attacked.
- **Scripts added:** `ReplicatedStorage.Client.BlockInput`, `ServerScriptService.Combat.Block`, `ServerScriptService.Combat.BlockServer`,
  `ServerScriptService.Combat.PunchHit` (hit and animation code moved out of `PunchServer`), `ServerScriptService.Dummy.BlockingDummy`.
- **Scripts changed:** `ServerScriptService.Combat.PunchServer`, `ServerScriptService.Combat.DashServer`, `ServerScriptService.Dummy.DummyServer`,
  `ReplicatedStorage.Client.DashInput`, `ReplicatedStorage.Shared.CombatConfig`. The previous versions are in `ServerStorage.Backups.Combat_v23`.
- **Instances added:** `ReplicatedStorage.Inputs.CombatContext.Block`, `ReplicatedStorage.Animations.Block.Hold`,
  `StarterGui.CombatGui.BlockButton`, `Workspace.DummySpawns.DummySpawn2` and `DummySpawn3`.
- **Config keys added:** everything under `Block`, and `Dummy.CounterDelay`, all provisional. **Remote added:** `ReplicatedStorage.Remotes.Block`.
  **Attributes added:** `Blocking` and `Punching` on characters, `DummyType` on dummy spawn parts.
- **Tested in Play mode (one player, against the dummies):** punches into a block from the front and side, punches from behind including
  the full chain, forward dashes into a block from 25 and 5 studs and from behind, the counter punch and blocking it, no punch or dash while
  blocking, a dash right after releasing `F`, holding `F` through a punch, a stun, a knockdown and a respawn, death and respawn of the
  Counter Dummy, and the normal chain on the plain dummy.
- **Not tested:** player against player, network delay, the touch button, dashing around a blocker with the camera, animations,
  a live (published) server.
- **Impact:** every new attack must call `Block.Check` before damage (see `systems/block.md`). The R6 block animation goes in
  `ReplicatedStorage.Animations.Block.Hold`.

## 2026-12-23 (place version 23): No lock-on in the knockback range
- Requested by the owner. A forward dash that starts within `CloseDistance` of a target never locks on to it: no braking and no
  automatic turn, for the whole dash. The player steers alone, and the punch hits only if the red box touches the target.
  The target's body still blocks the way, and a target hit while blocking is launched as before.
- The knockback range is shorter: 12 studs instead of 15. The flight distance is unchanged.
- The dash now ends as soon as the server reports a hit, so the attacker does not run on after launching someone.
- **Scripts changed:** `ServerScriptService.Combat.DashServer`, `ReplicatedStorage.Client.DashInput`,
  `ReplicatedStorage.Shared.CombatConfig`. The previous versions are in `ServerStorage.Backups.Combat_v22`.
- **Config key changed:** `Dash.CloseDistance` = 12 (provisional). **Remotes and attributes:** none.
- **Tested:** only that the scripts compile. **Not tested in Play mode.** The owner is playtesting it.
- **Impact:** none.

## 2026-12-23 (place version 22): Forward dash locks on only when the target is in the way
- Requested by the owner. The side margin for locking on went from 2 studs to 1.5, measured from the dash's current path, which
  follows the camera. A target farther to the side is passed at any distance.
- At 1.5 to 2 studs two bodies can still touch, so a forward dash no longer collides with other standing characters.
  A target that is in the way still stops the dash, because the dash script stops it, not the body.
- **Script added:** `ReplicatedStorage.Shared.PassThrough`.
- **Scripts changed:** `ServerScriptService.Combat.DashServer`, `ReplicatedStorage.Client.DashInput`,
  `ReplicatedStorage.Shared.CombatConfig`. The previous versions are in `ServerStorage.Backups.Combat_v21`.
- **Config key changed:** `Dash.CatchSide` = 1.5 (approved by the owner). **Remotes and attributes:** none.
- **Tested:** only that the scripts compile. **Not tested in Play mode.** The owner is playtesting it.
- **Impact:** none.

## 2026-12-23 (place version 21): Forward dash is harder to lock on, shorter miss stun
- Requested by the owner after playtesting. The forward dash locks on (brakes and turns to face the target) only when it starts
  more than 15 studs from the target, up from 8. Closer than that, it passes the target or launches it if its body is in the way.
- A missed forward dash now stuns the attacker for 0.5 seconds instead of 0.8.
- **Config keys changed:** `Dash.CloseDistance` = 15 (provisional), `Dash.ForwardMissStun` = 0.5 (chosen by the owner).
  **Scripts changed:** `ReplicatedStorage.Shared.CombatConfig`. **Remotes and attributes:** none.
- **Tested:** only that the script compiles. **Not tested in Play mode.** The owner is playtesting it.
- **Impact:** none.

## 2026-12-23 (place version 20): Point-blank forward dash and softer stops
- Requested by the owner after playtesting. A forward dash that starts within 8 studs of a target no longer brakes for it.
  Aimed slightly to the side, it runs past at full distance. If the target's body blocks the way, the attacker pushes up against it
  and 0.4 seconds after the start the punch launches the target with the knockback and ragdoll of punch 4. Damage stays 3.
- The forward dash slows to half speed over its last 14 studs. Before that it is as fast as in version 19, so a full dash
  now takes 0.67 seconds instead of 0.59. Braking at a target starts earlier and is softer.
- A forward dash cannot hit in its first 0.3 seconds. A target is now caught only within 2 studs of the path instead of 3.
- **Script added:** `ServerScriptService.Combat.Knockback`. The knockback code moved there from `PunchServer`, unchanged.
- **Scripts changed:** `ServerScriptService.Combat.DashServer`, `ServerScriptService.Combat.PunchServer`,
  `ServerScriptService.Combat.Hitbox` (optional `accept` argument of `Follow`), `ReplicatedStorage.Client.DashInput`,
  `ReplicatedStorage.Shared.CombatConfig`. The previous versions are in `ServerStorage.Backups.Combat_v19`.
- **Config keys added:** `Dash.SlowDistance`, `Dash.EndSpeed`, `Dash.CloseDistance`, `Dash.LaunchDelay`.
  **Config keys changed:** `Dash.Forward.Duration` = 0.67, `Dash.CatchDistance` = 12, `Dash.CatchSide` = 2,
  `Dash.ForwardHitDelay` = 0.3. All are provisional. **Remotes and attributes:** none.
- **Tested:** only that the scripts compile. **Not tested in Play mode:** everything above, including punch 4 after the move.
  The owner is playtesting it.
- **Impact:** new attacks that knock back should call `Knockback.Launch`. In the `ForwardHit` animation, contact is now usually
  about 0.2 seconds in.

## 2026-12-23 (place version 19): Slower forward dash, stun after a miss
- Requested by the owner after playtesting. The forward dash is 15% slower: the same 35 studs in 0.59 seconds instead of 0.5.
- A forward dash that hits nobody now stuns the attacker for 0.8 seconds, so an opponent can dash in and start a combo.
  This includes a punch pressed during the dash: it is dropped after a miss. A dash that turns back and hits is not a miss.
  Being hit during the dash is not a miss either. Another dash cannot be used to skip the stun.
- **Scripts changed:** `ServerScriptService.Combat.DashServer`, `ReplicatedStorage.Client.DashInput`,
  `ReplicatedStorage.Shared.CombatConfig`. The previous versions are in `ServerStorage.Backups.Combat_v18`.
- **Config key added:** `Dash.ForwardMissStun` = 0.8 (provisional). **Config key changed:** `Dash.Forward.Duration` = 0.59.
  **Remotes and attributes:** none.
- **Tested:** only that the scripts compile. **Not tested in Play mode:** everything above. The owner is playtesting it.
- **Impact:** none.

## 2026-12-23 (place version 18): Forward dash brakes next to a target and turns to face it
- Requested by the owner. When a target is in front, the forward dash slows down, stops next to it, turns the body to face it
  without moving the camera, and then the punch lands. Before this, it stopped at once and did not turn.
- A target more than 3 studs to the side of the path is passed at full speed without a stop or a hit, so a player can still
  dash past and turn back from behind.
- The forward hitbox is now shorter (4 studs deep instead of 5, reaching 4 studs ahead instead of 6), so the punch lands at the end
  of the braking.
- **Scripts changed:** `ReplicatedStorage.Client.DashInput`, `ReplicatedStorage.Shared.CombatConfig`.
  The previous versions are in `ServerStorage.Backups.Combat_v17`.
- **Config keys added:** `Dash.CatchDistance`, `Dash.CatchSide`, `Dash.StopDistance`, `Dash.FaceHoldTime`.
  **Config keys changed:** `Dash.HitboxSize` to 2, 5, 4 and `Dash.HitboxDistance` to 2. All are provisional.
  **Remotes and attributes:** none.
- **Tested:** only that both scripts compile. **Not tested in Play mode:** everything above. The owner is playtesting it.
- **Impact:** the `ForwardHit` animation now starts when braking starts, so its contact should be about 0.1 seconds in.

## 2026-12-23 (place version 17): Hitboxes follow the attacker during a dash
- The owner's playtest showed the red box staying away from the player while dashing around a target. A punch checked its box
  once, at the position the server saw, and the server sees a fast dash late.
- During a dash, and for 0.3 seconds after it, the player's client now reports its own position and facing. The server uses the
  report only if it is recent and close to what the server sees, and still decides every hit.
- A normal punch thrown during or just after a dash now keeps checking for 0.2 seconds and stops at the first contact. Its box
  moves and turns with the attacker. Punches without a dash are unchanged.
- **Script added:** `ServerScriptService.Combat.AttackPose`.
- **Scripts changed:** `ServerScriptService.Combat.Hitbox` (new `Follow`), `ServerScriptService.Combat.PunchServer`,
  `ServerScriptService.Combat.DashServer`, `ReplicatedStorage.Client.DashInput`, `ReplicatedStorage.Shared.CombatConfig`.
  The previous versions are in `ServerStorage.Backups.Combat_v16`.
- **Config keys added:** `Dash.PunchActiveTime`, `Dash.PoseTail`, `Dash.PoseMaxAge`, `Dash.PoseMaxError`, all provisional.
  **Remote added:** `ReplicatedStorage.Remotes.DashPose` (UnreliableRemoteEvent). **Attributes:** none.
- **Tested:** only that every changed script compiles. **Not tested in Play mode:** everything above. The owner is playtesting it.
- **Impact:** attacks that can happen during a dash should use `Hitbox.Follow`. See `systems/dash.md`.

## 2026-12-23 (place version 16): Dash in four directions
- Added dashing with `Q`: forward (35 studs), back (25), left and right (18). Forward and back share a 5-second cooldown,
  left and right share a 2-second one. The forward dash punches the first target in front of it for 3 damage.
- Every dash can be bent by turning the camera, and normal punches work during back and side dashes, so a player can get
  around an opponent. A punch pressed during a forward dash is thrown when that dash ends.
- A dash cannot start while stunned or knocked down, but can while getting up.
- **Scripts added:** `ServerScriptService.Combat.DashServer`, `ReplicatedStorage.Client.DashInput`.
- **Scripts changed:** `ServerScriptService.Combat.Hitbox` (new `ShowAttached`, optional fourth argument of `GetTargets`),
  `ServerScriptService.Combat.PunchServer` (waits for a forward dash to end), `ReplicatedStorage.Shared.CombatConfig`.
  The previous versions are in `ServerStorage.Backups.Combat_v14`.
- **Instances added:** `ReplicatedStorage.Inputs.CombatContext.Dash`, `ReplicatedStorage.Animations.Dash`,
  `StarterGui.CombatGui.DashButton`.
- **Config keys added:** everything under `Dash`. Durations, turn rates, stun, hit timing and hitbox are provisional.
  **Remote added:** `ReplicatedStorage.Remotes.Dash`. **Attribute added:** `Dashing` on characters.
- **Tested in Play mode (one player, against the dummy):** distance and direction of all four dashes, a second press during
  the cooldown, the forward punch from 20 studs and at point-blank range (3 damage, stun, one hit), and a side dash bent
  around the dummy with a punch during it.
- **Not tested:** turning a forward dash back onto a target from behind (one try passed the dummy but missed), a punch pressed
  during a forward dash, dashing while stunned, knocked down or getting up, being hit during a dash, the touch button,
  animations, slopes and walls, player against player, network delay, a live (published) server.
- **Impact:** R6 dash animations go in `ReplicatedStorage.Animations.Dash`. New attacks can read `Dashing`.
  Existing calls to `Hitbox.GetTargets` work unchanged. See `systems/dash.md`.

## 2026-12-23 (place version 14): No hits on a knocked-down target
- Rule from the owner: a target lying down cannot be hit. A hit while it is getting up deals damage but does not stun, so
  it can punch back. This stops an attacker from keeping someone on the floor forever.
- "Does not stun" is applied to knockback and ragdoll too, so punch 4 only deals damage in that window.
- **Scripts changed:** `ServerScriptService.Combat.Ragdoll` (new `IsDown` and `IsGettingUp`),
  `ServerScriptService.Combat.Hitbox` (skips knocked-down characters), `ServerScriptService.Combat.PunchServer`,
  `ReplicatedStorage.Shared.CombatConfig`.
- **Config key added:** `Punch.GetUpTime` = 0.5 seconds (provisional). **Remotes:** none.
  **Attributes added:** `KnockedDown` and `GettingUp` on characters.
- **Tested in Play mode (one player, against the dummy):** 9 seconds of non-stop punching at point-blank range through three
  knockdowns, no damage while down, damage without stun while getting up, all four punches in that window, and normal
  stun afterwards. A player's own character, knocked down by test code, could not punch while down and could punch while getting up.
- **Not tested:** player against player, network delay, a live (published) server.
- **Impact:** new attacks that use `Hitbox.GetTargets` skip knocked-down targets automatically, but must check
  `Ragdoll.IsGettingUp(target)` before stunning or knocking back. A future dash should be allowed while `GettingUp` is set.

## 2026-12-23 (place version 13): Slower walk while punching, ragdoll on knockback
- The attacker now walks at 50% speed while punching, as requested by the owner.
- Punch 4 now knocks the target back as a ragdoll. It lies limp, then stands up 1.5 seconds after the hit and cannot act until then.
- A limp body slides further, so `Punch.KnockbackSpeed` went from 50 to 25. The distance stays similar, about 15 studs.
- **Scripts added:** `ServerScriptService.Combat.MoveSpeed`.
- **Scripts changed:** `ServerScriptService.Combat.Ragdoll` (new `Ragdoll.Knockdown`), `ServerScriptService.Combat.Stun`
  (uses `MoveSpeed`), `ServerScriptService.Combat.PunchServer`, `ReplicatedStorage.Shared.CombatConfig`.
  The previous versions are in `ServerStorage.Backups.Combat_v11`.
- **Config keys added:** `Punch.WalkSpeedMultiplier`, `Punch.SlowTime`, `Punch.KnockbackSpin`, `Punch.KnockdownTime`.
  All except `WalkSpeedMultiplier` are provisional. **Remotes and attributes:** none.
- **Tested in Play mode (one player, against the dummy):** walk speed 16 to 8 and back, slow and stun at the same time,
  six knockdowns in a row landing flat and standing up cleanly, a kill with punch 4, death while lying down, and dummy
  respawn. The knockdown was also run on a player's own character with test code.
- **Not tested:** player against player, network delay, slopes and walls, a live (published) server.
- **Known limit:** a target that is lying down can still be hit.
- **Impact:** change walk speed only through `MoveSpeed.Set`, never by writing `WalkSpeed`. See `systems/punch-chain.md`.

## 2026-12-23 (place version 11): Four-hit punch chain with visible hitboxes
- Added the normal attack: four punches dealing 3, 3, 4 and 4 damage. Each hit stuns the target and the fourth knocks it
  back. Left click on PC, on-screen `PUNCH` button on touch. Hits, timing and damage are decided on the server.
- There are no animations yet. Each hitbox is drawn as a see-through red box. Set `HitboxDebug.Visible` to `false` to hide them.
- The damage values were chosen by the owner. All timings, the hitbox size and the knockback are provisional.
- **Scripts added:** `ServerScriptService.Combat.PunchServer`, `ServerScriptService.Combat.Hitbox`,
  `ServerScriptService.Combat.Stun`, `ReplicatedStorage.Client.PunchInput`.
- **Scripts changed:** `ReplicatedStorage.Shared.CombatConfig` (new keys only).
- **Instances added:** `ReplicatedStorage.Inputs.CombatContext`, `ReplicatedStorage.Animations.Punch`, `StarterGui.CombatGui`.
- **Config keys added:** everything under `Punch` and `HitboxDebug`. **Remote added:** `ReplicatedStorage.Remotes.Punch`.
  **Attribute added:** `Stunned` on characters.
- This version also contains a `Christmas tree` model in Workspace that is not part of this change. Its one script only
  changes the colour and transparency of its lights.
- **Tested in Play mode (one player, against the dummy):** damage and order of all four punches, rest after punch 4, chain
  reset, early presses, remote spam, stun, knockback, no punching while stunned, killing the dummy, punching after respawn,
  the touch button on a simulated phone, hiding the boxes, and the animation slot with a temporary animation.
- **Not tested:** player against player, network delay, a real phone, a live (published) server. Knockback and stun were
  tried on a player's character only through test code, not through a real punch.
- **Impact:** new attacks should reuse `Hitbox` and `Stun`, and must check `Stun.IsStunned`. R6 punch animations go in
  `ReplicatedStorage.Animations.Punch`, with contact at 0.15 seconds. See `systems/punch-chain.md`.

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
