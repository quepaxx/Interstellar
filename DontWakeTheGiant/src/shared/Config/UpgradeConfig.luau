--!strict
-- Coin-purchased upgrades. Level 0 = default. Costs[i] is the price of going to level i.

local UpgradeConfig = {}

UpgradeConfig.Upgrades = {
	Backpack = {
		Id = "Backpack",
		DisplayName = "Bigger Backpack",
		Description = "+1 backpack capacity per level.",
		Icon = "Backpack",
		MaxLevel = 7, -- 5 -> 12 capacity
		Costs = { 100, 250, 500, 1000, 1800, 3000, 4500 },
		PerLevel = 1,
	},
	Stealth = {
		Id = "Stealth",
		DisplayName = "Soft Steps",
		Description = "-5% personal noise per level (max -25%).",
		Icon = "Stealth",
		MaxLevel = 5,
		Costs = { 100, 250, 500, 1000, 2000 },
		PerLevel = 0.05,
	},
	Stamina = {
		Id = "Stamina",
		DisplayName = "Sprint Training",
		Description = "+15% sprint stamina per level.",
		Icon = "Stamina",
		MaxLevel = 5,
		Costs = { 100, 250, 500, 1000, 2000 },
		PerLevel = 0.15,
	},
}

UpgradeConfig.Order = { "Backpack", "Stealth", "Stamina" }

UpgradeConfig.BaseCapacity = 5

function UpgradeConfig.GetCost(id: string, currentLevel: number): number?
	local up = UpgradeConfig.Upgrades[id]
	if not up or currentLevel >= up.MaxLevel then
		return nil
	end
	return up.Costs[currentLevel + 1]
end

function UpgradeConfig.Capacity(level: number): number
	return UpgradeConfig.BaseCapacity + level * UpgradeConfig.Upgrades.Backpack.PerLevel
end

function UpgradeConfig.NoiseMultiplier(level: number): number
	return 1 - math.min(level * UpgradeConfig.Upgrades.Stealth.PerLevel, 0.25)
end

function UpgradeConfig.StaminaMultiplier(level: number): number
	return 1 + level * UpgradeConfig.Upgrades.Stamina.PerLevel
end

return UpgradeConfig
