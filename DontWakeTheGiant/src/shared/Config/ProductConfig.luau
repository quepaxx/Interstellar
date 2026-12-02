--!nonstrict
-- Monetization configuration.
-- IDs are 0 until you create the products in the Creator Dashboard (see README.md,
-- "Creating game passes and developer products"). Products with Id = 0 are hidden in the
-- shop and can never be prompted or granted. NEVER hand-type IDs you did not create.

local ProductConfig = {}

ProductConfig.GamePasses = {
	VIP = {
		Id = 0,
		DisplayName = "VIP",
		Price = 299,
		Description = "VIP name tag, exclusive backpack, title and victory effect, VIP lounge access.",
		Grants = { "Backpack_Royal", "Title_VIP", "Victory_Fireworks" },
	},
	DoubleXP = {
		Id = 0,
		DisplayName = "Double XP",
		Price = 149,
		Description = "Earn 2x experience forever. Does not change round scores.",
		Grants = {},
	},
	ExtraLoadouts = {
		Id = 0,
		DisplayName = "Extra Loadouts",
		Price = 99,
		Description = "Save up to 4 cosmetic loadouts.",
		Grants = {},
	},
	PremiumBundle = {
		Id = 0,
		DisplayName = "Premium Cosmetic Bundle",
		Price = 199,
		Description = "Monster backpack, rainbow trail, and the Treasure Hunter title.",
		Grants = { "Backpack_Monster", "Trail_Rainbow", "Title_TreasureHunter" },
	},
}

ProductConfig.DevProducts = {
	XPBoost = {
		Id = 0,
		DisplayName = "30 min XP Boost",
		Price = 29,
		Kind = "XPBoost",
		Minutes = 30,
	},
	EffectBundle = {
		Id = 0,
		DisplayName = "Cosmetic Effect Bundle",
		Price = 49,
		Kind = "Cosmetics",
		Grants = { "Trail_Sparkle", "Victory_Confetti" },
		-- If the player already owns everything, they receive this many coins instead.
		FallbackCoins = 300,
	},
	ServerCelebration = {
		Id = 0,
		DisplayName = "Server Celebration",
		Price = 19,
		Kind = "Celebration",
	},
	CoinsSmall = { Id = 0, DisplayName = "Pouch of Coins", Price = 49, Kind = "Coins", Amount = 500 },
	CoinsMedium = { Id = 0, DisplayName = "Sack of Coins", Price = 99, Kind = "Coins", Amount = 1200 },
	CoinsLarge = { Id = 0, DisplayName = "Vault of Coins", Price = 249, Kind = "Coins", Amount = 3500 },
}

ProductConfig.MaxLoadoutsFree = 1
ProductConfig.MaxLoadoutsPass = 4

function ProductConfig.FindDevProduct(productId: number): (string?, any)
	if productId == 0 then
		return nil, nil
	end
	for key, p in ProductConfig.DevProducts do
		if p.Id == productId then
			return key, p
		end
	end
	return nil, nil
end

function ProductConfig.FindGamePass(passId: number): (string?, any)
	if passId == 0 then
		return nil, nil
	end
	for key, p in ProductConfig.GamePasses do
		if p.Id == passId then
			return key, p
		end
	end
	return nil, nil
end

return ProductConfig
