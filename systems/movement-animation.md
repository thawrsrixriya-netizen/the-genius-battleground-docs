# Movement animation

## Purpose
How players look while they walk, run, stop, jump and land, in the style of the owner's reference clip. Looks only: speed, hitboxes, damage and hit detection are unchanged.
Nothing is uploaded: a client script moves the joints, so there is no animation asset. Dummies do not use it.

| Situation | What it looks like |
|---|---|
| Walking (16 studs per second) | A jog: the body leans about 20 degrees, the left hand is in the pocket and the right arm swings |
| Run mode (24) | The sprint of the clip: leans 43 degrees, straightens as the legs pass under it, back leg kicks up level with the ground, both arms swing wide |
| Slower (8 or less, a thumbstick barely moved) | A calm walk with small steps, left hand in the pocket |
| Stopping | Front foot planted, body tipped back, then upright. 0.6 seconds from a run, shorter from a walk. The character itself still stops at once, so there are no slowing steps as in the clip |
| Sideways and backwards (shift lock) | Legs swing along the movement, hips turn towards it, head mostly keeps looking ahead |
| Jump | Split legs with one arm up, legs swap on the way down, crouch on landing. Smaller from standing still |
| Standing | Not from here: `StarterPlayer.StarterPlayerScripts.TGBStandingIdle`, as before. The way from standing into the first step is made soft by `DashBlend` (`WalkTime`, see `dash.md`) |

## Changing the look in Studio (no code)
Attributes in `ReplicatedStorage.Effects.Movement`. During Play they can be changed on the client and show at once, but such changes are lost when Play stops. All values are provisional.

On the folder itself: `Enabled` (true; off: the default Roblox walk), `TurnLean` (8 degrees of leaning into a turn) and `HeadFollow` (0.5: the share of the body's lean and twist that the head follows. 0: stays level and seems to float; 1: fixed to the body).

| Attribute of `Slow`, `Walk`, `Run` | Slow | Walk | Run | Meaning |
|---|---|---|---|---|
| `Speed` | 8 | 16 | 24 | Studs per second at which this look is shown pure. In between, two are mixed. It does not change the real speed |
| `StepLength` | 3 | 4.8 | 6.4 | Studs per step. Smaller: quicker steps |
| `Lean` | 6 | 20 | 43 | Degrees the body leans forward |
| `LeanUpright` | 3 | 14 | 30 | The same while the legs pass under the body |
| `Twist` | 10 | 15 | 20 | Degrees the chest turns with the arms |
| `LegForward`, `LegBack` | 26, 50 | 34, 72 | 48, 98 | Degrees |
| `ArmForward`, `ArmBack` | 38, 42 | 58, 62 | 85, 95 | Degrees. 90 is level |
| `ArmOut` | 8 | 16 | 25 | Degrees the arm behind points away from the body |
| `Bounce` | 0.05 | 0.25 | 0.5 | Studs of flight between two steps |
| `Snap` | 0.4 | 0.5 | 0.7 | Higher: the arms hold both ends longer and swing through faster. Above about 1 it looks like stuttering |
| `Pocket` | 1 | 1 | 0 | 1: the left hand is in the pocket. 0: the left arm swings |

`ArmSpread` (0.6) on `Jump` is how far the arms are away from the body during the jump and the landing: 0 is close, 1 is as wide as before place version 128.

The folder `Pocket` holds where the left arm is while its hand is in the pocket, measured from the torso: the end of the hand is `Side` (0.72) studs to the left of, `Down` (0.82) studs below and `Back` (0.32) studs behind the middle of the torso, and `ShoulderBack` (0.1) studs is how far the shoulder moves back. The arm points from the shoulder to the hand. It also swings a little with the steps: `Swing` (0.25) is the share of the normal arm swing it keeps (0: stiff), and `SwingPivot` (1.2) is how many studs from the finger tips the point lies that it turns around (0: the finger tips, 1.5: the shoulder). Look from the front, side and back after a change: the hand easily pokes out while the leg swings.

| Attribute of `Stop` | Value | | Attribute of `Jump` | Value |
|---|---|---|---|---|
| `Time` | 0.6 seconds | | `Lean` | 36 |
| `LeanBack` | 15 | | `LegForward`, `LegBack` | 52, 58 |
| `LegForward`, `LegBack` | 38, 48 | | `ArmUp` | 135 |
| `ArmSwing` | 45 | | `LandCrouch`, `LandTime` | 65, 0.28 seconds |

## Replacing a move with a real animation
Put its id in the slot in `ReplicatedStorage.Animations.Movement` (R6). No code change is needed; the other moves stay as they are.

| Slot | Played | Priority |
|---|---|---|
| `Walk` | Looped, moving at up to 20 studs per second | `Movement` |
| `Run` | Looped, run mode (played by `RunInput`) | `Movement` |
| `Stop` | Once, after stopping | `Action` |
| `Jump` | Once, from the jump to the landing | `Movement` |

## When it gives way
It fades out in about 0.07 seconds, and the default animation or the attack's own shows:
- while the character has `Grabbed`, `Stunned`, `Blocking`, `Punching`, `KnockedDown`, `UsingSkill`, `Vanished` or `SkillPose`;
- during a forward dash. In every other dash the run pose goes on, hidden below the pose of the dash (`dash.md`), with at most 2 step cycles per second (`DASH_RATE` in the script), and no braking steps follow. `DashBlend` makes the changes soft (`dash.md`);
- while any animation with a priority above `Movement` plays;
- `Punching` does not count during the swipe of a normal punch: the walk goes on, and the swipe lies on top of it (`visual-effects.md`);
- when dead, limp, sitting, climbing or swimming, and more than 250 studs from the camera.

## How it works
- `ReplicatedStorage.Client.MovementPose` (ModuleScript) builds the poses from the attributes. While a foot stands, its leg angle follows from the ground passing below, so feet hardly slide.
  The body, the hips and the free leg move in even waves. Until version 116 they held a pose and snapped to the next one within a few frames, as in the clip; in the game that looked like stuttering.
- `ReplicatedStorage.Client.MovementAnimation` (Script, client) runs on every client for every player. It reads the speed and direction of the character, so there is no remote.
  It writes `Motor6D.Transform` in `PreSimulation` and takes it off again in `PreAnimation`. `C0` and `C1` are never changed.
- `Transform` is not sent to the server. There the torso stays on the root (measured), so server hitboxes do not notice the leaning. The `HumanoidRootPart` does not move either.
- `TGBStandingIdle` used to play its own run too. That is off now; the attribute `OldRun` = true on that script brings it back (then also turn `Enabled` off).

## Rules for other scripts
- A new attack without an animation needs one of the attributes above, or the character keeps running during it.
- A script that writes the same joints of a standing or walking character must call `SwipePose.Restore()` before and `SwipePose.Update()` after writing, or it hides the swipe of the punches and the soft start and end of a dash.
- Read positions from `HumanoidRootPart`, not from the head, torso or limbs: on the client those now move more.
