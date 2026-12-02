--!nonstrict
-- Builds "The Giant's Bedroom" (map 1) from primitives.
--
-- MAP CONTRACT (all maps must provide these so systems stay map-agnostic):
--   Model attributes: MapId, SleepCFrame (CFrame), WakeCFrame (CFrame), BoundsMin, BoundsMax (Vector3)
--   Folder "PlayerSpawns"  : parts tagged DWTG_PlayerSpawn
--   Folder "LootSpawns"    : parts tagged DWTG_LootSpawn, attribute Zone = "Low"|"Medium"|"High"
--   Folder "Extraction"    : parts tagged DWTG_Extraction (players inside the part's XZ footprint extract)
--   Folder "HidingSpots"   : parts tagged DWTG_HidingSpot, attributes Capacity, DisplayName
--   Folder "NoisyObjects"  : parts tagged DWTG_NoisyObject, attributes Noise, Label
--   Folder "SearchPoints"  : markers the monster wanders between while searching/sleepwalking
--   Part tagged DWTG_AlarmClock (optional, for the alarm event)
-- Coordinates are relative to `origin` (floor top = origin.Y).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local BuildKit = require(script.Parent.BuildKit)
local Constants = require(ReplicatedStorage.Shared.Constants)

local Part = BuildKit.Part
local Ell = BuildKit.Ellipsoid
local C = BuildKit.Palette
local Tags = Constants.Tags

local W, D, H = 220, 180, 90 -- room width (X), depth (Z), wall height
local HX, HZ = W / 2, D / 2

local BedroomBuilder = {}

function BedroomBuilder.Build(origin: Vector3): Model
	local map = Instance.new("Model")
	map.Name = "Map_GiantBedroom"
	map:SetAttribute("MapId", "GiantBedroom")

	local O = CFrame.new(origin)
	local function at(x: number, y: number, z: number): CFrame
		return O * CFrame.new(x, y, z)
	end

	local geo = BuildKit.Folder(map, "Geometry")
	local furn = BuildKit.Folder(map, "Furniture")
	local deco = BuildKit.Folder(map, "Decor")
	local spawns = BuildKit.Folder(map, "PlayerSpawns")
	local lootSpawns = BuildKit.Folder(map, "LootSpawns")
	local extraction = BuildKit.Folder(map, "Extraction")
	local hiding = BuildKit.Folder(map, "HidingSpots")
	local noisy = BuildKit.Folder(map, "NoisyObjects")
	local search = BuildKit.Folder(map, "SearchPoints")

	-- Furniture: players collide, the giant walks through it (collision group + pathfinding pass-through).
	local function F(parent: Instance, props: any): Part
		props.Group = "Furniture"
		props.PassThrough = true
		return Part(parent, props)
	end

	---------------------------------------------------------------- Room shell
	Part(geo, { Name = "Floor", Size = Vector3.new(W + 8, 4, D + 8), CFrame = at(0, -2, 0), Color = C.Floor, Material = Enum.Material.WoodPlanks })
	local wallColor = C.Wall
	Part(geo, { Name = "WallN", Size = Vector3.new(W + 8, H, 4), CFrame = at(0, H / 2, -HZ - 2), Color = wallColor })
	Part(geo, { Name = "WallS", Size = Vector3.new(W + 8, H, 4), CFrame = at(0, H / 2, HZ + 2), Color = wallColor })
	Part(geo, { Name = "WallW", Size = Vector3.new(4, H, D + 8), CFrame = at(-HX - 2, H / 2, 0), Color = wallColor })
	Part(geo, { Name = "WallE", Size = Vector3.new(4, H, D + 8), CFrame = at(HX + 2, H / 2, 0), Color = wallColor })
	-- Invisible lid so nobody leaves the room.
	Part(geo, { Name = "Lid", Size = Vector3.new(W + 8, 2, D + 8), CFrame = at(0, H + 1, 0), Transparency = 1, CastShadow = false })
	-- Wallpaper stripes + baseboards.
	for i = -5, 5 do
		Part(deco, { Name = "Stripe", Size = Vector3.new(6, H - 6, 0.4), CFrame = at(i * 20, H / 2 + 3, -HZ + 0.2), Color = Color3.fromRGB(170, 150, 235), CanCollide = false, CanQuery = false })
		Part(deco, { Name = "Stripe", Size = Vector3.new(6, H - 6, 0.4), CFrame = at(i * 20, H / 2 + 3, HZ - 0.2), Color = Color3.fromRGB(170, 150, 235), CanCollide = false, CanQuery = false })
	end
	Part(deco, { Name = "BaseN", Size = Vector3.new(W, 3, 1), CFrame = at(0, 1.5, -HZ + 0.5), Color = C.DarkWood })
	Part(deco, { Name = "BaseS", Size = Vector3.new(W, 3, 1), CFrame = at(0, 1.5, HZ - 0.5), Color = C.DarkWood })
	Part(deco, { Name = "BaseW", Size = Vector3.new(1, 3, D), CFrame = at(-HX + 0.5, 1.5, 0), Color = C.DarkWood })
	Part(deco, { Name = "BaseE", Size = Vector3.new(1, 3, D), CFrame = at(HX - 0.5, 1.5, 0), Color = C.DarkWood })
	-- Window with a night sky + moon (north wall, above the bed).
	Part(deco, { Name = "WindowFrame", Size = Vector3.new(50, 30, 1), CFrame = at(0, 62, -HZ + 0.6), Color = C.Cream })
	Part(deco, { Name = "WindowGlass", Size = Vector3.new(46, 26, 1), CFrame = at(0, 62, -HZ + 1), Color = Color3.fromRGB(40, 50, 120), Material = Enum.Material.Neon, Transparency = 0.1 })
	Part(deco, { Name = "Moon", Shape = Enum.PartType.Ball, Size = Vector3.new(7, 7, 7), CFrame = at(14, 66, -HZ + 1.6), Color = C.Cream, Material = Enum.Material.Neon })
	Part(deco, { Name = "WindowBarV", Size = Vector3.new(1.5, 26, 1.2), CFrame = at(0, 62, -HZ + 1.4), Color = C.Cream })
	Part(deco, { Name = "WindowBarH", Size = Vector3.new(46, 1.5, 1.2), CFrame = at(0, 62, -HZ + 1.4), Color = C.Cream })
	-- Ceiling light glow.
	local lamp = Part(deco, { Name = "CeilingGlow", Size = Vector3.new(4, 1, 4), CFrame = at(0, H - 4, 0), Transparency = 1, CanCollide = false, CanQuery = false })
	local light = Instance.new("PointLight")
	light.Range = 60
	light.Brightness = 1.2
	light.Color = Color3.fromRGB(255, 220, 180)
	light.Parent = lamp

	-- Rug (round) in the middle of the room.
	Part(deco, { Name = "Rug", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 80, 80), CFrame = at(0, 0.15, 5) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(255, 130, 170), Material = Enum.Material.Fabric, CanCollide = false })
	Part(deco, { Name = "RugRing", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.35, 60, 60), CFrame = at(0, 0.17, 5) * CFrame.Angles(0, 0, math.rad(90)), Color = C.Gold, Material = Enum.Material.Fabric, CanCollide = false })
	Part(deco, { Name = "RugCenter", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 50, 50), CFrame = at(0, 0.19, 5) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(255, 130, 170), Material = Enum.Material.Fabric, CanCollide = false })

	---------------------------------------------------------------- Bed (high risk)
	local bed = BuildKit.Folder(furn, "Bed")
	local bedZ0, bedZ1 = -88, -36
	local bedCZ = (bedZ0 + bedZ1) / 2
	for _, lx in { -33, 33 } do
		for _, lz in { bedZ0 + 2.5, bedZ1 - 2.5 } do
			F(bed, { Name = "Leg", Size = Vector3.new(5, 8, 5), CFrame = at(lx, 4, lz), Color = C.DarkWood })
		end
	end
	F(bed, { Name = "Frame", Size = Vector3.new(72, 4, 52), CFrame = at(0, 10, bedCZ), Color = C.Wood, Material = Enum.Material.Wood })
	F(bed, { Name = "Mattress", Size = Vector3.new(70, 6, 50), CFrame = at(0, 15, bedCZ), Color = C.White, Material = Enum.Material.Fabric })
	F(bed, { Name = "Blanket", Size = Vector3.new(71, 1.2, 28), CFrame = at(0, 18.4, bedZ1 - 14), Color = C.Purple, Material = Enum.Material.Fabric })
	for i = 0, 2 do
		Part(deco, { Name = "BlanketStripe", Size = Vector3.new(71.2, 1.3, 2), CFrame = at(0, 18.4, bedZ1 - 4 - i * 8), Color = C.Gold, Material = Enum.Material.Fabric, CanCollide = false })
	end
	F(bed, { Name = "Headboard", Size = Vector3.new(76, 36, 4), CFrame = at(0, 18, -HZ + 2), Color = C.DarkWood, Material = Enum.Material.Wood })
	for _, kx in { -36, 36 } do
		F(bed, { Name = "Knob", Shape = Enum.PartType.Ball, Size = Vector3.new(6, 6, 6), CFrame = at(kx, 38, -HZ + 2), Color = C.Gold, Material = Enum.Material.Foil })
	end
	F(bed, { Name = "Footboard", Size = Vector3.new(76, 20, 3), CFrame = at(0, 10, bedZ1 + 1.5), Color = C.DarkWood, Material = Enum.Material.Wood })
	for _, px in { -16, 16 } do
		Ell(bed, "Pillow", Vector3.new(24, 7, 13), at(px, 21, -79), C.Cream, { Group = "Furniture", PassThrough = true, Material = Enum.Material.Fabric })
	end

	---------------------------------------------------------------- Bedside table + alarm clock + stairs of books
	local tbl = BuildKit.Folder(furn, "BedsideTable")
	local tX, tZ = -52, -79
	F(tbl, { Name = "Top", Size = Vector3.new(22, 2, 18), CFrame = at(tX, 20, tZ), Color = C.Wood, Material = Enum.Material.Wood })
	for _, ox in { -9, 9 } do
		for _, oz in { -7, 7 } do
			F(tbl, { Name = "Leg", Size = Vector3.new(2, 19, 2), CFrame = at(tX + ox, 9.5, tZ + oz), Color = C.DarkWood })
		end
	end
	local clock = Part(tbl, { Name = "AlarmClock", Shape = Enum.PartType.Cylinder, Size = Vector3.new(3, 9, 9), CFrame = at(tX + 3, 25.5, tZ - 3) * CFrame.Angles(0, math.rad(90), 0), Color = C.Red, Group = "Furniture", PassThrough = true, Tags = { Tags.AlarmClock } })
	Part(tbl, { Name = "ClockFace", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 7.5, 7.5), CFrame = clock.CFrame * CFrame.new(1.4, 0, 0), Color = C.White, CanCollide = false })
	for _, bz in { -2.5, 2.5 } do
		Part(tbl, { Name = "Bell", Shape = Enum.PartType.Ball, Size = Vector3.new(3, 3, 3), CFrame = at(tX + 3, 30.5, tZ - 3 + bz), Color = C.Gold, Material = Enum.Material.Foil, CanCollide = false })
	end
	-- Table lamp
	Part(tbl, { Name = "LampBase", Shape = Enum.PartType.Cylinder, Size = Vector3.new(8, 1.5, 1.5), CFrame = at(tX - 5, 25, tZ + 3) * CFrame.Angles(0, 0, math.rad(90)), Color = C.Cream, CanCollide = false })
	local shade = Part(tbl, { Name = "LampShade", Shape = Enum.PartType.Cylinder, Size = Vector3.new(5, 8, 8), CFrame = at(tX - 5, 31, tZ + 3) * CFrame.Angles(0, 0, math.rad(90)), Color = C.Gold, Material = Enum.Material.Neon, Transparency = 0.15, CanCollide = false })
	local lampLight = Instance.new("PointLight")
	lampLight.Range = 40
	lampLight.Brightness = 1.6
	lampLight.Color = Color3.fromRGB(255, 200, 120)
	lampLight.Parent = shade
	-- Book staircase up to the table top (each step 4 studs: jumpable).
	local bookColors = { C.Red, C.Sky, C.Green, C.Orange, C.Purple }
	for i = 1, 5 do
		F(furn, { Name = "BookStep", Size = Vector3.new(14, 4 * i, 5), CFrame = at(tX, 2 * i, -44 - 5 * (i - 1)), Color = bookColors[i], Material = Enum.Material.SmoothPlastic })
	end

	-- Toy-block steps on the east side of the bed (alternate route onto the mattress).
	local blockColors = { C.Teal, C.Gold, C.Pink }
	for i = 1, 3 do
		F(furn, { Name = "ToyStep", Size = Vector3.new(6, 5 * i, 8), CFrame = at(55 - 6 * (i - 1), 2.5 * i, -50), Color = blockColors[i] })
	end

	---------------------------------------------------------------- Dresser (east wall) + stairs
	local dresser = BuildKit.Folder(furn, "Dresser")
	F(dresser, { Name = "Body", Size = Vector3.new(24, 30, 50), CFrame = at(HX - 12, 15, -15), Color = C.Teal, Material = Enum.Material.Wood })
	for row = 0, 2 do
		Part(deco, { Name = "Drawer", Size = Vector3.new(0.6, 7, 44), CFrame = at(HX - 24.2, 5 + row * 9.5, -15), Color = Color3.fromRGB(90, 220, 205), CanCollide = false })
		Part(deco, { Name = "Handle", Shape = Enum.PartType.Ball, Size = Vector3.new(2, 2, 2), CFrame = at(HX - 24.8, 5 + row * 9.5, -15), Color = C.Gold, Material = Enum.Material.Foil, CanCollide = false })
	end
	for i = 1, 7 do
		F(furn, { Name = "DresserStep", Size = Vector3.new(10, 4 * i, 6), CFrame = at(HX - 5, 2 * i, 10 + 3 + 6 * (7 - i)), Color = (i % 2 == 0) and C.Sky or C.Gold })
	end

	---------------------------------------------------------------- Shelves (west wall)
	local shelves = BuildKit.Folder(furn, "Shelves")
	local shelfDefs = { { 5, 14 }, { 10, 10 }, { 15, 6 } }
	for i, def in shelfDefs do
		local y, depth = def[1], def[2]
		F(shelves, { Name = "Shelf" .. i, Size = Vector3.new(depth, 1, 40), CFrame = at(-HX + depth / 2, y - 0.5, 0), Color = C.Wood, Material = Enum.Material.Wood })
	end
	F(shelves, { Name = "ShelfSideN", Size = Vector3.new(14, 16, 1), CFrame = at(-HX + 7, 8, -20.5), Color = C.DarkWood })
	F(shelves, { Name = "ShelfSideS", Size = Vector3.new(14, 16, 1), CFrame = at(-HX + 7, 8, 20.5), Color = C.DarkWood })
	F(furn, { Name = "ShelfBlock", Size = Vector3.new(6, 3, 6), CFrame = at(-HX + 17, 1.5, 0), Color = C.Pink })
	for i = 0, 7 do
		Part(deco, { Name = "ShelfBook", Size = Vector3.new(2.5, 4, 2.5), CFrame = at(-HX + 1.5, 17, -16 + i * 3), Color = bookColors[(i % 5) + 1], CanCollide = false })
	end

	---------------------------------------------------------------- Wardrobe (west wall, doors open)
	local ward = BuildKit.Folder(furn, "Wardrobe")
	local wz = 55
	F(ward, { Name = "Back", Size = Vector3.new(2, 50, 30), CFrame = at(-HX + 1, 25, wz), Color = C.DarkWood })
	F(ward, { Name = "SideN", Size = Vector3.new(22, 50, 2), CFrame = at(-HX + 11, 25, wz - 15), Color = C.Wood })
	F(ward, { Name = "SideS", Size = Vector3.new(22, 50, 2), CFrame = at(-HX + 11, 25, wz + 15), Color = C.Wood })
	F(ward, { Name = "Top", Size = Vector3.new(22, 2, 32), CFrame = at(-HX + 11, 51, wz), Color = C.Wood })
	F(ward, { Name = "Base", Size = Vector3.new(22, 1, 28), CFrame = at(-HX + 11, 0.5, wz), Color = C.DarkWood })
	F(ward, { Name = "DoorN", Size = Vector3.new(1.5, 46, 14), CFrame = at(-HX + 22, 25, wz - 15) * CFrame.Angles(0, math.rad(-60), 0) * CFrame.new(0, 0, -7), Color = C.Wood })
	F(ward, { Name = "DoorS", Size = Vector3.new(1.5, 46, 14), CFrame = at(-HX + 22, 25, wz + 15) * CFrame.Angles(0, math.rad(60), 0) * CFrame.new(0, 0, 7), Color = C.Wood })
	Part(deco, { Name = "HangingCoat", Size = Vector3.new(10, 18, 3), CFrame = at(-HX + 8, 34, wz - 6), Color = C.Orange, Material = Enum.Material.Fabric, CanCollide = false })
	Part(deco, { Name = "HangingCoat", Size = Vector3.new(10, 18, 3), CFrame = at(-HX + 8, 34, wz + 6), Color = C.Sky, Material = Enum.Material.Fabric, CanCollide = false })

	---------------------------------------------------------------- Laundry basket
	local basket = BuildKit.Folder(furn, "LaundryBasket")
	local bX, bZ = 60, 12
	for _, s in { { 0, -8, 16, 1 }, { 0, 8, 16, 1 }, { -8, 0, 1, 16 }, { 8, 0, 1, 16 } } do
		F(basket, { Name = "Wall", Size = Vector3.new(s[3], 10, s[4]), CFrame = at(bX + s[1], 5, bZ + s[2]), Color = C.Cream, Material = Enum.Material.Fabric })
	end
	Ell(deco, "Laundry", Vector3.new(10, 6, 9), at(bX - 2, 9, bZ + 1), C.Pink, { CanCollide = false })
	Ell(deco, "Laundry", Vector3.new(8, 5, 7), at(bX + 3, 10, bZ - 2), C.Sky, { CanCollide = false })
	Ell(deco, "SockOut", Vector3.new(3, 9, 3), at(bX + 7, 8, bZ + 7) * CFrame.Angles(0, 0, math.rad(-40)), C.White, { CanCollide = false })

	---------------------------------------------------------------- Giant shoes
	local function shoe(name: string, x: number, z: number, yaw: number, color: Color3)
		local base = at(x, 0, z) * CFrame.Angles(0, math.rad(yaw), 0)
		F(furn, { Name = name .. "Sole", Size = Vector3.new(11, 2, 24), CFrame = base * CFrame.new(0, 1, 0), Color = C.White })
		Ell(furn, name .. "Upper", Vector3.new(11, 9, 22), base * CFrame.new(0, 4.5, 1), color, { Group = "Furniture", PassThrough = true, Material = Enum.Material.Fabric })
		Ell(deco, name .. "Toe", Vector3.new(10, 6, 7), base * CFrame.new(0, 3, -9), C.White, { CanCollide = false })
		Part(deco, { Name = name .. "Lace", Size = Vector3.new(7, 0.6, 1), CFrame = base * CFrame.new(0, 8.6, 0), Color = C.Cream, CanCollide = false })
		return base
	end
	local shoeA = shoe("ShoeA", -42, 22, 20, C.Red)
	local shoeB = shoe("ShoeB", -24, 30, -15, C.Red)

	---------------------------------------------------------------- Cardboard tunnel (secret route low <-> medium)
	local tunnel = BuildKit.Folder(furn, "Tunnel")
	local tX2, tLen, tZc = 28, 36, 44
	F(tunnel, { Name = "WallW", Size = Vector3.new(1, 8, tLen), CFrame = at(tX2 - 5, 4, tZc), Color = Color3.fromRGB(196, 150, 96), Material = Enum.Material.Cardboard })
	F(tunnel, { Name = "WallE", Size = Vector3.new(1, 8, tLen), CFrame = at(tX2 + 5, 4, tZc), Color = Color3.fromRGB(196, 150, 96), Material = Enum.Material.Cardboard })
	F(tunnel, { Name = "Roof", Size = Vector3.new(11, 1, tLen), CFrame = at(tX2, 8.5, tZc), Color = Color3.fromRGB(176, 130, 80), Material = Enum.Material.Cardboard })
	local tSign = Part(deco, { Name = "TunnelSign", Size = Vector3.new(9, 3, 0.3), CFrame = at(tX2, 10.5, tZc + tLen / 2), Color = C.Cream, CanCollide = false })
	BuildKit.Sign(tSign, "SECRET TUNNEL", Enum.NormalId.Back, nil, C.Dark)

	---------------------------------------------------------------- Toy blocks, books, snacks, treasure decor
	local blocks = {
		{ -70, 50, C.Red }, { -62, 56, C.Sky }, { -66, 52, C.Gold, 6 }, { 70, 60, C.Green }, { 80, 44, C.Purple },
		{ -10, -10, C.Orange }, { 18, -5, C.Teal }, { -80, -20, C.Pink }, { 40, 30, C.Gold },
	}
	for i, b in blocks do
		local y = b[4] or 0
		local blk = F(furn, { Name = "ToyBlock" .. i, Size = Vector3.new(6, 6, 6), CFrame = at(b[1], 3 + y, b[2]) * CFrame.Angles(0, math.rad(i * 17), 0), Color = b[3] })
		if i <= 4 then
			BuildKit.Sign(blk, string.sub("GRUM", i, i), Enum.NormalId.Front, nil, C.White)
		end
	end
	F(furn, { Name = "GiantBookA", Size = Vector3.new(16, 3, 22), CFrame = at(-60, 1.5, -12) * CFrame.Angles(0, math.rad(25), 0), Color = C.Purple })
	F(furn, { Name = "GiantBookB", Size = Vector3.new(14, 3, 20), CFrame = at(-58, 4.5, -11) * CFrame.Angles(0, math.rad(10), 0), Color = C.Gold })
	-- Cookie plate (snacks)
	Part(deco, { Name = "Plate", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.8, 18, 18), CFrame = at(20, 0.4, -20) * CFrame.Angles(0, 0, math.rad(90)), Color = C.White, Group = "Furniture" })
	for i = 0, 2 do
		Part(deco, { Name = "Cookie", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1, 6, 6), CFrame = at(17 + i * 3, 1.2 + i * 0.6, -20 + (i - 1) * 2) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(210, 160, 100), CanCollide = false })
	end
	-- Treasure chest decor beside the bed (sparkly, tempting).
	F(furn, { Name = "ChestBase", Size = Vector3.new(14, 7, 9), CFrame = at(-30, 3.5, -28), Color = C.DarkWood, Material = Enum.Material.Wood })
	F(furn, { Name = "ChestLid", Size = Vector3.new(14.5, 3, 9.5), CFrame = at(-30, 8.5, -28), Color = C.Gold, Material = Enum.Material.Foil })
	-- Scattered decorative coins
	for i = 1, 10 do
		local ang = i * 2.4
		Part(deco, { Name = "DecoCoin", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 3, 3), CFrame = at(-30 + math.cos(ang) * (8 + i), 0.2, -28 + math.sin(ang) * (6 + i)) * CFrame.Angles(0, 0, math.rad(90)), Color = C.Gold, Material = Enum.Material.Foil, CanCollide = false, CanQuery = false })
	end

	---------------------------------------------------------------- Extraction "mouse holes" (south wall)
	for i, ex in { -85, 85 } do
		local pad = Part(extraction, {
			Name = "Extraction" .. i,
			Size = Vector3.new(16, 1, 12),
			CFrame = at(ex, 0.5, HZ - 6),
			Color = C.Green,
			Material = Enum.Material.Neon,
			Transparency = 0.25,
			CanCollide = false,
			Tags = { Tags.Extraction },
		})
		Part(deco, { Name = "MouseHole", Size = Vector3.new(12, 10, 0.5), CFrame = at(ex, 5, HZ - 0.3), Color = C.Dark })
		Part(deco, { Name = "MouseHoleArch", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 12, 12), CFrame = at(ex, 10, HZ - 0.3) * CFrame.Angles(0, math.rad(90), 0), Color = C.Dark })
		local sign = Part(deco, { Name = "SafeSign", Size = Vector3.new(14, 4, 0.5), CFrame = at(ex, 19, HZ - 0.6), Color = C.Green, CanCollide = false })
		BuildKit.Sign(sign, "SAFE ZONE", Enum.NormalId.Front, C.Green, C.White)
		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromOffset(160, 40)
		bb.StudsOffset = Vector3.new(0, 7, 0)
		bb.AlwaysOnTop = true
		bb.MaxDistance = 400
		local t = Instance.new("TextLabel")
		t.Size = UDim2.fromScale(1, 1)
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.FredokaOne
		t.TextScaled = true
		t.TextColor3 = C.Green
		t.TextStrokeTransparency = 0
		t.Text = "BRING LOOT HERE"
		t.Parent = bb
		bb.Parent = pad
		local light2 = Instance.new("PointLight")
		light2.Color = C.Green
		light2.Range = 18
		light2.Brightness = 2
		light2.Parent = pad
	end

	---------------------------------------------------------------- Player spawns
	for i = 0, 11 do
		local x = -33 + (i % 6) * 13
		local z = HZ - 22 - math.floor(i / 6) * 8
		BuildKit.Marker(spawns, "Spawn" .. (i + 1), at(x, 3, z) * CFrame.Angles(0, 0, 0), nil, { Tags.PlayerSpawn })
	end

	---------------------------------------------------------------- Loot spawn points
	local function loot(zone: string, x: number, y: number, z: number)
		BuildKit.Marker(lootSpawns, "Loot_" .. zone, at(x, y, z), Vector3.new(1, 1, 1), { Tags.LootSpawn }, { Zone = zone })
	end
	-- Low risk (south part of the room)
	for _, p in {
		{ -60, 1.5, 70 }, { -40, 1.5, 60 }, { -20, 1.5, 48 }, { 0, 1.5, 58 }, { 15, 1.5, 70 }, { 45, 1.5, 62 },
		{ 65, 1.5, 72 }, { 90, 1.5, 55 }, { -95, 1.5, 30 }, { -66, 13.5, 52 }, { 70, 7.5, 60 }, { 80, 7.5, 44 },
		{ 28, 1.5, 40 }, { 28, 1.5, 52 }, { 50, 1.5, 40 },
	} do
		loot("Low", p[1], p[2], p[3])
	end
	-- Medium risk (centre, furniture)
	for _, p in {
		{ -10, 7.5, -10 }, { 18, 7.5, -5 }, { 0, 1.5, 10 }, { -25, 1.5, 0 }, { 35, 1.5, -10 }, { 60, 4, 12 },
		{ -42, 10, 22 }, { -103, 6.5, -10 }, { -105, 11.5, 8 }, { -107, 16.5, -5 }, { -99, 3, 55 }, { -58, 7.5, -11 },
		{ 20, 2.5, -20 }, { HX - 5, 25, 20 }, { -80, 7.5, -20 }, { 70, 1.5, -15 },
	} do
		loot("Medium", p[1], p[2], p[3])
	end
	-- High risk (bed area, bedside table, dresser top)
	for _, p in {
		{ -16, 26, -79 }, { 16, 26, -79 }, { -28, 19.5, -45 }, { 28, 19.5, -45 }, { -28, 19.5, -70 }, { 28, 19.5, -62 },
		{ tX - 6, 22, tZ + 4 }, { HX - 12, 31.5, -30 }, { HX - 12, 31.5, -5 }, { 0, 2, -60 }, { -30, 11, -28 },
		{ 43, 16.5, -50 },
	} do
		loot("High", p[1], p[2], p[3])
	end

	---------------------------------------------------------------- Hiding spots
	local function hide(name: string, display: string, cf: CFrame, capacity: number)
		BuildKit.Marker(hiding, name, cf, Vector3.new(4, 4, 4), { Tags.HidingSpot }, { Capacity = capacity, DisplayName = display })
	end
	hide("UnderBed", "Under the Bed", at(0, 3, -62), 3)
	hide("ShoeA", "Inside the Shoe", shoeA * CFrame.new(0, 4, 2), 1)
	hide("ShoeB", "Inside the Shoe", shoeB * CFrame.new(0, 4, 2), 1)
	hide("Basket", "Laundry Basket", at(bX, 4, bZ), 2)
	hide("Wardrobe", "Wardrobe", at(-HX + 9, 3, wz), 2)
	hide("BehindBooks", "Behind the Books", at(-HX + 3, 12, 12), 1)

	---------------------------------------------------------------- Noisy objects
	local function noisyBoard(x: number, z: number, yaw: number)
		Part(noisy, {
			Name = "CreakyBoard",
			Size = Vector3.new(6, 0.2, 14),
			CFrame = at(x, 0.1, z) * CFrame.Angles(0, math.rad(yaw), 0),
			Color = Color3.fromRGB(160, 105, 70),
			Material = Enum.Material.WoodPlanks,
			CanCollide = false,
			Tags = { Tags.NoisyObject },
			Attributes = { Noise = 6, Label = "a creaky floorboard", CrouchSafe = true },
		})
	end
	noisyBoard(-15, 20, 0)
	noisyBoard(10, 25, 90)
	noisyBoard(-35, -15, 30)
	noisyBoard(40, -25, 0)
	noisyBoard(0, -30, 90)
	noisyBoard(-60, 30, 60)
	for i, pos in { { 8, -40 }, { -70, 0 } } do
		Part(noisy, {
			Name = "Rattle" .. i,
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(3, 3, 3),
			CFrame = at(pos[1], 1.5, pos[2]),
			Color = C.Gold,
			CanCollide = false,
			Tags = { Tags.NoisyObject },
			Attributes = { Noise = 10, Label = "a baby rattle", CrouchSafe = false },
		})
	end

	---------------------------------------------------------------- Monster markers + search points
	map:SetAttribute("SleepCFrame", O * CFrame.new(0, 26.5, -54) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(math.rad(90), 0, 0))
	map:SetAttribute("WakeCFrame", O * CFrame.new(0, 10, -25) * CFrame.Angles(0, math.pi, 0))
	map:SetAttribute("BoundsMin", origin + Vector3.new(-HX + 4, -5, -HZ + 4))
	map:SetAttribute("BoundsMax", origin + Vector3.new(HX - 4, H, HZ - 4))
	for i, p in { { -60, -40 }, { 60, -30 }, { 0, 0 }, { -50, 30 }, { 50, 35 }, { 0, 45 }, { -80, -60 }, { 80, -70 } } do
		BuildKit.Marker(search, "Search" .. i, at(p[1], 10, p[2]))
	end

	return map
end

return BedroomBuilder
