# Development plan

Shortest path to a playable prototype, then the roadmap. Priorities follow the brief: P0 must
ship, P1 if stable, P2 post-launch.

## Milestone 1 — playable bedroom (P0 core) — CODE COMPLETE, awaiting Studio test
Bedroom map, Grumble, round state machine, loot + rarities, inventory, extraction, shared
alertness, monster AI (sleep → wake → chase → attacks → search → back to sleep), hiding,
elimination/spectating, rewards, persistent data, HUD, mobile controls, server validation.

## Milestone 2 — progression & retention (P0/P1) — CODE COMPLETE, awaiting Studio test
Coins/XP/levels, upgrade shop, cosmetics (+loadouts), daily rewards, tutorial, settings,
results screen, sabotage (3), random events (3), analytics hooks, admin commands.

## Milestone 3 — monetization (P1) — CODE COMPLETE, needs product IDs
Game passes (VIP, Double XP, Extra Loadouts, Premium Bundle) + developer products with
idempotent receipts. Requires creating products in the Creator Dashboard (docs/PUBLISHING.md).

## Milestone 4 — verification & polish (next)
1. Run TESTING_CHECKLIST.md in Studio; fix issues found (expect tuning of monster speed,
   alertness rates, loot values).
2. Audio: generate/upload sounds (ForgeGUI or own recordings), fill AudioConfig.
3. Finish the ForgeGUI icon set (credits needed) and thumbnails.
4. Console navigation pass; then advertise console support.
5. Performance capture on a mid-range phone (MicroProfiler) — part counts are modest
   (~400 map parts) but must be measured.

## P2 (post-launch)
Map voting UI is implemented and appears automatically once a second map is enabled.
Next maps reuse every system: Chef Chomps' kitchen → Unit Z-9's lab → Emberbelly's cave →
Grandpa Grumps' living room. Each needs: a builder satisfying the MAP CONTRACT, a monster
entry + builder, and `Enabled = true` in MapConfig. Then: rebirth (implemented, behind
`GameConfig.Features.Rebirth`), quests, weekly challenges, global leaderboards (OrderedDataStore).
