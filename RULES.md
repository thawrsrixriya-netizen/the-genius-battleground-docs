# Working rules

## 1. Editing scripts
- Start from the live script in Roblox Studio, never from an old copy or from `scripts/`.
- Change only what was asked. Do not rewrite, rename or delete unrelated code.
- Back up to ServerStorage before a big change.
- Test in Play mode, then save the place and note the version number.

## 2. Documentation after every finished task
- Add an entry at the top of `CHANGELOG.md`.
- Update or create the page in `systems/`.
- Export every added or changed script to `scripts/`, using the same folder layout as in the game.
- Commit and push.

## 3. Security
- Never put passwords, API keys, tokens, webhooks, e-mail addresses, real names, Roblox usernames or player UserIds
  in this repository, including in Issues. Replace admin UserIds in exported scripts with `0`.
- Do not insert Toolbox models that contain scripts without checking the scripts first.
- Never use `loadstring`, `require(<asset id>)` or HTTP calls to unknown sites.

## 4. When unsure
- Ask. Do not invent game rules, numbers or names.

## 5. Script ownership
- Not decided yet. If a second developer joins, list here who owns which scripts.
