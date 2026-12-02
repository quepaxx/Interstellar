# Asset licenses & sources

All game content is original.

| Asset | Source | License / ownership | Notes |
|---|---|---|---|
| Bedroom map, lobby, Grumble monster, all loot/trap props, backpacks, trails | Procedurally generated from Roblox primitives by code in `src/server/Builders/` | Original work of this project | No Toolbox assets, no meshes, no external textures |
| Fonts (FredokaOne, GothamBold) | Roblox built-in `Enum.Font` | Provided by Roblox for use in experiences | |
| HUD icons: Coin, Alert, Backpack, Stealth, Stamina | Generated with ForgeGUI (`generation_gui`), published to the developer's Roblox account via ForgeGUI | Generated for this project; subject to ForgeGUI's terms of service — verify commercial-use terms on your ForgeGUI plan | Roblox Image ids: Coin 85737224812048, Alert 76840840396398, Backpack 80049058164364, Stealth 75000968761620, Stamina 104288875995252 (owner: developer's user account). Artifact refs in `UIAssets.luau` |
| Sounds | **None yet** | — | `AudioConfig.luau` ids are intentionally empty. Record each sound here when added. |
| Music | **None yet** | — | Do not use copyrighted music. |

Rules:
- Do not assume Toolbox assets are safe to use. If one is ever added, record creator, asset id,
  and the permission/licence here.
- Monster / map names (Grumble, Chef Chomps, Unit Z-9, Emberbelly, Grandpa Grumps) are provisional
  working names; check for conflicts before launch marketing.
