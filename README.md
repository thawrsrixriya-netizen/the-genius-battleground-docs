# The Genius Battlegrounds (TGB): project docs (read this first)

Documentation for the Roblox game **The Genius Battlegrounds** (short name: **TGB**). It is the single source of truth
for any AI assistant or developer working on the game. It is separate from every other game's docs.

## Before working on the game
1. Read `RULES.md`.
2. Read the newest entries in `CHANGELOG.md`.
3. Read the page in `systems/` for the system you are about to touch.
4. Check the open Issues labelled `change-report`.

## Layout
- `README.md`: this file
- `RULES.md`: working rules
- `CHANGELOG.md`: every change to the game, newest first
- `systems/`: one page per game system
- `scripts/`: read-only snapshot of the game's scripts; the live code is in Roblox Studio
- `.github/ISSUE_TEMPLATE/change-report.md`: template for reporting a big change made by someone else

## Current state
- Latest documented place version: 189 (2026-12-29).
- Genre: open-arena PvP battlegrounds, free-for-all, no rounds.
- Body type: R6 for every character, both players and dummies. Make animations for R6.
- Built so far: R6 player spawning (`systems/player-spawning.md`), four training dummies (plain, blocking, blocking with a counter punch that knocks down, attacking) and a shared damage function that supports decimals (`systems/training-dummy.md`).
- Normal attack: a four-hit punch chain (click or hold; no jumping while the button is held) with stun, a 50% slow while punching, ragdoll knockback, protection while knocked down (except from the slam) and visible red hitboxes (`systems/punch-chain.md`). Rocks and dust scatter where a knocked back target lands (`systems/visual-effects.md`). Punches 1 to 4 are swipes of the right hand with ragged lightning that hints at claw marks, moved by a client script; the fourth has a much stronger effect (`systems/visual-effects.md`). No uploaded animations yet; its timings are provisional.
- Slam: the fourth punch thrown in the air drives the target into the ground and keeps it down for 2 seconds instead of 1.5, even through a block. It also hits targets that are lying or getting up, with full effect (`systems/punch-chain.md`). Rocks, pebbles and dust scatter where the target lands (`systems/visual-effects.md`). The attacker tips over sideways, rolls once around its own long axis while the right arm comes down, and lands on the right hand, with lightning along the hand during the attack and a few small rocks at the landing, moved by a client script. Its numbers are provisional.
- Uppercut: the fourth punch while punch and jump are both held throws the target straight up and keeps it down for 2.2 seconds. It hits 0.35 seconds after its start, later than the other punches (`systems/punch-chain.md`). Rocks and dust scatter where the target falls back to the ground (`systems/visual-effects.md`). The attacker dips, turns once around the upright axis like a spinning top and swipes the right hand up past the head, with lightning along the hand, moved by a client script. Its other numbers are provisional.
- Dash: forward with a punch, back, left and right, steered with the camera (`systems/dash.md`). Rocks line the path and wind follows the player (`systems/visual-effects.md`). The body tips into the direction of the dash with both legs trailing close together and the outer arm out, and rises slowly out of it, moved by client scripts; left and right follow a clip of the owner, forward and back are our interpretation, and all values are provisional.
- Escape dash: a dash pressed while knocked down, with its own 30-second cooldown that gets shorter as the player is hit (`systems/dash.md`).
- Block: hold `F` to stop attacks from the front and stun the attacker (`systems/block.md`). No animation yet; a blue shield shows it.
- Skills: slot 1 (`1`) is the Shock Grab, which pulls everyone in a square ahead, shocks the nearest and throws them behind the user. Slot 2 (`2`) is the Volt Rush, an invisible dash through the first enemy ahead, or behind while holding `S`, that stuns it so a combo can go on, also after an uppercut. Slot 3 (`3`) is the Storm Field, which pulls everyone in a larger square ahead into the air, shocks them while the user is free to hit them, and flings them apart. Slot 4 (`4`) is the Volt Counter, a 1-second stance that turns a hit into eight dashes through the attacker and a wound-up punch that explodes (`systems/skills.md`). Every player has all four, because there is no character selection yet. A skill used in the air lets its user fall to the ground. The Shock Grab has an animation for both characters, raised rocks and ragged lightning (`systems/visual-effects.md`); the other skills have no animations yet.
- Lightning mode: `R` gives 20 seconds of invisible long side and back dashes, stronger punches, one stronger skill, a wider block and one automatic dodge (`systems/lightning-mode.md`). Electricity crawls over the arms and legs while it is on, the swipes of normal punches, the slam and the uppercut have a stronger effect, and its dashes turn the body into static and lightning; the forward dash ends with a backhand (`systems/visual-effects.md`). Every player has it. Turning it on takes 1.6 seconds: the hands come out of the pockets, the arms open to the sides, slanting down, while the body floats and the electricity catches, and it lands on the right hand, moved by a client script. Its values are provisional.
- Run mode (`Ctrl`, 24 instead of 16 studs per second) and shift lock (`Shift`), both on/off presses (`systems/movement.md`). A dash while walking and every escape dash also turn run mode on. Keyboard and mouse only for now.
- Movement animation: walking, running, stopping, jumping and landing in every direction, moved by a client script without uploaded animations; the left hand is in the pocket while walking (`systems/movement-animation.md`). Its values are provisional.
- Combat HUD: dash cooldown icons, four skill slots, an `R` slot and an ultimate bar (`systems/combat-hud.md`). The dash icons, skill slots 1 to 4 and the `R` slot show real values; the rest are placeholders.
- Maximum health is 100 for now.
- Not built yet: block animation, animations for skills 2 to 4, ultimates, playable characters, money, kills and emotes.
