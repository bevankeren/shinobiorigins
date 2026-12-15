# Shinobi Origins Workspace Rules (`AGENTS.md`)

Follow these rules for every code or feature change in this repository (`c:\Users\bevan\Documents\BeverlyHub\shinobiorigins`):

## 1. Release & Versioning Workflow (Mandatory on Every Change)

1. **Always bump the version on every change**
   - Increment the minor version by `+0.1` on every change (for example: `1.0` -> `1.1` -> `1.2`).
   - Update `ClientCtx.Version` in `src/01_core_state.lua` (which drives `S.version` and the in-game UI badge `v1.x` / `v1.x Free`).

2. **Always rebuild before committing**
   - Run `powershell -ExecutionPolicy Bypass -File .\build.ps1` and confirm exit code `0` and `Block check: OK`.
   - Keep generated outputs (`main.lua`, `main_free.lua`) in sync with `src/`.

3. **Always commit and push to GitHub after every change (when user approves pushing)**
   - Stage the modified `src/` files, rebuilt `main.lua` / `main_free.lua`, and any updated workspace files.
   - Commit with the new version noted in the commit message (e.g. `v1.1: ...`) and push to `origin main` so `loader.lua` / `loader_free.lua` and `Auto Re-Execute` (`queue_on_teleport`) always pull the latest build.

## 2. Project Architecture (Same Standard as `linkstart` & `eldforge`)

- Keep all source code modular under `src/` using the numbered module layout (`01_core_state.lua` through `10_ui_builder.lua`). Never edit `main.lua` or `main_free.lua` directly; always edit `src/` and run `build.ps1`.
- Use **BeverlyLIB / Obsidian** UI conventions, centralized `ClientCtx` + `S` config table, epoch-scoped connection/thread registry (`regConn`, `regTask`, `spawnLoop`), and a single clean unload/cleanup path.
- Keep build-dependent constants (`PlaceId`, `PlaceVersion`, Blink packet schemas, anti-cheat thresholds, staff IDs) in one named config block with their verified build recorded. Never invent remotes, field names, or offsets—verify against the live MCP client or the script dump (`C:\Users\bevan\Downloads\scripts-Shinobi-Origins-RELEASE-GaringKriuks-20261215T165119Z\scripts-Shinobi-Origins-RELEASE-GaringKriuks-20261215T165119Z`).

## 3. Shinobi Origins Anti-Cheat & Networking Guardrails (Verified `PlaceVersion 86`)

All automation MUST respect the server-enforced thresholds read from `ReplicatedStorage.shared.config.anticheat` and `admin_roles`:

- **Version Guard**: Halt/warn before initializing hooks or automation if `game.PlaceId ~= 134359460940511` or `game.PlaceVersion ~= 86` until the new build's anti-cheat and Blink schema are re-verified.
- **Reach & NPC Distance (`v86`)**: `REACH.flag_studs = 20` (`HIT FROM TOO FAR`), `NPC_FAR.flag_studs = 30` (`NPC FROM TOO FAR`), `strong_studs = 250` (`strong_kicks = 2` in `30d`). Always keep melee hits `<= 10.5` studs and glide within `<= 7` studs of quest givers before `quest_talk`/`quest_accept`.
- **Autoban Ladder (`AUTOBAN`)**: `enabled = true` — **3 kicks within 24 hours** triggers automatic escalating bans (`24h -> 7d -> permanent`). Never test reckless movement/spam loops on live accounts.
- **Movement (`MOVEMENT`)**:
  - `rate = 90` st/s, `burst = 200`, `sample_seconds = 0.1`, `pull_after = 60`, `kick_after = 5` in `60s`. Keep grounded glide speeds well below `90` st/s and never teleport-blink across large distances.
  - **No Flying**: `fly_seconds = 4`, `ground_studs = 12`, `min_drop = 4`, `fly_correct = true` -> always stay terrain-hugging/grounded; never hover `> 12` studs above ground.
  - **No Wall Noclip**: `noclip_thickness = 0.6`, `noclip_correct = true` -> use grounded obstacle avoidance/detours instead of clipping through solid walls.
  - **Cast & Chakra Movement**: Never move `> 12` studs during a still jutsu cast (`cast_still_studs = 12`) and never move `> 8` studs while charging chakra (`CHAKRA.charge_move = 8`).
- **Networking (`Blink`)**:
  - Game uses **Blink** (`ReplicatedStorage.BLINK_RELIABLE_REMOTE` / `BLINK_UNRELIABLE_REMOTE`, singleton `_G._BLINK.BLINK` in `ReplicatedStorage.network`). Always reuse the live client module (`ReplicatedStorage.network` / `StarterPlayerScripts.client.net`) instead of spawning a second Blink instance.
  - Respect `SPAM`: `rate = 20` msgs/s (`burst = 40`, `aim_update = 30/s`, `flood_per_second = 100`). Auto-kick triggers on `flood = 10/60s`, `bad_aim = 5/60s`, `chakra = 15/60s`, `cooldown = 15/60s`.
  - Always check live chakra (`CHAKRA.enforce = true`) and cooldowns (`COOLDOWN.enforce = true`, `latency = 0.35`, `slack = 0.1`) before firing skills/jutsus.
- **Auto Parry / Block (`PERFECT_BLOCK`)**:
  - Server flags `PERFECT BLOCK STREAK` (`perfect_bot`) if `>= 9` out of `10` blocks react faster than `human_reaction = 0.15s` (`off_seconds = 60`). Any auto-block/parry logic MUST enforce human-plausible timing / variance rather than instant sub-150ms robotic streaks.
- **Farming Pacing (`FARM`)**:
  - Server tracks `missions_per_hour = 90`, `nonstop_hours = 6`, `break_minutes = 10`. Pace quest/mission loops safely below 90/hr and support optional break pacing for long sessions.
- **Staff Guard (`admin_roles`)**:
  - Watch `GROUP_ID = 175661976` (`DEV_RANK = 250`), `DEVELOPERS = { 1783226619 }`, seeded staff (`1853407341`), and player attributes `admin_perms` / `admin_view_as`.
