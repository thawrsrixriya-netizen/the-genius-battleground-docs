# Dash

## Purpose
A quick burst of movement in four directions. The forward dash goes the farthest and punches the first target in front of it.
Side dashes and normal punches together are used to get around an opponent.
Pressed while lying knocked down, it is an **escape dash** instead: see below.
There are no uploaded animations yet; client scripts move the joints (see "Looks").

## Controls
| Input | Dash |
|---|---|
| `Q` alone, or `W` + `Q` | Forward |
| `S` + `Q` | Back |
| `A` + `Q`, `D` + `Q` | Left, right. A diagonal such as `W` + `A` counts as sideways |

On touch there is an on-screen `DASH` button next to `PUNCH`; the thumbstick picks the direction. There is no gamepad binding yet.
Directions are relative to the camera.

## How it works
1. The client (`DashInput`) picks the direction, moves its own character at once, and fires
   `ReplicatedStorage.Remotes.Dash` with `"Forward"`, `"Back"`, `"Left"` or `"Right"`.
2. The server (`DashServer`) checks that the player is alive, not stunned, not knocked down, and off cooldown.
   It sets the `Dashing` attribute and, for a forward dash, decides the hit.

Details:
- **Steering:** during every dash the character faces where the camera looks, and turning the camera bends the path
  by up to `TurnRate` degrees per second.
- **Hitboxes during a dash:** the server sees a fast dash late, so a box placed there would trail behind the player. During a dash and
  for `PoseTail` afterwards, the client reports its own position and facing. `AttackPose` accepts a report only if it is newer than
  `PoseMaxAge` and within `PoseMaxError` studs of the position the server sees. Otherwise the server position is used.
- **Forward punch:** from `ForwardHitDelay` until `Duration` + `ForwardHitGrace`, a red box moves with the attacker.
  Everyone in it at the first contact takes `ForwardDamage` and is stunned for `ForwardHitStun`, once.
  Except at point-blank range, it counts only a target whose centre is within `CatchSide` of the attacker's facing line.
- **Speed:** a forward dash runs at full speed, then slows evenly to `EndSpeed` over its last `SlowDistance` studs.
- **Stopping at a target:** when a living target that was farther than `CloseDistance` at the start is within `CatchDistance` ahead and `CatchSide` to either side of the path, the client
  slows down, stops `StopDistance` from its centre and turns the body to face it. The camera does not move, and it cannot steer
  the dash any more. A target farther to the side is passed at full distance, with no stop and no hit. The dash never goes farther
  than its normal distance to reach someone. The client only moves its own character; the server still decides the hit.
- **Passing bodies:** during a forward dash the attacker does not collide with other standing characters (`PassThrough`), so it does not get
  caught on a target it only brushes. A target in the way stops the dash through the script, `StopDistance` from its centre.
- **Point-blank:** a target within `CloseDistance` when the dash starts is never locked on to, for the whole dash. There is no braking
  and no automatic turn. If its body is in the way, the attacker stops against it but can turn the camera and get past.
  The punch hits if the box touches the target. If the attacker has not got past the target, the punch comes at `LaunchDelay` and launches it:
  knockback, ragdoll and stun as in punch 4. A target that was passed and is then hit from behind gets the normal standing stun.
- The dash ends as soon as the forward punch hits.
- **Missing:** a forward dash that hits nobody stuns the attacker for `ForwardMissStun`. A punch pressed during that dash is dropped,
  and no other dash can start before the stun. Being hit during the dash does not count as a miss.
- **Hitting a block:** a forward dash into the front of a blocker counts as a miss: no damage, and the attacker is stunned for
  `ForwardMissStun` at once. A dash cannot start while the block button is held. See `block.md`.
- **Punching while dashing:** normal punches work during back and side dashes. Thrown during or just after a
  dash, a punch keeps checking for `PunchActiveTime` and stops at the first contact; its box moves and turns with the attacker. A punch pressed during a forward dash is
  kept and thrown when the dash ends with a hit, because the forward dash is already a punch. The forward dash is not a step of the punch chain.
- A dash is not slowed by the 50% walk speed of the punch chain.
- Being stunned, knocked down or killed ends the dash. A dash cannot be started while stunned or knocked down,
  so it does not break a combo. It is allowed while `GettingUp` is set. The escape dash is the one exception.
