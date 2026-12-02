--!strict
-- Loot rarities, items and per-zone spawn tables. Models are built procedurally by
-- ServerScriptService.Server.Builders.LootModels using each item's `Model` key.

export type Rarity = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary"

export type LootItem = {
	Id: string,
	DisplayName: string,
	Rarity: Rarity,
	MinValue: number,
	MaxValue: number,
	Model: string, -- LootModels builder key
	Zones: { string }?, -- nil = any zone allowed by the zone table
}

local LootConfig = {}

LootConfig.RarityOrder = { "Common", "Uncommon", "Rare", "Epic", "Legendary" }

LootConfig.Rarities = {
	Common = { Color = Color3.fromRGB(235, 235, 240), Weight = 1, Noise = 1, Order = 1 },
	Uncommon = { Color = Color3.fromRGB(83, 215, 105), Weight = 1, Noise = 2, Order = 2 },
	Rare = { Color = Color3.fromRGB(70, 150, 255), Weight = 2, Noise = 4, Order = 3 },
	Epic = { Color = Color3.fromRGB(170, 90, 255), Weight = 3, Noise = 7, Order = 4 },
	Legendary = { Color = Color3.fromRGB(255, 170, 40), Weight = 4, Noise = 12, Order = 5 },
}

LootConfig.Items = {
	-- Common
	{ Id = "GiantButton", DisplayName = "Giant Button", Rarity = "Common", MinValue = 5, MaxValue = 10, Model = "Button" },
	{ Id = "WoodBlock", DisplayName = "Wooden Block", Rarity = "Common", MinValue = 6, MaxValue = 12, Model = "Block" },
	{ Id = "LooseCoin", DisplayName = "Loose Coin", Rarity = "Common", MinValue = 8, MaxValue = 15, Model = "Coin" },
	{ Id = "Sock", DisplayName = "Smelly Sock", Rarity = "Common", MinValue = 5, MaxValue = 9, Model = "Sock" },
	{ Id = "BottleCap", DisplayName = "Bottle Cap", Rarity = "Common", MinValue = 5, MaxValue = 11, Model = "Cap" },
	-- Uncommon
	{ Id = "GiantCookie", DisplayName = "Giant Cookie", Rarity = "Uncommon", MinValue = 20, MaxValue = 30, Model = "Cookie" },
	{ Id = "ToyCar", DisplayName = "Toy Car", Rarity = "Uncommon", MinValue = 25, MaxValue = 40, Model = "ToyCar" },
	{ Id = "SilverSpoon", DisplayName = "Silver Spoon", Rarity = "Uncommon", MinValue = 22, MaxValue = 35, Model = "Spoon" },
	{ Id = "Marble", DisplayName = "Swirly Marble", Rarity = "Uncommon", MinValue = 20, MaxValue = 32, Model = "Marble" },
	-- Rare
	{ Id = "SilverWatch", DisplayName = "Silver Watch", Rarity = "Rare", MinValue = 50, MaxValue = 80, Model = "Watch" },
	{ Id = "Gemstone", DisplayName = "Gemstone", Rarity = "Rare", MinValue = 60, MaxValue = 100, Model = "Gem" },
	{ Id = "GoldenKey", DisplayName = "Golden Key", Rarity = "Rare", MinValue = 55, MaxValue = 90, Model = "Key" },
	{ Id = "TreasureBox", DisplayName = "Treasure Box", Rarity = "Rare", MinValue = 65, MaxValue = 100, Model = "Chest" },
	-- Epic
	{ Id = "GoldenCrown", DisplayName = "Golden Crown", Rarity = "Epic", MinValue = 150, MaxValue = 220, Model = "Crown" },
	{ Id = "MagicCrystal", DisplayName = "Magic Crystal", Rarity = "Epic", MinValue = 160, MaxValue = 250, Model = "Crystal" },
	{ Id = "GiantRing", DisplayName = "Oversized Ring", Rarity = "Epic", MinValue = 150, MaxValue = 230, Model = "Ring" },
	{ Id = "MonsterIdol", DisplayName = "Ancient Monster Idol", Rarity = "Epic", MinValue = 170, MaxValue = 250, Model = "Idol" },
	-- Legendary
	{ Id = "GoldenTooth", DisplayName = "Grumble's Golden Tooth", Rarity = "Legendary", MinValue = 350, MaxValue = 450, Model = "Tooth" },
	{ Id = "RoyalTreasure", DisplayName = "Royal Monster Treasure", Rarity = "Legendary", MinValue = 400, MaxValue = 500, Model = "Chest" },
	{ Id = "GlowingEgg", DisplayName = "Glowing Monster Egg", Rarity = "Legendary", MinValue = 380, MaxValue = 480, Model = "Egg" },
	{ Id = "EnchantedClock", DisplayName = "Enchanted Alarm Clock", Rarity = "Legendary", MinValue = 360, MaxValue = 500, Model = "Clock" },
} :: { LootItem }

-- Global target distribution (for reference / tuning): 50 / 28 / 15 / 6 / 1.
-- Per-zone tables shift odds so risk is rewarded.
LootConfig.ZoneTables = {
	Low = { Common = 72, Uncommon = 23, Rare = 5, Epic = 0, Legendary = 0 },
	Medium = { Common = 40, Uncommon = 36, Rare = 19, Epic = 5, Legendary = 0 },
	High = { Common = 15, Uncommon = 25, Rare = 30, Epic = 23, Legendary = 7 },
}

-- Fraction of a map's loot spawn points that receive loot each round.
LootConfig.SpawnFill = 0.75
-- Mid-round respawn: every N seconds refill up to this fraction of empty points.
LootConfig.RespawnInterval = 30
LootConfig.RespawnFill = 0.35

local byId: { [string]: LootItem } = {}
local byRarity: { [string]: { LootItem } } = {}
for _, item in LootConfig.Items do
	byId[item.Id] = item
	byRarity[item.Rarity] = byRarity[item.Rarity] or {}
	table.insert(byRarity[item.Rarity], item)
end

function LootConfig.GetItem(id: string): LootItem?
	return byId[id]
end

function LootConfig.GetItemsOfRarity(rarity: string): { LootItem }
	return byRarity[rarity] or {}
end

function LootConfig.RollRarity(zone: string, rng: Random): Rarity
	local tbl = LootConfig.ZoneTables[zone] or LootConfig.ZoneTables.Low
	local total = 0
	for _, name in LootConfig.RarityOrder do
		total += tbl[name] or 0
	end
	local roll = rng:NextNumber() * total
	for _, name in LootConfig.RarityOrder do
		roll -= tbl[name] or 0
		if roll <= 0 then
			return name :: Rarity
		end
	end
	return "Common"
end

return LootConfig
