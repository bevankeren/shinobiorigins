# Fluffy — Shinobi Origins (`shinobiorigins`)

Modular Luau client project for **Shinobi Origins [RELEASE]**, structured identically to `linkstart` and `eldforge` and bundled into `main.lua` / `main_free.lua` via `build.ps1`.

## Verified Build Metadata
- **PlaceName:** `Shinobi Origins [RELEASE]`
- **PlaceId:** `134359460940511`
- **GameId:** `10773435967`
- **PlaceVersion:** `86` (verified live on `GaringKriuks` via `roblox-executor-mcp`; Max Level `100`, `7 HP/level`, Substitution, Playtime Rewards)
- **Creator:** `Anime Core Studio` (`CreatorId = 175661976`)
- **Script Dump (`v86`):** `C:\Users\bevan\Downloads\scripts-Shinobi-Origins-RELEASE-GaringKriuks-20261215T165119Z\scripts-Shinobi-Origins-RELEASE-GaringKriuks-20261215T165119Z`

## Initial Recon Snapshot (`PlaceVersion 85`)
- **Networking (Blink):** `ReplicatedStorage.BLINK_RELIABLE_REMOTE` (`RemoteEvent`), `ReplicatedStorage.BLINK_UNRELIABLE_REMOTE` (`UnreliableRemoteEvent`), wrapped by `ReplicatedStorage.network` (`_G._BLINK.BLINK` singleton) and `StarterPlayerScripts.client.net`; Cmdr remotes under `ReplicatedStorage.CmdrClient`.
- **Key Workspace folders:** `assets`, `quest_zones`, `forest`, `houses`, `Village` (plus live player characters & NPCs/Training Posts/Boss Lairs).
- **Key `ReplicatedStorage.shared.config` modules:** `anticheat`, `admin_roles`, `abilities`, `bosses`, `combat`, `dash`, `forge`, `items`, `jutsus`, `kuromu`, `mastery`, `modes`, `ninja_rank`, `party`, `progression`, `quests`, `rolls`, `shop`, `skill_tree`, `throwables`, `training_posts`, `trees`, `villages`.
- **Key `StarterPlayerScripts.client` modules:** `main`, `net`, `combat`, `combat_state`, `jutsus`, `chakra`, `dash`, `bosses`, `kuromu`, `quest_givers`, `quest_npcs`, `quest_zones`, `lock_on`, `aim`, `trees`, `tree_leap`, `wall_walk`, `surf`, `prompts`, `zones`, and `ui/` (`Vide`-based screens).
- **Verified Anti-Cheat Highlights (`shared/config/anticheat.luau`):**
  - Autoban after `3` kicks within `24h` (`24h -> 7d -> perm`).
  - Movement: `rate = 90`, `burst = 200`, `fly_seconds = 4` (`ground_studs = 12`), `noclip_thickness = 0.6`, `cast_still_studs = 12`, `CHAKRA.charge_move = 8`, `kick_after = 5` in `60s`.
  - Spam: `rate = 20/s`, `burst = 40`, `aim_update = 30/s`, `flood_per_second = 100`.
  - Perfect block bot check: `9/10` blocks under `human_reaction = 0.15s` flags `perfect_bot`.
  - Farm pacing: `missions_per_hour = 90`, `nonstop_hours = 6`, `break_minutes = 10`.

## Module Structure
- `src/01_core_state.lua` — Version Guard, shared runtime state (`ClientCtx`, `S`), verified AC/Staff constants, Blink resolver & movement primitives
- `src/02_action_loop.lua` — Combat / action loop, targeting, M1/jutsu/skill dispatch
- `src/03_anim_catalog.lua` — Animation catalog, telemetry & export
- `src/04_timing_runtime.lua` — Priority threat queue, block/dodge/parry timing runtime
- `src/05_target_progression.lua` — Target resolvers, NPC/mob/boss/training-post helpers & progression calculators
- `src/06_task_runner.lua` — Auto Leveling, quests, missions, rank exams & bosses
- `src/07_world_tasks.lua` — World tasks, travel, shops, forge, codes, daily rewards & server hop
- `src/08_overlay_guards.lua` — Character survival, Staff Guard (`admin_roles`), AC guards & ESP overlay
- `src/09_hud_lifecycle.lua` — Session utilities, webhooks, HUDs & cleanup
- `src/09_logo_asset.lua` — Brand logo asset loader
- `src/10_ui_builder.lua` — BeverlyLIB/Obsidian UI layout, SaveManager/ThemeManager & status bindings
- `build.ps1` — Concatenates `src/*.lua` into `main.lua` & `main_free.lua` with Luau block-balance verification
- `loader.lua` / `loader_free.lua` — Cache-busted remote bundle loaders

## Build

```powershell
powershell -ExecutionPolicy Bypass -File .\build.ps1
```