- The forward punch follows the knockdown rules: no hit on a target that is down, damage without stun while it is getting up.
- A dash can be used in the air. Gravity still applies.

**Known limit:** the client moves its own character. The server controls cooldowns for hits and attributes, but does not
stop a cheating client from moving itself.

## Lightning dashes
In lightning mode, side and back dashes are farther, faster, invisible and without the normal cooldown, up to 3 times. See `lightning-mode.md`.
`DashInput` sends them on the same remote with `true` as second argument. They set `Dashing` like normal dashes.
`AttackPose.Open` has an optional third argument for them that replaces `PoseMaxError`.

## Escape dash
The same button and directions, pressed while `KnockedDown` is set (from the launch until standing up). It does not work during a plain stun.
It works the same after a slam or an uppercut (`punch-chain.md`), which have a longer `KnockedDown`. Out of an uppercut it also works in mid-air.
- The character gets up at once and dashes. Distance, duration and steering are those of the normal dash in that direction.
  `Q` alone is forward, where the camera looks.
- It never punches, in any direction: no hit, no lock-on, no miss stun, and no slowing down at the end. A normal punch can be thrown during it.
- After it starts, the normal rules of getting up apply: for `Punch.GetUpTime` hits deal damage but do not stun or knock back, except the slam.
- Its cooldown is separate. It does not use or start `MainCooldown` or `SideCooldown`.
- **Shorter cooldown:** while the cooldown runs, every `HitsPerReduction` hits the player takes remove `ReductionTime` seconds, up to
  `MaxReduction` in total, so 30 seconds can become 20. Blocked hits and hits without damage do not count. Hits while the escape dash is ready
  are not saved up. The count starts again with each escape dash. The cooldown continues through death.
- A held block button does not prevent it. The block comes back when the dash is over.
- **Flow:** `DashInput` fires `EscapeDash` with the direction. `DashServer` checks that the player is alive and down and asks `EscapeCooldown`, then calls
  `Knockback.Recover` and fires `EscapeDash` back. The client moves its character once it is on its feet, so the dash starts one network round trip after the press.
- **Known limit:** nothing stops a forward escape dash at a character in the way. In a test it went through the Counter Dummy.

## Looks
The poses are moved by client scripts, on every client and for every player. Only `Motor6D.Transform` changes, so movement, hitboxes and damage do not notice it.

| Dash | Pose comes from |
|---|---|
| Left, right, back, forward | `ReplicatedStorage.Client.DashPose` |
| Escape dash | The same by direction of movement, forward without the punch |
| Forward dash that hits | `StarterPlayer.StarterPlayerScripts.TGBStandingIdle`, from the hit on |

**DashPose:** the body tips into the direction of the dash, both legs trail behind close together, the arm on the other side swings out, and it rises slowly out of that. Each direction has a first and a last pose, tables of angles at the top of the script; left mirrors right. The lower foot is kept on the ground. The pose lies on top of standing, walking and jumping and below punches, slam and uppercut. It ends early with `KnockedDown`, `Grabbed`, `Blocking`, `UsingSkill` or `SkillPose`. The left and right poses follow a clip of the owner; forward and back are our interpretation of its style.

Attributes of `ReplicatedStorage.Effects.DashPose`, all provisional:

| Attribute | Value | Meaning |
|---|---|---|
| `SideLean`, `ForwardLean`, `BackLean` | 45, 45, 36 | Degrees the body leans in the first pose |
| `RecoverTime` | 0.5 | Seconds from the end of the dash until the pose is gone, standing |
| `MoveRecoverTime` | 0.3 | The same while the character moves on |

`ReplicatedStorage.Client.DashBlend` makes the changes between poses soft: when a dash starts, ends or hits, the body goes on from the pose on screen and the difference dies away. It lies on top of all other scripted poses; `SwipePose.Restore` and `SwipePose.Update` call it.

Attributes of `ReplicatedStorage.Effects.DashBlend`, in seconds, all provisional:

| Attribute | Value | Meaning |
|---|---|---|
| `InTime` | 0.1 | Time into the pose of a dash. Larger: softer, but the pose shows later |
| `OutTime` | 0.26 | Time out of it, into standing, walking or running |
| `ImpactTime` | 0.08 | Time into the pose of the forward punch when it hits |
| `WalkTime` | 0.16 | Not a dash: time from standing into the first step of walking or running |
| `KeySmoothing` | 0.025 | How far the corners between the keyframes in `TGBStandingIdle` are rounded off. Read when Play starts |

