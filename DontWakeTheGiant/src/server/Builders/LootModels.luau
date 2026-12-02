--!strict
-- Small original loot + trap props built from primitives. Every model has an anchored,
-- non-colliding PrimaryPart named "Handle" (prompts/attachments go there).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local BuildKit = require(script.Parent.BuildKit)
local LootConfig = require(ReplicatedStorage.Shared.Config.LootConfig)

local Part = BuildKit.Part
local Ell = BuildKit.Ellipsoid
local C = BuildKit.Palette

local LootModels = {}

type Builder = (model: Model, cf: CFrame, accent: Color3) -> BasePart

local function p(model: Model, props: any): Part
	props.CanCollide = false
	props.CanTouch = false
	props.Group = "Loot"
	return Part(model, props)
end

local function e(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3): Part
	return Ell(model, name, size, cf, color, { CanCollide = false, CanTouch = false, Group = "Loot" })
end

local cyl = CFrame.Angles(0, 0, math.rad(90)) -- cylinder axis X -> Y

local builders: { [string]: Builder } = {
	Button = function(m, cf, a)
		local h = p(m, { Name = "Handle", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 3, 3), CFrame = cf * cyl, Color = C.Pink })
		for _, o in { Vector3.new(0.5, 0.35, 0.5), Vector3.new(-0.5, 0.35, -0.5) } do
			p(m, { Name = "Hole", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.1, 0.5, 0.5), CFrame = cf * CFrame.new(o) * cyl, Color = C.Dark })
		end
		return h
	end,
	Block = function(m, cf, a)
		return p(m, { Name = "Handle", Size = Vector3.new(2.4, 2.4, 2.4), CFrame = cf, Color = C.Sky, Material = Enum.Material.Wood })
	end,
	Coin = function(m, cf, a)
		return p(m, { Name = "Handle", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 2.6, 2.6), CFrame = cf * CFrame.Angles(0, math.rad(90), 0), Color = C.Gold, Material = Enum.Material.Foil })
	end,
	Sock = function(m, cf, a)
		local h = e(m, "Handle", Vector3.new(1.4, 3, 1.4), cf, C.White)
		e(m, "Toe", Vector3.new(1.4, 1.2, 2.4), cf * CFrame.new(0, -1.3, -0.6), C.Red)
		return h
	end,
	Cap = function(m, cf, a)
		return p(m, { Name = "Handle", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.7, 2.2, 2.2), CFrame = cf * cyl, Color = C.Red, Material = Enum.Material.Metal })
	end,
	Cookie = function(m, cf, a)
		local h = p(m, { Name = "Handle", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.8, 3.4, 3.4), CFrame = cf * cyl, Color = Color3.fromRGB(210, 160, 100) })
		for i = 1, 3 do
			p(m, { Name = "Chip", Shape = Enum.PartType.Ball, Size = Vector3.new(0.5, 0.5, 0.5), CFrame = cf * CFrame.new(math.cos(i * 2) * 0.9, 0.4, math.sin(i * 2) * 0.9), Color = Color3.fromRGB(80, 45, 25) })
		end
		return h
	end,
	ToyCar = function(m, cf, a)
		local h = p(m, { Name = "Handle", Size = Vector3.new(1.8, 1, 3.2), CFrame = cf, Color = C.Red })
		p(m, { Name = "Cabin", Size = Vector3.new(1.6, 0.8, 1.6), CFrame = cf * CFrame.new(0, 0.8, 0.2), Color = C.Sky })
		for _, o in { Vector3.new(0.95, -0.4, 1), Vector3.new(-0.95, -0.4, 1), Vector3.new(0.95, -0.4, -1), Vector3.new(-0.95, -0.4, -1) } do
			p(m, { Name = "Wheel", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 0.9, 0.9), CFrame = cf * CFrame.new(o), Color = C.Dark })
		end
		return h
	end,
	Spoon = function(m, cf, a)
		local h = p(m, { Name = "Handle", Size = Vector3.new(0.5, 0.3, 3), CFrame = cf, Color = Color3.fromRGB(210, 215, 230), Material = Enum.Material.Metal, Reflectance = 0.2 })
		e(m, "Bowl", Vector3.new(1.4, 0.5, 1.8), cf * CFrame.new(0, 0, -1.9), Color3.fromRGB(210, 215, 230))
		return h
	end,
	Marble = function(m, cf, a)
		local h = p(m, { Name = "Handle", Shape = Enum.PartType.Ball, Size = Vector3.new(2, 2, 2), CFrame = cf, Color = C.Teal, Material = Enum.Material.Glass, Transparency = 0.2 })
		p(m, { Name = "Swirl", Shape = Enum.PartType.Ball, Size = Vector3.new(1.1, 1.1, 1.1), CFrame = cf, Color = C.Orange })
		return h
	end,
	Watch = function(m, cf, a)
		local h = p(m, { Name = "Handle", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 2.2, 2.2), CFrame = cf * cyl, Color = Color3.fromRGB(200, 205, 220), Material = Enum.Material.Metal })
		p(m, { Name = "Face", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.55, 1.8, 1.8), CFrame = cf * CFrame.new(0, 0.02, 0) * cyl, Color = C.White })
		p(m, { Name = "Strap", Size = Vector3.new(1, 0.3, 4.2), CFrame = cf * CFrame.new(0, -0.1, 0), Color = C.DarkWood })
		return h
	end,
	Gem = function(m, cf, a)
		return p(m, { Name = "Handle", Size = Vector3.new(1.8, 1.8, 1.8), CFrame = cf * CFrame.Angles(math.rad(45), 0, math.rad(45)), Color = a, Material = Enum.Material.Glass, Transparency = 0.1 })
	end,
	Key = function(m, cf, a)
		local h = p(m, { Name = "Handle", Size = Vector3.new(0.5, 0.5, 3), CFrame = cf, Color = C.Gold, Material = Enum.Material.Foil })
		p(m, { Name = "Bow", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 1.6, 1.6), CFrame = cf * CFrame.new(0, 0, 1.8) * cyl, Color = C.Gold, Material = Enum.Material.Foil })
		p(m, { Name = "Bit", Size = Vector3.new(0.5, 0.9, 0.5), CFrame = cf * CFrame.new(0, -0.5, -1.2), Color = C.Gold, Material = Enum.Material.Foil })
		return h
	end,
	Chest = function(m, cf, a)
		local h = p(m, { Name = "Handle", Size = Vector3.new(3, 1.8, 2), CFrame = cf, Color = C.DarkWood, Material = Enum.Material.Wood })
		p(m, { Name = "Lid", Size = Vector3.new(3.1, 0.8, 2.1), CFrame = cf * CFrame.new(0, 1.2, 0), Color = a, Material = Enum.Material.Foil })
		p(m, { Name = "Lock", Size = Vector3.new(0.5, 0.6, 0.2), CFrame = cf * CFrame.new(0, 0.6, -1.05), Color = C.Gold })
		return h
	end,
	Crown = function(m, cf, a)
		local h = p(m, { Name = "Handle", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.2, 2.8, 2.8), CFrame = cf * cyl, Color = C.Gold, Material = Enum.Material.Foil })
		for i = 0, 4 do
			local ang = i * math.pi * 2 / 5
			p(m, { Name = "Spike", Size = Vector3.new(0.5, 1.2, 0.5), CFrame = cf * CFrame.new(math.cos(ang) * 1.2, 1.1, math.sin(ang) * 1.2), Color = C.Gold, Material = Enum.Material.Foil })
			p(m, { Name = "Jewel", Shape = Enum.PartType.Ball, Size = Vector3.new(0.5, 0.5, 0.5), CFrame = cf * CFrame.new(math.cos(ang) * 1.4, 0, math.sin(ang) * 1.4), Color = C.Purple, Material = Enum.Material.Neon })
		end
		return h
	end,
	Crystal = function(m, cf, a)
		local h = p(m, { Name = "Handle", Size = Vector3.new(1.2, 3.4, 1.2), CFrame = cf * CFrame.Angles(0, math.rad(45), 0), Color = a, Material = Enum.Material.Neon, Transparency = 0.15 })
		p(m, { Name = "Shard", Size = Vector3.new(0.8, 2, 0.8), CFrame = cf * CFrame.new(0.9, -0.6, 0) * CFrame.Angles(0, 0, math.rad(-25)), Color = a, Material = Enum.Material.Neon, Transparency = 0.15 })
		return h
	end,
	Ring = function(m, cf, a)
		local h = p(m, { Name = "Handle", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 2.8, 2.8), CFrame = cf * CFrame.Angles(0, math.rad(90), 0), Color = C.Gold, Material = Enum.Material.Foil })
		p(m, { Name = "Stone", Size = Vector3.new(1.2, 1.2, 1.2), CFrame = cf * CFrame.new(0, 1.6, 0) * CFrame.Angles(math.rad(45), 0, math.rad(45)), Color = a, Material = Enum.Material.Glass })
		return h
	end,
	Idol = function(m, cf, a)
		local h = e(m, "Handle", Vector3.new(2, 2.6, 1.8), cf, C.Teal)
		e(m, "IdolHead", Vector3.new(1.8, 1.5, 1.6), cf * CFrame.new(0, 1.8, 0), C.Teal)
		for _, s in { -1, 1 } do
			p(m, { Name = "IdolHorn", Size = Vector3.new(0.35, 0.9, 0.35), CFrame = cf * CFrame.new(s * 0.6, 2.8, 0), Color = C.Cream })
		end
		p(m, { Name = "Base", Size = Vector3.new(2.4, 0.5, 2.4), CFrame = cf * CFrame.new(0, -1.45, 0), Color = C.Gold, Material = Enum.Material.Foil })
		return h
	end,
	Tooth = function(m, cf, a)
		local h = e(m, "Handle", Vector3.new(2, 2.8, 1.6), cf, C.Gold)
		h.Material = Enum.Material.Foil
		for _, s in { -1, 1 } do
			e(m, "Root", Vector3.new(0.8, 1.6, 0.8), cf * CFrame.new(s * 0.5, -1.6, 0), C.Gold)
		end
		return h
	end,
	Egg = function(m, cf, a)
		local h = e(m, "Handle", Vector3.new(2.4, 3.2, 2.4), cf, Color3.fromRGB(255, 220, 140))
		h.Material = Enum.Material.Neon
		e(m, "Spot", Vector3.new(0.9, 0.9, 0.4), cf * CFrame.new(0.5, 0.4, -1.05), C.Teal)
		e(m, "Spot", Vector3.new(0.7, 0.7, 0.4), cf * CFrame.new(-0.6, -0.5, -1.05), C.Purple)
		return h
	end,
	Clock = function(m, cf, a)
		local h = p(m, { Name = "Handle", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.2, 3, 3), CFrame = cf * CFrame.Angles(0, math.rad(90), 0), Color = C.Purple, Material = Enum.Material.Neon })
		for _, s in { -1, 1 } do
			p(m, { Name = "Bell", Shape = Enum.PartType.Ball, Size = Vector3.new(1, 1, 1), CFrame = cf * CFrame.new(s * 0.9, 1.6, 0), Color = C.Gold, Material = Enum.Material.Foil })
		end
		return h
	end,
}

