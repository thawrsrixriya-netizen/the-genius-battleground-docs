# Combat HUD

## Purpose
Shows the cooldowns, the ultimate bar and the skill slots at the bottom centre of the screen. Display only: it decides no gameplay.

**Works now:** the dash cooldown icons, skill slots 1 and 2 (`skills.md`) and the `R` slot (`lightning-mode.md`).
**Placeholders:** skill slots 3 and 4 and the ultimate bar. They stay empty, and no keys are bound to them. The slots themselves cannot be tapped;
on touch a skill has its own button in `StarterGui.CombatGui`.

## Layout
From top to bottom: cooldown icons at the left end with the word `ULTIMATE` at the right end, the thin ultimate bar with pointed ends,
then four square slots with a smaller rounded `R` slot to their right.
- Designed for a screen 620 pixels high and scaled with the screen height, between 0.6 and 1.6 times.
- On touch it moves to the **top** centre, because the thumbstick and the `BLOCK`, `DASH`, `PUNCH` and jump buttons fill the bottom.

## Cooldown icons
Modelled on a recording from the owner.
- Nothing is drawn while everything is ready. Each running cooldown is one round icon.
- The disc starts red. A dark wedge grows clockwise from the top, so red is the time left. There is no number.
- When the time is over, the icon shrinks to a dot and disappears, and the icons to its right slide left. New icons are added on the right.
- Using the same thing again refills its icon in place with a short flash. A cooldown that only gets shorter does not flash.

| Icon id | Arrow | Cooldown |
|---|---|---|
| `MainDash` | Up for forward, down for back | `Dash.MainCooldown` |
| `SideDash` | Left or right | `Dash.SideCooldown` |
| `Escape` | Up, with a line under it (getting up from the ground) | `Dash.Escape.Cooldown`, jumps ahead when hits shorten it |

The arrow is the direction last used. Forward and back share one cooldown and one icon, and so do left and right.

## Where things are
| Path | Type | Role |
|---|---|---|
| `StarterGui.CombatHud` | ScreenGui | All visuals. `ResetOnSpawn` is off. Colours, sizes and fonts can be edited here |
| `StarterGui.CombatHud.Root.Cooldowns.IconTemplate` | Frame | Copied for each cooldown icon. The arrow is drawn with `Path2D`, no image asset |
| `ReplicatedStorage.Client.CombatHud` | ModuleScript | Draws the HUD; the functions below |
| `ReplicatedStorage.Client.DashCooldownHud` | Script (RunContext Client) | Connects the dash attributes to the icons |
| `ReplicatedStorage.Client.SkillInput` | Script (RunContext Client) | Fills the skill slots and shows their cooldowns |

Do not rename the instances inside `StarterGui.CombatHud`: the module finds them by name.

**Attributes** on the Player, set by `DashInput` on that player's own client only (the server and other players do not see them):
- `MainDashReadyAt`, `SideDashReadyAt`: when that dash is ready again, in `Workspace:GetServerTimeNow()` time. Not set before the first use.
- `MainDashDirection`, `SideDashDirection`: `"Forward"`, `"Back"`, `"Left"` or `"Right"`. Set just before the matching `ReadyAt`.

`EscapeReadyAt` is written by the server (`dash.md`).

## Using it from other scripts
From a client script: `local CombatHud = require(ReplicatedStorage.Client.CombatHud)`. Every `readyAt` is in `Workspace:GetServerTimeNow()` time.

| Function | Use |
|---|---|
| `CombatHud.SetSlot(slot, skillName?, image?)` | Fills a slot. `slot` is `"1"`, `"2"`, `"3"`, `"4"` or `"R"`. Only the slot: empties it |
| `CombatHud.ShowSlotCooldown(slot, readyAt, duration)` | Covers the slot with a dark shade that drains downward, and shows the seconds left |
| `CombatHud.ShowSlotActive(slot, activeUntil?)` | Gives the slot a bright blue outline and shows the seconds left in blue, for a skill that stays on. `nil` turns it off early |
| `CombatHud.SetUltimate(share)` | Fills the ultimate bar, 0 to 1 |
| `CombatHud.ShowCooldown(id, { Rotation, Ground? }, readyAt, duration)` | A round icon. `Rotation` in degrees, 0 = up |

The `R` slot is small, so its name is hidden while it shows seconds.

There are no config keys. The layout constants are at the top of the module.