Rocks pop up along the path and wind trails behind the character, in normal and escape dashes. See `visual-effects.md`.

## Two techniques the dash is built for
- **Side dash around:** dash left or right close to the target while turning the camera toward it, then punch.
- **Forward dash behind:** aim just beside the target, pass its shoulder, then turn the camera back sharply so the
  punch lands from behind.

## Where things are
| Path | Type | Role |
|---|---|---|
| `ReplicatedStorage.Client.DashInput` | Script (RunContext Client) | Input, movement, animations, touch button |
| `ReplicatedStorage.Client.DashPose` | ModuleScript | The poses, looks only |
| `ReplicatedStorage.Client.DashBlend` | ModuleScript | Soft start and end of the poses, looks only: `DashBlend.GetDirection`, `DashBlend.Start`, `Restore`, `Update` |
| `ReplicatedStorage.Client.DashEffect` | Script (RunContext Client) | Rocks and wind, looks only. See `visual-effects.md` |
| `ServerScriptService.Combat.DashServer` | Script | Cooldowns, `Dashing`, forward punch |
| `ServerScriptService.Combat.EscapeCooldown` | ModuleScript | Cooldown of the escape dash: `EscapeCooldown.TryStart`, `EscapeCooldown.CountHit` |
| `ServerScriptService.Combat.AttackPose` | ModuleScript | `AttackPose.Open`, `AttackPose.Get`: checked client position during a dash |
| `ReplicatedStorage.Shared.PassThrough` | ModuleScript | `PassThrough.Start(character, radius, includeLimp)`: turns collisions with nearby characters off, returns a function that turns them on. `includeLimp = true` also covers the loose limbs of knocked down characters |
| `ReplicatedStorage.Shared.CombatConfig` | ModuleScript | Numbers, under `Dash` |
| `ReplicatedStorage.Inputs.CombatContext.Dash` | InputAction | Bindings `Keyboard` (Q) and `Touch` |
| `ReplicatedStorage.Remotes.Dash` | RemoteEvent | Client to server: the direction, and `true` for a lightning dash |
| `ReplicatedStorage.Remotes.EscapeDash` | RemoteEvent | Client to server: the requested direction. Server to client: the same string, when allowed |
| `ReplicatedStorage.Remotes.Backhand` | RemoteEvent | Looks of the forward dash in lightning mode (`visual-effects.md`) |
| `ReplicatedStorage.Remotes.DashPose` | UnreliableRemoteEvent | Client to server, one CFrame, up to 60 times per second |
| `ReplicatedStorage.Animations.Dash` | Folder | `Forward`, `ForwardHit`, `Back`, `Left`, `Right`, with empty ids |
| `StarterGui.CombatGui.DashButton` | TextButton | Touch button |

**Attribute** `Dashing` on a character Model: the direction string while dashing, `"Escape"` during an escape dash, otherwise not set. Written only by `DashServer`.

**Attribute** `Direction` on `HumanoidRootPart.DashAttachment`, own client only: the direction, or `"Escape"`, while `DashInput` moves the character. Read by `DashBlend`.

**Attribute** `DashVisible` on the Player, own client only: true while a normal or escape dash moves the character, but not in a forward dash of lightning mode. Written by `DashInput`, read by `DashEffect`.

**Attribute** `EscapeReadyAt` on the Player: when the escape dash is ready again, in `Workspace:GetServerTimeNow()` time. Not set before the first use.
Written only by `EscapeCooldown`. The combat HUD shows it (`combat-hud.md`), as it does the normal dash cooldowns.

## Config (`CombatConfig.Dash`)
The distances, cooldowns, `ForwardDamage`, `ForwardMissStun`, `CatchSide` and the numbers under `Escape` were chosen or approved by the owner. **Every other value is provisional.**
`Forward.Duration`, `ForwardHitDelay` and `LaunchDelay` were 0.67, 0.3 and 0.4 until version 147 and were lowered between then and version 175, not by us. Times elsewhere on this page that depend on them were measured before that.