local function addRarityFx(handle: BasePart, rarity: string)
	local r = LootConfig.Rarities[rarity]
	if not r then
		return
	end
	if r.Order >= 3 then
		local light = Instance.new("PointLight")
		light.Color = r.Color
		light.Range = 6 + r.Order * 2
		light.Brightness = 1.5
		light.Parent = handle
	end
	if r.Order >= 4 then
		local att = Instance.new("Attachment")
		att.Parent = handle
		local pe = Instance.new("ParticleEmitter")
		pe.Color = ColorSequence.new(r.Color)
		pe.LightEmission = 0.8
		pe.Size = NumberSequence.new(0.35, 0)
		pe.Lifetime = NumberRange.new(0.6, 1)
		pe.Rate = r.Order == 5 and 10 or 5
		pe.Speed = NumberRange.new(1, 2)
		pe.SpreadAngle = Vector2.new(180, 180)
		pe.Parent = att
	end
end

-- Builds the model for `item` centred at `cf`.
function LootModels.Build(item: LootConfig.LootItem, cf: CFrame): Model
	local model = Instance.new("Model")
	model.Name = item.Id
	local accent = LootConfig.Rarities[item.Rarity].Color
	local builder = builders[item.Model] or builders.Block
	local handle = builder(model, cf, accent)
	handle.Name = "Handle"
	model.PrimaryPart = handle
	-- Rarity ring on the floor beneath the item so rarity reads at a glance.
	local ring = p(model, {
		Name = "RarityRing",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.15, 3.6, 3.6),
		CFrame = cf * CFrame.new(0, -1.3, 0) * cyl,
		Color = accent,
		Material = Enum.Material.Neon,
		Transparency = 0.35,
		CanQuery = false,
		CastShadow = false,
	})
	ring.Name = "RarityRing"
	addRarityFx(handle, item.Rarity)
	return model
