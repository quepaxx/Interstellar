# CLAUDE.md — Don't Wake the Giant

Instructions for future Claude Code sessions working on this project.

## First thing every session
1. Read `DEVELOPMENT_LOG.md` (current phase, known bugs, pending tests) and continue from the last
   verified milestone. Don't rebuild finished systems.
2. The game lives in `DontWakeTheGiant/` inside an unrelated repo (`Interstellar`, a web proxy).
   Never modify files outside `DontWakeTheGiant/`.

## Tooling (verify, don't assume)
- Rojo 7.4.4 (`rokit.toml`). Build: `rojo build default.project.json -o build/DontWakeTheGiant.rbxlx`.
- Type-check: `rojo sourcemap default.project.json -o sourcemap.json` then
  `luau-lsp analyze --sourcemap=sourcemap.json --definitions=<globalTypes.d.luau> src`
  (definitions: luau-lsp repo `scripts/globalTypes.d.luau`; use a luau-lsp release that matches
  them). Expected leftovers: `Main.server.luau` dynamic require.
- Unit tests (no Roblox needed): `python3 tests/run_unit.py <path-to-luau-cli>`.
- Roblox Studio is NOT available in cloud sessions: never claim Studio tests passed.
- ForgeGUI is an MCP server (`mcp__ForgeGUI__*`). It generates images/sounds/3D and can publish
  Image/Audio/Model assets to the user's Roblox account (connection listed by
  `publication_connections_list`). Paid generations use credits: stop on `insufficient_credits`.
  Workflow: `docs/FORGEGUI_WORKFLOW.md`. Published image ids go in `src/shared/Config/UIAssets.luau`.

## Architecture rules
- Server-authoritative. Clients only send *requests*: remotes are declared in
  `default.project.json` (`ReplicatedStorage.Remotes`). Every client->server remote is connected
  via `Net.On` (rate limited + pcall) and every RemoteFunction action via `Net.Handle`.
- Services: `src/server/Services/*.luau`, each with `Init(registry)` and `Start()`. Cross-service
  calls go through the injected registry `S.<ServiceName>` (avoids circular requires). Add new
  services to `ORDER` in `src/server/Main.server.luau`.
- Replicated state: `ReplicatedStorage.GameState` attributes (RoundState, TimeLeft, Alertness,
  AlertTrend, MonsterState, PlayersAlive, MapId, VoteOptions, VoteTally) and player attributes
  (names in `Shared/Constants.luau`). Profile snapshot -> `ProfileUpdated` remote.
- Currency/XP only change in `ProgressionService` (AddCoins/SpendCoins/AddXP).
- Data: `PlayerDataService` (session-locked UpdateAsync, versioned schema; add migrations to the
  `migrations` table and bump `SCHEMA_VERSION`). Never hand out default data when a live load fails.
- Purchases: `PurchaseService.ProcessReceipt` is idempotent via `data.Receipts`. Product IDs only in
  `ProductConfig.luau`; id 0 = disabled/hidden. Never invent IDs.
- Maps: code-built by `Builders/<Builder>.luau`, registered in `MapConfig.luau`, must satisfy the
  MAP CONTRACT at the top of `BedroomBuilder.luau`. Monsters: `MonsterConfig` + `MonsterBuilder`.
- Monster animation is procedural on the client (`MonsterAnimator`), driven by model attributes
  `AnimState`, `Eyes`, `AttackTime`, `AnimStamp` set by `MonsterService`.
- UI: native Roblox GUI built in code (`src/client/UI`), styled by `Theme`, components in `Kit`.
  ForgeGUI images plug in through `UIAssets` with automatic fallbacks.
- No invented asset IDs anywhere (sounds in `AudioConfig` are empty until real uploads exist).

## Style
- Luau, tabs, `--!strict` for pure modules, `--!nonstrict` for modules handling dynamic data.
- Keep balancing numbers in `src/shared/Config/`. Prefer simple, reliable code.
- Update `DEVELOPMENT_LOG.md` after each milestone; commit with meaningful messages.