| Key | Value | Meaning |
|---|---|---|
| `Forward` | Distance 35, Duration 0.4, TurnRate 1080 | Studs, seconds, degrees per second |
| `Back` | Distance 25, Duration 0.4, TurnRate 1080 | |
| `Left`, `Right` | Distance 18, Duration 0.3, TurnRate 720 | |
| `MainCooldown` | 5 | Seconds, shared by forward and back, from the start of the dash |
| `SideCooldown` | 2 | Seconds, shared by left and right, from the start of the dash |
| `CooldownGrace` | 0.15 | Seconds the server accepts a dash early, for uneven network delay |
| `PunchActiveTime` | 0.2 | Seconds a normal punch keeps checking when thrown during or just after a dash |
| `PoseTail` | 0.3 | Seconds after a dash in which the client still reports its position |
| `PoseMaxAge` | 0.15 | Seconds before a report is too old to use |
| `PoseMaxError` | 20 | Studs a report may differ from what the server sees |
| `ForwardDamage` | 3 | Damage of the forward punch |
| `ForwardHitDelay` | 0.18 | Seconds from the start of the dash before it can hit |
| `ForwardHitStun` | 0.6 | Seconds the target is stunned |
| `ForwardMissStun` | 0.5 | Seconds the attacker is stunned when the forward dash hits nobody |
| `ForwardHitGrace` | 0.1 | Seconds the server keeps checking after `Duration` |
| `SlowDistance` | 14 | Studs before the end at which a forward dash starts to slow down |
| `EndSpeed` | 0.5 | Speed at the very end, as a share of the full speed |
| `CatchDistance` | 12 | Studs ahead at which a forward dash starts braking for a target |
| `CatchSide` | 1.5 | Studs to the side of the path, measured to the target's centre. Farther out, the target is passed |
| `StopDistance` | 3 | Studs from the target's centre at which the attacker stops |
| `FaceHoldTime` | 0.1 | Seconds the attacker keeps facing the target after stopping |
| `CloseDistance` | 12 | Studs between the two centres at the start. Up to this distance the dash does not lock on |
| `LaunchDelay` | 0.24 | Seconds from the start of the dash to the punch that launches |
| `HitboxSize` | 2, 5, 4 | Width, height and depth in studs |
| `HitboxDistance` | 2 | Studs from the attacker's centre to the box centre |
| `Escape.Cooldown` | 30 | Seconds, from the start of the escape dash |
| `Escape.CountHits` | "Received" | `"Received"`: hits the player takes shorten the cooldown. `"Landed"`: hits the player deals |
| `Escape.HitsPerReduction` | 5 | Hits needed for each reduction. With `"Landed"`, each target hit counts as one |
| `Escape.ReductionTime` | 1 | Seconds taken off each time |
| `Escape.MaxReduction` | 10 | Seconds that can be taken off one cooldown in total |

## Adding the animations
1. Make them for **R6** and put each asset id in the `AnimationId` in `ReplicatedStorage.Animations.Dash`. No code change is needed.
2. `Forward`, `Back`, `Left` and `Right` loop while the dash moves and stop when it ends.
3. `ForwardHit` is the punch. It plays once, from the moment the forward dash starts braking for a target,
   or `ForwardHitDelay` after the start when a point-blank target blocks the way. Contact is usually about
   0.2 seconds in, but varies from 0.1 (point-blank) to 0.3 (short distance). It does not play when nobody is in front.
4. All play at priority `Action`. An empty id is skipped. Animations do not trigger the hit.

## Using it from other scripts
- **Every new attack and skill** must call `EscapeCooldown.CountHit(target, attacker)` once for each target that lost health
  (`HealthService.ApplyDamage` returned more than 0). Both are character Models; dummies are ignored. Punches and the forward dash already do.
- Read `character:GetAttribute("Dashing")` to know if and where a character is dashing. For looks, use `DashBlend.GetDirection(character)` on the client: for the own character it does not wait for the server.
- When a script switches the pose of a character abruptly, for example just after a dash, calling `DashBlend.Start(character, "OutTime")` in the same frame makes the switch soft. The second argument is the name of one of the time attributes.
- For an attack whose box should move with the attacker, use `Hitbox.Follow(attacker, offset, size, endsAt, getRoot, accept?)`. It returns
  the targets at the first contact and the attacker's CFrame at that moment. It waits until contact or `endsAt` (an `os.clock()` time).
  `getRoot(attacker)` returns the root, or `nil` to cancel the attack. The box is drawn automatically.