end

---------------------------------------------------------------------------------------
-- Sabotage props

function LootModels.Trap(kind: string, cf: CFrame): Model
	local model = Instance.new("Model")
	model.Name = "Trap_" .. kind
	local handle: BasePart
	if kind == "SqueakyToy" then
		handle = e(model, "Handle", Vector3.new(2.2, 1.8, 2.6), cf * CFrame.new(0, 0.9, 0), C.Pink)
		e(model, "Snout", Vector3.new(1, 0.8, 0.6), cf * CFrame.new(0, 1, -1.3), Color3.fromRGB(255, 170, 200))
		for _, s in { -1, 1 } do
			e(model, "Ear", Vector3.new(0.6, 0.7, 0.4), cf * CFrame.new(s * 0.6, 1.9, -0.6), C.Pink)
		end
	elseif kind == "BananaPeel" then
		handle = p(model, { Name = "Handle", Size = Vector3.new(1.4, 0.3, 1.4), CFrame = cf * CFrame.new(0, 0.15, 0), Color = Color3.fromRGB(255, 225, 70) })
		for i = 0, 2 do
			local ang = math.rad(i * 120)
			p(model, { Name = "Flap", Size = Vector3.new(0.7, 0.2, 1.8), CFrame = cf * CFrame.new(0, 0.12, 0) * CFrame.Angles(0, ang, 0) * CFrame.new(0, 0, -1.2), Color = Color3.fromRGB(255, 225, 70) })
		end
	else -- FakeTreasure looks like a rare chest
		local cfLift = cf * CFrame.new(0, 1.2, 0)
		local item = LootConfig.GetItem("TreasureBox") :: LootConfig.LootItem
		local fake = LootModels.Build(item, cfLift)
		for _, d in fake:GetChildren() do
			d.Parent = model
		end
		fake:Destroy()
		handle = model:FindFirstChild("Handle") :: BasePart
	end
	model.PrimaryPart = handle
	return model
end

return LootModels
