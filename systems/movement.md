# Run mode and shift lock

## Purpose
Run mode makes the player faster. Shift lock makes the mouse turn the camera and keeps the character facing where the camera looks.

## Controls
| Key | Action |
|---|---|
| `Ctrl` (left or right) | Turns run mode on, and off again |
| `Shift` (left or right) | Turns shift lock on, and off again |

Both are presses, not holds. Keys typed into a text box or the chat do nothing. **There is no touch button and no gamepad button for either yet.**

## Run mode
- Normal speed is 16 studs per second, running is 24 (`Run.SpeedMultiplier` 1.5). It works in every direction.
- **Slowdowns pause it.** While punching or blocking the player moves at 50% of the *normal* speed (8), not of the running speed. A stun or a skill
  still means 0. When the slowdown ends, the player runs again without pressing anything.
- Dashes have their own speed and are not changed.
- **A dash while walking turns run mode on**, in any direction, so the player runs when the dash ends. It stays on until `Ctrl` is pressed. A dash from standing still
  and a refused dash do not turn it on. `RunInput` sees a dash through `MainDashReadyAt` and `SideDashReadyAt` (`combat-hud.md`), and a lightning dash
  through `LightningDashAt` (`lightning-mode.md`).
- **Every escape dash turns run mode on**, with or without a movement key. `RunInput` listens to the server's answer on the remote `EscapeDash`.
- Run mode stays on after dying and respawning, until the player turns it off.
- `RunInput` sends the new state to the server. `RunServer` stores it in the Player attribute `RunMode` and calls `MoveSpeed.Set(humanoid, "Run", ...)`.

### Animation slot
`ReplicatedStorage.Animations.Movement.Run` (R6, looped, empty for now). Set its `AnimationId` and it plays while the player really runs: run mode on,
moving, on the ground and not slowed down. Priority `Movement`: above the default walk, below every attack. While it is empty, the run of `movement-animation.md` plays. The slots `Walk`, `Stop` and `Jump` beside it are described there too.

## Shift lock
- The mouse is locked to the centre of the screen and its arrow is hidden. A white chevron marks that point, and the character stands to its left.
- The camera moves `ShiftLock.CameraOffset` to the right of the character. In first person there is no offset.
- **Facing:** the body turns with the camera at once, so punches, skills and the front of a block point where the camera looks.
- **No turning** while the character has `Stunned`, `Grabbed` or `UsingSkill`. The camera can still look around, and the body turns to it when that ends.
  A character that is knocked down lies limp and does not turn either.
- **Dashes** keep their own rules (`dash.md`). After a forward dash that locked on to a target, the body turns back to the camera.
- Shift lock stays on after a respawn.
- Roblox's own shift lock is off (`StarterPlayer.EnableMouseLockOption` = false). Do not turn it on: both would react to Shift.

## Scripts and instances
| Path | Type | Role |
|---|---|---|
| `ServerScriptService.Combat.RunServer` | Script | Sets the running speed, also after a respawn |
| `ReplicatedStorage.Client.RunInput` | Script (client) | Reads the key, plays the run animation |
| `ReplicatedStorage.Client.ShiftLock` | Script (client) | The whole shift lock |
| `ServerScriptService.Combat.MoveSpeed` | ModuleScript | Combines running with slowdowns (`punch-chain.md`) |
| `ReplicatedStorage.Inputs.CombatContext.Run`, `.ShiftLock` | InputAction | Key bindings `Keyboard` and `KeyboardRight` |
| `ReplicatedStorage.Remotes.Run` | RemoteEvent | Client to server: `true` or `false` |
| `ReplicatedStorage.Animations.Movement.Run` | Animation | Empty slot |
| `StarterGui.ShiftLockGui.Marker` | Frame | The chevron: two white bars in a frame turned by 45 degrees, 17 x 12 pixels |

## Config values (`ReplicatedStorage.Shared.CombatConfig`)
| Key | Value | Meaning |
|---|---|---|
| `Run.SpeedMultiplier` | 1.5 | Running speed as a share of the normal speed. **Provisional** |
| `ShiftLock.CameraOffset` | `Vector3.new(1.75, 0, 0)` | Studs to the right, up and back. Measured from the owner's reference picture |

## Rules for other scripts
- Read `player:GetAttribute("RunMode") == true` to know whether run mode is on. It is also `true` while a slowdown pauses the run.
- Do not write `Humanoid.CameraOffset`, `UserInputService.MouseBehavior`, `UserInputService.MouseIconEnabled` or the user setting `RotationType` on the client. `ShiftLock` uses them.
- A client script that turns `Humanoid.AutoRotate` off must expect `ShiftLock` to turn it on again after a stun, unless `HumanoidRootPart.DashAttachment` exists.
