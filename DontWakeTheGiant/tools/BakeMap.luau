-- Studio COMMAND BAR helper (View -> Command Bar). Paste the lines below and press Enter.
-- It builds the code-defined map / monster / lobby into Workspace so you can LOOK at them or
-- hand-edit a copy in Edit mode. The live game still builds maps from code at server start,
-- so edits made here are NOT used by the game unless you port them back into
-- src/server/Builders/*.luau (or switch MapService to load a saved model).
--
-- Requires the project to be synced (rojo serve + plugin) or opened from the built place.

local Builders = game.ServerScriptService.Server.Builders
local old = workspace:FindFirstChild("DWTG_Preview")
if old then old:Destroy() end
local preview = Instance.new("Folder")
preview.Name = "DWTG_Preview"
preview.Parent = workspace
require(Builders.BedroomBuilder).Build(Vector3.new(0, 0, 0)).Parent = preview
require(Builders.LobbyBuilder).Build(Vector3.new(0, 0, -400)).Parent = preview
local grumble = require(Builders.MonsterBuilder).Grumble()
grumble:PivotTo(CFrame.new(0, 10, -25) * CFrame.Angles(0, math.pi, 0))
grumble.Parent = preview
print("DWTG preview built. Delete the DWTG_Preview folder before pressing Play.")
