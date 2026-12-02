--!strict
-- Compact "Tiny Thieves HQ" lobby: spawn, round status board, shop stands (open menus via
-- ProximityPrompts handled client-side), leaderboard board, map preview, VIP lounge, tutorial signs.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local BuildKit = require(script.Parent.BuildKit)
local Constants = require(ReplicatedStorage.Shared.Constants)

local Part = BuildKit.Part
local C = BuildKit.Palette

local LobbyBuilder = {}

function LobbyBuilder.Build(origin: Vector3): Model
	local lobby = Instance.new("Model")
	lobby.Name = "Lobby"
	local O = CFrame.new(origin)
	local function at(x: number, y: number, z: number): CFrame
		return O * CFrame.new(x, y, z)
	end

	-- Floor: checkerboard tiles for a playful look (kept to 36 parts).
	local size = 120
	local tile = size / 6
	for ix = 0, 5 do
		for iz = 0, 5 do
			Part(lobby, {
				Name = "Tile",
				Size = Vector3.new(tile, 4, tile),
				CFrame = at(-size / 2 + tile / 2 + ix * tile, -2, -size / 2 + tile / 2 + iz * tile),
				Color = ((ix + iz) % 2 == 0) and Color3.fromRGB(110, 90, 200) or Color3.fromRGB(130, 110, 220),
			})
		end
	end
	-- Low walls / fence
	for _, w in { { 0, -size / 2, size, 2 }, { 0, size / 2, size, 2 }, { -size / 2, 0, 2, size }, { size / 2, 0, 2, size } } do
		Part(lobby, { Name = "Fence", Size = Vector3.new(w[3], 8, w[4]), CFrame = at(w[1], 4, w[2]), Color = C.Teal })
		Part(lobby, { Name = "FenceTop", Size = Vector3.new(w[3] + 1, 1, w[4] + 1), CFrame = at(w[1], 8.5, w[2]), Color = C.Gold })
	end
	-- Invisible tall barrier so players can't jump out.
	for _, w in { { 0, -size / 2 - 1, size, 2 }, { 0, size / 2 + 1, size, 2 }, { -size / 2 - 1, 0, 2, size }, { size / 2 + 1, 0, 2, size } } do
		Part(lobby, { Name = "Barrier", Size = Vector3.new(w[3], 60, w[4]), CFrame = at(w[1], 30, w[2]), Transparency = 1, CastShadow = false })
	end

	-- Spawn
	local spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Name = "LobbySpawn"
	spawnLoc.Size = Vector3.new(14, 1, 14)
	spawnLoc.CFrame = at(0, 0.5, 30)
	spawnLoc.Anchored = true
	spawnLoc.Neutral = true
	spawnLoc.Duration = 0
	spawnLoc.Color = C.Gold
	spawnLoc.Material = Enum.Material.Neon
	spawnLoc.Transparency = 0.3
	spawnLoc.TopSurface = Enum.SurfaceType.Smooth
	spawnLoc.Parent = lobby

	-- Status board (text updated by LobbyService through the "StatusText" label)
	local board = Part(lobby, { Name = "StatusBoard", Size = Vector3.new(40, 16, 2), CFrame = at(0, 14, -40), Color = C.Dark })
	Part(lobby, { Name = "BoardPostL", Size = Vector3.new(2, 8, 2), CFrame = at(-15, 4, -40), Color = C.DarkWood })
	Part(lobby, { Name = "BoardPostR", Size = Vector3.new(2, 8, 2), CFrame = at(15, 4, -40), Color = C.DarkWood })
	local status = BuildKit.Sign(board, "Waiting for thieves...", Enum.NormalId.Back, C.Dark, C.Gold)
	status.Name = "StatusText"
	-- Portal arch behind the board
	Part(lobby, { Name = "PortalL", Size = Vector3.new(3, 24, 3), CFrame = at(-24, 12, -48), Color = C.Purple })
	Part(lobby, { Name = "PortalR", Size = Vector3.new(3, 24, 3), CFrame = at(24, 12, -48), Color = C.Purple })
	Part(lobby, { Name = "PortalTop", Size = Vector3.new(51, 4, 3), CFrame = at(0, 25, -48), Color = C.Purple })
	Part(lobby, { Name = "PortalGlow", Size = Vector3.new(45, 22, 0.5), CFrame = at(0, 11, -48.5), Color = C.Teal, Material = Enum.Material.Neon, Transparency = 0.4, CanCollide = false })

	-- Menu stands. Attribute Menu = which UI to open; client ProximityPrompt handler opens it.
	local function stand(name: string, menu: string, text: string, color: Color3, x: number, z: number, yaw: number)
		local base = at(x, 0, z) * CFrame.Angles(0, math.rad(yaw), 0)
		local counter = Part(lobby, { Name = name, Size = Vector3.new(12, 5, 5), CFrame = base * CFrame.new(0, 2.5, 0), Color = color, Tags = { Constants.Tags.MenuStand }, Attributes = { Menu = menu } })
		Part(lobby, { Name = name .. "PostL", Size = Vector3.new(1, 10, 1), CFrame = base * CFrame.new(-5.5, 10, 2), Color = C.White })
		Part(lobby, { Name = name .. "PostR", Size = Vector3.new(1, 10, 1), CFrame = base * CFrame.new(5.5, 10, 2), Color = C.White })
		Part(lobby, { Name = name .. "Roof", Size = Vector3.new(14, 1.5, 8), CFrame = base * CFrame.new(0, 15.5, 0.5), Color = color })
		local sign = Part(lobby, { Name = name .. "Sign", Size = Vector3.new(12, 3, 0.5), CFrame = base * CFrame.new(0, 13, -3), Color = C.Cream, CanCollide = false })
		BuildKit.Sign(sign, text, Enum.NormalId.Front, C.Cream, C.Dark)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Open"
		prompt.ObjectText = text
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 12
		prompt.RequiresLineOfSight = false
		prompt.Parent = counter
	end
	stand("UpgradeStand", "Shop", "UPGRADES", C.Teal, -40, -10, -90)
	stand("CosmeticStand", "Cosmetics", "COSMETICS", C.Pink, -40, 15, -90)
	stand("RobuxStand", "Premium", "PREMIUM", C.Gold, 40, -10, 90)
	stand("DailyStand", "Daily", "DAILY GIFT", C.Green, 40, 15, 90)

	-- Leaderboard board (LobbyService writes rows into "Rows")
	local lb = Part(lobby, { Name = "Leaderboard", Size = Vector3.new(22, 18, 1.5), CFrame = at(-30, 12, 52) * CFrame.Angles(0, math.rad(20), 0), Color = C.Dark })
	local lbGui = Instance.new("SurfaceGui")
	lbGui.Name = "Rows"
	lbGui.Face = Enum.NormalId.Front
	lbGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	lbGui.PixelsPerStud = 20
	lbGui.Parent = lb
	-- Tutorial signs
	local function tip(text: string, x: number, z: number, yaw: number)
		local s = Part(lobby, { Name = "TipSign", Size = Vector3.new(16, 6, 0.6), CFrame = at(x, 6, z) * CFrame.Angles(0, math.rad(yaw), 0), Color = C.Cream })
		Part(lobby, { Name = "TipPost", Size = Vector3.new(0.8, 3, 0.8), CFrame = at(x, 1.5, z), Color = C.DarkWood })
		BuildKit.Sign(s, text, Enum.NormalId.Front, C.Cream, C.Dark)
		BuildKit.Sign(s, text, Enum.NormalId.Back, C.Cream, C.Dark)
	end
	tip("1. Grab treasure!", -15, 10, 0)
	tip("2. Too much noise wakes the giant!", 15, 10, 0)
	tip("3. Bring loot to the SAFE ZONE", -15, -15, 0)
	tip("4. He's awake? RUN!", 15, -15, 0)

	-- Map preview: a tiny bed with a sleeping mini-Grumble blob.
	Part(lobby, { Name = "PreviewBed", Size = Vector3.new(10, 2, 7), CFrame = at(30, 3, 48), Color = C.White })
	Part(lobby, { Name = "PreviewHeadboard", Size = Vector3.new(10, 5, 1), CFrame = at(30, 4, 51.5), Color = C.DarkWood })
	BuildKit.Ellipsoid(lobby, "PreviewGrumble", Vector3.new(5, 3, 4), at(30, 5, 48), Color3.fromRGB(64, 196, 186))
	Part(lobby, { Name = "PreviewStand", Size = Vector3.new(14, 2, 10), CFrame = at(30, 1, 48), Color = C.Purple })

	-- VIP lounge: raised platform behind a gate; the client lets VIP owners pass through it.
	Part(lobby, { Name = "VipFloor", Size = Vector3.new(24, 2, 18), CFrame = at(42, 1, -42), Color = C.Gold, Material = Enum.Material.Foil })
	Part(lobby, { Name = "VipGate", Size = Vector3.new(24, 10, 1), CFrame = at(42, 5, -32.5), Color = C.Purple, Material = Enum.Material.ForceField, Transparency = 0.3, Tags = { "DWTG_VipGate" } })
	Part(lobby, { Name = "VipWallE", Size = Vector3.new(1, 10, 18), CFrame = at(54, 5, -42), Color = C.Purple })
	Part(lobby, { Name = "VipWallW", Size = Vector3.new(1, 10, 18), CFrame = at(30, 5, -42), Color = C.Purple })
	local vipSign = Part(lobby, { Name = "VipSign", Size = Vector3.new(12, 3, 0.5), CFrame = at(42, 12, -32.3), Color = C.Purple, CanCollide = false })
	BuildKit.Sign(vipSign, "VIP LOUNGE", Enum.NormalId.Back, C.Purple, C.Gold)
	local throne = Part(lobby, { Name = "VipThrone", Size = Vector3.new(5, 6, 4), CFrame = at(42, 5, -48), Color = C.Red })
	local light = Instance.new("PointLight")
	light.Color = C.Gold
	light.Range = 20
	light.Parent = throne

	return lobby
end

return LobbyBuilder
