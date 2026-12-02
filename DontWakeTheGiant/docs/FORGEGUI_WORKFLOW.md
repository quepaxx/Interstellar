# ForgeGUI workflow

## What ForgeGUI is in this setup (verified)
ForgeGUI is connected to Claude Code as an **MCP server**. Verified capabilities
(`asset_capabilities`, checked 2026-12-02):
- `generation_gui` — generates GUI image assets (`gui_icon`, `gui_panel`, `gui_button`,
  `gui_frame`, `gui_asset`). Returns an `artifact_ref`. **Does not insert into Studio.**
- `generation_sound_effect` / `generation_music` — audio (can publish straight to Roblox).
- `generation_model_3d`, `generation_rig_3d`, `generation_animate_3d` — 3D (not used yet).
- `artifact_publish` — publishes an Image / Audio / Model artifact to Roblox using the user's
  connected Roblox account (personal OAuth connection) and returns a Roblox **asset id**.
- Paid generations consume ForgeGUI credits (≈1600 credits per GUI image at time of writing).

ForgeGUI does **not** produce Roblox GUI instance trees, so layout is native Roblox GUI built in
code (`src/client/UI`) and ForgeGUI supplies the artwork. This keeps everything under Rojo/Git
control: nothing in Studio can be overwritten by a Rojo sync.

## Pipeline
1. Generate an image with `generation_gui` (type `gui_icon` for HUD icons), transparent
   background, house palette: purple #7655E8, teal #27C7B8, gold #FFC83D, red #FF5252,
   green #53D769, dark #24243A; bold dark outline, chunky cartoon style, no text.
2. Publish with `artifact_publish` (asset_type `Image`, destination = the Roblox connection).
3. Poll `publication_status` until `asset_id` appears (moderation must pass).
4. Put `rbxassetid://<asset_id>` into `src/shared/Config/UIAssets.luau` under the matching key.
   `Kit.Icon` automatically switches from the styled fallback to the image.
5. Record it in `ASSET_LICENSES.md`.

## Current icon set
| Key | Status |
|---|---|
| Coin, Alert, Backpack, Stealth, Stamina | Generated; see `UIAssets.luau` for published ids |
| Trophy, Gift, Shop, Settings, SqueakyToy, BananaPeel, FakeTreasure, VIP, XP, Heart, Extract | **Not generated — account ran out of credits.** Fallback shapes are used. Prompts below. |

### Prompts for the remaining icons (re-use after topping up credits)
- Trophy: "chunky golden cartoon trophy cup with a star, gold #FFC83D, bold dark outline…"
- Gift: "cartoon gift box, purple #7655E8 wrapping, gold bow, small calendar tag…"
- Shop: "small cartoon market stall with striped purple and teal awning…"
- Settings: "chunky cartoon gear cog, light gray with teal center…"
- SqueakyToy: "pink rubber squeaky toy shaped like a round cartoon pig, sound lines…"
- BananaPeel: "slippery cartoon banana peel lying flat with a sparkle…"
- FakeTreasure: "small cartoon treasure chest with a mischievous grin and a purple ? puff…"
- VIP: "chunky golden cartoon crown with purple gems, sparkles…"
- XP: "chunky cartoon five-pointed star, glowing teal #27C7B8…"
- Heart: "glossy cartoon heart, red #FF5252 with white shine…"
- Extract: "cartoon mouse-hole doorway glowing green #53D769 with an arrow into it…"
All: "Roblox game UI icon … bold dark outline, rounded cartoon style, soft drop shadow, centered on
transparent background, no text."

### Audio
`AudioConfig.luau` ids are empty (silent). `generation_sound_effect` with
`delivery = { mode = "publish", platform = "roblox", connection_id = … }` can create and publish
snore / stomp / roar / pickup sounds once credits are available; paste the resulting ids.
