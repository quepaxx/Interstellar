# Don't Wake the Giant! (working title)

Tiny thieves sneak around a sleeping giant's bedroom, steal oversized treasure and carry it
back to a safe zone — without waking him. Every noise from every player fills a **shared
alertness meter**. At 100% Grumble wakes up, stomps, swipes and roars until everyone escapes
or he gets sleepy again.

Roblox multiplayer (1–12 players), PC / mobile / console, built with **Rojo + Luau**.
UI icons are generated with **ForgeGUI** (see `docs/FORGEGUI_WORKFLOW.md`).

> This folder lives inside an unrelated repository (`Interstellar`). Nothing outside
> `DontWakeTheGiant/` belongs to the game.

---

## Quick start (beginner friendly)

### 1. Install the tools (one time)
1. **Roblox Studio** — https://create.roblox.com/ → *Start Creating*.
2. **Rojo 7.4.x**
   - Easiest: install [Rokit](https://github.com/rojo-rbx/rokit), then in this folder run:
     ```bash
     rokit install
     ```
     (`rokit.toml` pins `rojo 7.4.4`.)
   - Or download `rojo` from https://github.com/rojo-rbx/rojo/releases/tag/v7.4.4.
3. **Rojo Studio plugin** — in a terminal run:
   ```bash
   rojo plugin install
   ```
   Restart Studio. A **Rojo** button appears in the *Plugins* tab.

### 2. Option A — open the pre-built place (fastest)
```bash
rojo build default.project.json -o build/DontWakeTheGiant.rbxlx
```
Double-click `build/DontWakeTheGiant.rbxlx` to open it in Studio, then press **Play** (F5).

### 2. Option B — live sync while developing (recommended)
1. In this folder run:
   ```bash
   rojo serve
   ```
2. In Studio: **File → New → Baseplate**, then delete the `Baseplate` part and `SpawnLocation` in
   Workspace (the game builds its own lobby).
3. **Plugins → Rojo → Connect** (default `localhost:34872`). Scripts now sync live.
4. Press **Play** (F5). In the Output window you should see
   `[DWTG] Don't Wake the Giant server started` and `[DWTG] built map GiantBedroom`.

Rojo syncs *code and the instances declared in `default.project.json`*. It does **not** save or
publish your place — use **File → Save to Roblox** / **Publish to Roblox** for that.

### 3. Playing a test round
- Solo works: a round starts after the 20 s intermission (or type `;start` in chat — dev
  commands work automatically in Studio).
- **Test → Clients and Servers → 2–4 players** to test multiplayer locally.
- Useful dev chat commands (Studio, or UserIds in `GameConfig.Admin.UserIds`):
  `;start ;end ;wake ;sleep ;alert 80 ;event Sneeze|AlarmClock|Sleepwalk ;spawnloot GoldenTooth
  ;coins 5000 ;xp 1000 ;cosmetics ;upgrades ;resetprofile`
  Profile commands are refused on live (non-mock) data.

### DataStores in Studio
- With **Game Settings → Security → Enable Studio Access to API Services** OFF (default), the game
  uses *mock* in-memory profiles (HUD shows "Studio mock data"). Nothing is saved.
- With it ON (place must be published), Studio uses the separate `DWTG_PlayerData_DEV_v1`
  store, never production data (`DWTG_PlayerData_v1`).

---

## Controls

| Action | PC | Console | Mobile |
|---|---|---|---|
| Move | WASD | Left stick | Thumbstick |
| Sprint (loud) | Hold Shift | Click L3 (toggle) | Sprint button |
| Crouch / sneak (silent) | C (toggle) | B (toggle) | Crouch button |
| Steal / hide / interact | E (hold) | X | Tap the prompt |
| Drop last item | G | Y | Drop button |
| Sabotage | 1 / 2 / 3 | D-pad ← ↑ → | Sabotage buttons |
| Leave hiding spot | Space | A | "Leave hiding" |
| Close menu | Backspace / X button | B | X button |

---

## Project layout

```
default.project.json      Rojo tree (code + remotes + GameState + lighting/player settings)
src/shared/               -> ReplicatedStorage.Shared   (configs, constants, utilities)
src/server/               -> ServerScriptService.Server
  Main.server.luau          boots every service (Init -> Start)
  Services/                 one module per system (see CLAUDE.md for the list)
  Builders/                 procedural map / monster / loot / lobby generators
  Util/                     Net (remote guard + router), RateLimiter
src/client/               -> StarterPlayerScripts.Client
  Controllers/              input, audio, effects, monster animator, spectator, tutorial, UI
  UI/                       Theme, Kit (components), Hud, Menus, Overlays
tests/                    unit tests runnable outside Roblox (python3 tests/run_unit.py)
tools/                    Studio command-bar helpers (bake the map into Workspace to edit it)
docs/                     publishing, ForgeGUI workflow, marketing
```

All balancing lives in `src/shared/Config/*.luau`.

## Publishing & monetization
See **`docs/PUBLISHING.md`** — publishing the place, max players (12), devices, creating game
passes / developer products and pasting their IDs into `ProductConfig.luau`.

## Status
See `DEVELOPMENT_LOG.md` (what's done, what's verified, known issues) and `TESTING_CHECKLIST.md`.
