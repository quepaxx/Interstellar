--!strict
-- Purely visual cosmetics. Cosmetics NEVER change hitboxes, speed, stealth or damage:
-- backpack/trail parts are Massless, CanCollide/CanTouch/CanQuery = false.

export type Cosmetic = {
	Id: string,
	Category: "Backpack" | "Trail" | "Title" | "Victory",
	DisplayName: string,
	Price: number?, -- coins; nil = not sold for coins
	Source: string?, -- "Default" | "Coins" | "VIP" | "Bundle" | "Daily" | "Rebirth" | "Product" | "Level"
	Level: number?, -- unlocked automatically at this level
	Color: Color3?,
	Color2: Color3?,
	Text: string?, -- titles
}

local CosmeticConfig = {}

CosmeticConfig.Categories = { "Backpack", "Trail", "Title", "Victory" }

CosmeticConfig.Items = {
	-- Backpacks
	{ Id = "Backpack_Default", Category = "Backpack", DisplayName = "Thief Sack", Source = "Default", Color = Color3.fromRGB(150, 110, 70), Color2 = Color3.fromRGB(118, 85, 232) },
	{ Id = "Backpack_Cardboard", Category = "Backpack", DisplayName = "Cardboard Box", Source = "Coins", Price = 400, Color = Color3.fromRGB(196, 150, 96), Color2 = Color3.fromRGB(160, 120, 70) },
	{ Id = "Backpack_Ninja", Category = "Backpack", DisplayName = "Ninja Pack", Source = "Coins", Price = 1200, Color = Color3.fromRGB(40, 40, 52), Color2 = Color3.fromRGB(255, 82, 82) },
	{ Id = "Backpack_Golden", Category = "Backpack", DisplayName = "Golden Pack", Source = "Coins", Price = 5000, Color = Color3.fromRGB(255, 200, 61), Color2 = Color3.fromRGB(255, 240, 180) },
	{ Id = "Backpack_Rainbow", Category = "Backpack", DisplayName = "Rainbow Pack", Source = "Level", Level = 15, Color = Color3.fromRGB(255, 90, 160), Color2 = Color3.fromRGB(90, 200, 255) },
	{ Id = "Backpack_Cookie", Category = "Backpack", DisplayName = "Cookie Jar", Source = "Daily", Color = Color3.fromRGB(210, 160, 100), Color2 = Color3.fromRGB(90, 55, 30) },
	{ Id = "Backpack_Monster", Category = "Backpack", DisplayName = "Mini Grumble Pack", Source = "Bundle", Color = Color3.fromRGB(64, 196, 186), Color2 = Color3.fromRGB(250, 236, 200) },
	{ Id = "Backpack_Royal", Category = "Backpack", DisplayName = "Royal VIP Pack", Source = "VIP", Color = Color3.fromRGB(118, 85, 232), Color2 = Color3.fromRGB(255, 200, 61) },
	-- Trails
	{ Id = "Trail_None", Category = "Trail", DisplayName = "No Trail", Source = "Default" },
	{ Id = "Trail_Cookie", Category = "Trail", DisplayName = "Cookie Crumbs", Source = "Coins", Price = 750, Color = Color3.fromRGB(210, 160, 100), Color2 = Color3.fromRGB(110, 70, 40) },
	{ Id = "Trail_Sparkle", Category = "Trail", DisplayName = "Sparkle Trail", Source = "Product", Color = Color3.fromRGB(255, 255, 255), Color2 = Color3.fromRGB(39, 199, 184) },
	{ Id = "Trail_Rainbow", Category = "Trail", DisplayName = "Rainbow Trail", Source = "Bundle", Color = Color3.fromRGB(255, 82, 82), Color2 = Color3.fromRGB(118, 85, 232) },
	{ Id = "Trail_Shadow", Category = "Trail", DisplayName = "Sneaky Shadow", Source = "Level", Level = 10, Color = Color3.fromRGB(60, 50, 90), Color2 = Color3.fromRGB(36, 36, 58) },
	{ Id = "Trail_Rebirth", Category = "Trail", DisplayName = "Reborn Flame", Source = "Rebirth", Color = Color3.fromRGB(255, 160, 40), Color2 = Color3.fromRGB(255, 82, 82) },
	-- Titles
	{ Id = "Title_None", Category = "Title", DisplayName = "No Title", Source = "Default", Text = "" },
	{ Id = "Title_Sneaky", Category = "Title", DisplayName = "Sneaky", Source = "Level", Level = 5, Text = "Sneaky", Color = Color3.fromRGB(39, 199, 184) },
	{ Id = "Title_Pickpocket", Category = "Title", DisplayName = "Pickpocket", Source = "Coins", Price = 600, Text = "Pickpocket", Color = Color3.fromRGB(83, 215, 105) },
	{ Id = "Title_MasterThief", Category = "Title", DisplayName = "Master Thief", Source = "Level", Level = 25, Text = "Master Thief", Color = Color3.fromRGB(255, 200, 61) },
	{ Id = "Title_TreasureHunter", Category = "Title", DisplayName = "Treasure Hunter", Source = "Bundle", Text = "Treasure Hunter", Color = Color3.fromRGB(255, 170, 40) },
	{ Id = "Title_VIP", Category = "Title", DisplayName = "VIP", Source = "VIP", Text = "VIP", Color = Color3.fromRGB(255, 200, 61) },
	{ Id = "Title_Reborn", Category = "Title", DisplayName = "Reborn", Source = "Rebirth", Text = "Reborn", Color = Color3.fromRGB(255, 120, 60) },
	-- Victory effects
	{ Id = "Victory_None", Category = "Victory", DisplayName = "Simple Cheer", Source = "Default" },
	{ Id = "Victory_Confetti", Category = "Victory", DisplayName = "Confetti Pop", Source = "Coins", Price = 900, Color = Color3.fromRGB(255, 200, 61) },
	{ Id = "Victory_Fireworks", Category = "Victory", DisplayName = "VIP Fireworks", Source = "VIP", Color = Color3.fromRGB(118, 85, 232) },
} :: { Cosmetic }

CosmeticConfig.Defaults = {
	Backpack = "Backpack_Default",
	Trail = "Trail_None",
	Title = "Title_None",
	Victory = "Victory_None",
}

local byId: { [string]: Cosmetic } = {}
for _, c in CosmeticConfig.Items do
	byId[c.Id] = c
end

function CosmeticConfig.Get(id: string): Cosmetic?
	return byId[id]
end

return CosmeticConfig
