# Testing checklist

Legend: ✅ verified · ⏳ pending (needs Roblox Studio / live servers) · ❌ failing

Everything marked ⏳ has **not** been run. Studio is not available in the cloud dev environment
used so far, so only static checks and pure-logic unit tests have been executed.

## Automated / static (run outside Roblox)
| Check | Status | How |
|---|---|---|
| Rojo project builds a place file | ✅ | `rojo build default.project.json -o build/DontWakeTheGiant.rbxlx` |
| Type-check against Roblox API definitions (luau-lsp) | ✅ (only expected dynamic-require warning) | see CLAUDE.md |
| Unit tests: formatting, XP curve, player scaling, upgrades, loot tables & roll distribution, cosmetics data, economy sanity (143 checks) | ✅ | `python3 tests/run_unit.py <luau>` |

## Core gameplay (Studio, Play solo)
| Test | Status |
|---|---|
| Output shows "server started" + "built map GiantBedroom", no errors | ⏳ |
| Lobby builds, spawn works, menu stands open menus | ⏳ |
| Round starts after intermission; `;start` skips intermission | ⏳ |
| Players teleported into bedroom & frozen for 5 s | ⏳ |
| Loot spawns on markers with rarity rings/glow; prompts show name + value | ⏳ |
| Stealing adds to backpack, segments colored by rarity, speed slows with weight | ⏳ |
| Backpack full message at capacity | ⏳ |
| Drop (G) re-spawns the item in front & adds noise | ⏳ |
| Extraction pad secures loot, banner + leaderstats "Loot" updates | ⏳ |
| Alertness rises from sprinting / jumping / creaky boards / loot; decays when quiet | ⏳ |
| Crouching on creaky boards makes no noise | ⏳ |
| Grumble twitches at 40%, peeks at 70%, wakes at 100% (stand-up tween) | ⏳ |
| Grumble chases, pathfinds, does not leave the room, doesn't get stuck | ⏳ |
| Stomp: red circle telegraph → damage 50 + knockback; Swipe frontal; Roar slows | ⏳ |
| Hiding: prompt hides (invisible, anchored), Space/A/button leaves, 20 s cap, capacity | ⏳ |
| Grumble returns to bed after ~38 s awake and alertness resets to 35 | ⏳ |
| Final escape at 3:00 forces him awake; round ends after 30 s | ⏳ |
| Death → loses carried loot, respawns in lobby, spectator bar appears | ⏳ |
| Results screen: podium, coins, XP, personal best | ⏳ |
| Next round starts cleanly (no leftover monster, loot, traps, map) | ⏳ |
| Random events: Sneeze, Alarm clock (can be switched off), Sleepwalk (contact damage) | ⏳ |
| Sabotage: squeaky toy, banana stun (immunity after), fake treasure; placement rules | ⏳ |
| Tutorial hints appear for a new profile and can be skipped | ⏳ |
| Procedural monster animation looks right (sleep breathing, walk, attacks, eyes) | ⏳ |

## Multiplayer (Test → Clients and Servers)
| Test | Status |
|---|---|
| 2 players grab the same loot simultaneously → only one gets it | ⏳ |
| 4 / 8 / 12 players: alertness pacing feels fair | ⏳ |
| Player leaves mid-round: no errors, results still correct | ⏳ |
| Player joins mid-round: stays in lobby / spectates, joins next round | ⏳ |
| Traps trigger on others, never on owner | ⏳ |

## Data (enable Studio API access, published place)
| Test | Status |
|---|---|
| New profile created with defaults | ⏳ |
| Coins / upgrades / cosmetics persist across sessions | ⏳ |
| Studio uses DEV store (`DWTG_PlayerData_DEV_v1`) | ⏳ |
| Failed load → DataLoaded false, rewards blocked, no default overwrite | ⏳ |
| Two servers: session lock prevents overwriting | ⏳ |
| BindToClose saves on shutdown | ⏳ |
| Daily reward: claim once per UTC day; streak resets after a missed day | ⏳ |

## Purchases (after creating products)
| Test | Status |
|---|---|
| Game pass purchase grants perks immediately and on rejoin | ⏳ |
| Developer product grants once; duplicate receipt does not double-grant | ⏳ |
| Products with Id 0 hidden; "coming soon" text when none configured | ⏳ |

## UI / platforms
| Test | Status |
|---|---|
| Desktop 16:9, ultrawide, small window — no overlap/clipping | ⏳ |
| Phone (Studio device emulator): buttons reachable, thumbstick clear, text readable | ⏳ |
| Tablet | ⏳ |
| Gamepad: menus focus first button, B closes, all actions mapped | ⏳ |
| All shop/menu buttons perform their action | ⏳ |

## Security (use a test client / exploit-free remote spam)
| Test | Status |
|---|---|
| Spamming remotes is rate limited and logged | ⏳ (logic reviewed) |
| Invalid args (wrong types, unknown ids) rejected | ⏳ (logic reviewed) |
| Collecting loot from >14 studs rejected | ⏳ (logic reviewed) |
| No remote can change coins, XP, alertness or inventory directly | ✅ by design (no such remotes exist) |
