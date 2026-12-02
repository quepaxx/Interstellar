-- Pure-logic unit tests runnable OUTSIDE Roblox with the standalone `luau` CLI:
--   luau tests/unit.luau
-- Roblox globals used by config modules are stubbed minimally below.

local function rgb(r, g, b)
	return { R = r, G = g, B = b }
end
Color3 = { fromRGB = rgb, fromHex = function(h)
	return { Hex = h }
end, new = rgb }
Random = {
	new = function(seed)
		if seed then
			math.randomseed(seed)
		end
		return {
			NextNumber = function(_)
				return math.random()
			end,
			NextInteger = function(_, a, b)
				return math.random(a, b)
			end,
		}
	end,
}

local GameConfig = require("../src/shared/Config/GameConfig")
local LootConfig = require("../src/shared/Config/LootConfig")
local UpgradeConfig = require("../src/shared/Config/UpgradeConfig")
local CosmeticConfig = require("../src/shared/Config/CosmeticConfig")
local Format = require("../src/shared/Utilities/Format")

local passed, failed = 0, 0
local function check(name: string, cond: boolean, detail: string?)
	if cond then
		passed += 1
	else
		failed += 1
		print("FAIL: " .. name .. (detail and (" -> " .. detail) or ""))
	end
end

-- Format
check("format thousands", Format.Number(1234567) == "1,234,567", Format.Number(1234567))
check("format small", Format.Number(999) == "999")
check("format negative", Format.Number(-1500) == "-1,500", Format.Number(-1500))
check("format compact", Format.Number(15300, true) == "15.3K", Format.Number(15300, true))
check("format time", Format.Time(125) == "2:05", Format.Time(125))
check("format time negative clamps", Format.Time(-3) == "0:00")

-- XP curve: floor(100 * level^1.25)
check("xp level 1", GameConfig.XPForLevel(1) == 100)
check("xp level 2", GameConfig.XPForLevel(2) == math.floor(100 * 2 ^ 1.25))
check("xp monotonic", GameConfig.XPForLevel(25) > GameConfig.XPForLevel(24))

-- Player-count scaling keeps full servers from instantly waking the giant
check("scale solo", GameConfig.ScaleForPlayers(1) == 1)
local twelveSprinting = 12 * GameConfig.Alertness.SprintPerSecond * GameConfig.ScaleForPlayers(12)
check("12 sprinting players take >25s to wake", 100 / twelveSprinting > 25, tostring(100 / twelveSprinting))

-- Upgrades
check("base capacity 5", UpgradeConfig.Capacity(0) == 5)
check("max capacity 12", UpgradeConfig.Capacity(UpgradeConfig.Upgrades.Backpack.MaxLevel) == 12)
check("stealth capped at 25%", math.abs(UpgradeConfig.NoiseMultiplier(99) - 0.75) < 1e-9)
check("first upgrade costs 100", UpgradeConfig.GetCost("Backpack", 0) == 100)
check("maxed upgrade has no cost", UpgradeConfig.GetCost("Stealth", 5) == nil)
check("unknown upgrade has no cost", UpgradeConfig.GetCost("Nope", 0) == nil)
for id, up in UpgradeConfig.Upgrades do
	check("costs listed for every level: " .. id, #up.Costs == up.MaxLevel)
end

-- Loot data integrity
for _, item in LootConfig.Items do
	check("item rarity valid " .. item.Id, LootConfig.Rarities[item.Rarity] ~= nil)
	check("item value range " .. item.Id, item.MinValue <= item.MaxValue and item.MinValue > 0)
	check("item lookup " .. item.Id, LootConfig.GetItem(item.Id) == item)
end
for zone, tbl in LootConfig.ZoneTables do
	local total = 0
	for _, v in tbl do
		total += v
	end
	check("zone table sums to 100: " .. zone, total == 100, tostring(total))
end
-- Rarity roll distribution (statistical; generous tolerance)
local rng = Random.new(42)
local counts = {}
local N = 20000
for _ = 1, N do
	local r = LootConfig.RollRarity("High", rng)
	counts[r] = (counts[r] or 0) + 1
end
for name, pct in LootConfig.ZoneTables.High do
	local observed = (counts[name] or 0) / N * 100
	check("High zone roll " .. name, math.abs(observed - pct) < 2, string.format("%.1f vs %d", observed, pct))
end
check("Low zone never legendary", (function()
	for _ = 1, 5000 do
		if LootConfig.RollRarity("Low", rng) == "Legendary" then
			return false
		end
	end
	return true
end)())

-- Every rarity has at least one item; weights fit the base backpack
for _, rarity in LootConfig.RarityOrder do
	check("items exist for " .. rarity, #LootConfig.GetItemsOfRarity(rarity) > 0)
	check("weight fits base backpack " .. rarity, LootConfig.Rarities[rarity].Weight <= UpgradeConfig.BaseCapacity)
end

-- Cosmetics
local ids = {}
for _, c in CosmeticConfig.Items do
	check("unique cosmetic id " .. c.Id, ids[c.Id] == nil)
	ids[c.Id] = true
	if c.Source == "Coins" then
		check("coin cosmetic has price " .. c.Id, type(c.Price) == "number" and c.Price > 0)
	end
	if c.Source == "Level" then
		check("level cosmetic has level " .. c.Id, type(c.Level) == "number")
	end
end
for cat, id in CosmeticConfig.Defaults do
	local item = CosmeticConfig.Get(id)
	check("default exists " .. cat, item ~= nil and item.Category == cat and item.Source == "Default")
end
check("daily day-7 cosmetic exists", CosmeticConfig.Get(GameConfig.Daily.Day7Cosmetic) ~= nil)
check("7 daily rewards", #GameConfig.Daily.Coins == 7)

-- Economy sanity: an average decent round should afford the first upgrade within ~2 rounds.
local R = GameConfig.Rewards
local typical = R.Participation + R.Survival + math.floor(200 * R.CoinsPerLootValue)
check("first upgrade within 2 typical rounds", typical * 2 >= UpgradeConfig.GetCost("Backpack", 0), tostring(typical))

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("unit tests failed")
end
