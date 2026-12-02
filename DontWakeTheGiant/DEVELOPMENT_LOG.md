# Development log

## Current phase
**Milestone 1–3 code complete → awaiting first Studio play-test (Milestone 4).**
Nothing has been run inside Roblox Studio yet (cloud environment, no Studio). Treat every
gameplay behaviour as unverified until TESTING_CHECKLIST.md is worked through.

## Session 1 — 2026-12-02

### Environment findings
- Repo `quepaxx/Interstellar` is an unrelated web proxy; the game was created in a new
  `DontWakeTheGiant/` folder. No existing Roblox/Rojo project or place files existed.
- Rojo 7.4.4 downloaded and used for builds (pinned in `rokit.toml`).
- luau-lsp 1.63.0 + Roblox type definitions used for static analysis.
- ForgeGUI: available as an MCP server with GUI image / audio / 3D generation and Roblox
  publishing through the user's connected account. 5 icons generated, then the account ran out
  of credits (`insufficient_credits`, 288 available vs 1600 needed); paid calls stopped.
- Lune (to execute builders headlessly) could not be installed — the download was blocked by
  the session's permission policy.

### Completed (code)
- Rojo project: remotes + GameState declared in `default.project.json`, lighting/player settings.
- Server services: PlayerData (session-locked, versioned, retries, autosave, BindToClose, Studio
  mock/DEV store), Progression, Upgrades, Cosmetics (+loadouts, visuals), Daily rewards,
  Purchases (idempotent receipts), Analytics wrapper, Map (collision groups, templates),
  Lobby (status board, best-heists board), Round state machine, Inventory, Loot, Extraction,
  Movement (stamina, slows, stuns, jump detection), Alertness, Monster AI, Hiding, Sabotage,
  Random events, Rewards, Admin commands.
- Builders: Giant's Bedroom (~3 risk zones, climbable routes, tunnel, 6 hiding spots, noisy
  floorboards, alarm clock, 2 extraction zones), Grumble rig, 21 loot models + 3 trap props,
  lobby (menu stands, VIP lounge, tutorial signs, map preview).
- Client: input (PC/console/mobile), HUD, menus (upgrades, cosmetics, premium, daily, profile,
  rebirth, settings), overlays (toasts, banners, results, voting, loading, tutorial, spectator),
  procedural monster animation, effects/camera shake, audio manager, spectator, tutorial.
- ForgeGUI icons published to Roblox and wired in `UIAssets.luau`: Coin, Alert, Backpack,
  Stealth, Stamina (all moderation-approved).
- Docs: README, CLAUDE, DEVELOPMENT_PLAN, TESTING_CHECKLIST, ASSET_LICENSES, docs/PUBLISHING,
  docs/FORGEGUI_WORKFLOW, docs/MARKETING. Tools: `tools/BakeMap.luau`.

### Verified
- `rojo build` succeeds; attributes/properties serialize as expected.
- luau-lsp analysis: clean except the intentional dynamic `require` in `Main.server.luau`.
- Unit tests (`python3 tests/run_unit.py`): 143/143 pass.
- Script cross-checks: every `S.Service.Fn` call resolves; every remote/request action used by
  the client is declared and handled on the server.

### Files created
Everything under `DontWakeTheGiant/` (no files outside it were modified).

### Known risks / things to check first in Studio
1. **Monster humanoid with non-colliding parts**: relies on Humanoid hip-height floor support
   (standard for NPCs). If Grumble sinks or floats, adjust `HIP_HEIGHT` in MonsterBuilder or make
   the feet collide with the "Default" group only.
2. Grumble may step up onto furniture if Humanoid floor raycasts ignore collision groups —
   cosmetic; fix by lowering furniture or adding invisible floor-only colliders.
3. Monster facing during attacks sets `root.CFrame` directly; check it doesn't jitter.
4. Stand-up / lie-down transitions are tweened on the server; verify smoothness on clients.
5. Balance values (monster speeds 13/19 vs player sprint 22, alertness rates, loot values) are
   first guesses.
6. Topbar spacing: HUD uses `ScreenInsets.CoreUISafeInsets` plus a 58px top offset; may leave a
   gap on some devices.
7. Disabled buttons: `GuiButton.Active = false` may still fire `Activated`; server validation
   makes this harmless, but buttons may need an explicit guard for nicer UX.

### Pending
- Every ⏳ item in TESTING_CHECKLIST.md.
- Audio assets (none exist; AudioConfig ids empty).
- Remaining 11 ForgeGUI icons (needs credits) and thumbnails.
- Creating game passes / developer products and pasting IDs (user's Creator Dashboard).

### Manual Studio actions required
See README "Quick start" and docs/PUBLISHING.md.

### Next tasks
1. Studio play-test solo → fix runtime errors from Output.
2. Multiplayer local test (4 players) → tune alertness/monster.
3. Audio pass, remaining icons, console navigation check, mobile layout check.
