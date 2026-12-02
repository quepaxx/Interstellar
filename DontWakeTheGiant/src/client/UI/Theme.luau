--!strict
-- Design tokens for every interface (palette from the design brief).

local Theme = {}

Theme.Colors = {
	Purple = Color3.fromHex("7655E8"),
	PurpleDark = Color3.fromHex("5A3FC4"),
	Teal = Color3.fromHex("27C7B8"),
	TealDark = Color3.fromHex("1A9C90"),
	Gold = Color3.fromHex("FFC83D"),
	GoldDark = Color3.fromHex("E0A21C"),
	Red = Color3.fromHex("FF5252"),
	RedDark = Color3.fromHex("C93636"),
	Green = Color3.fromHex("53D769"),
	GreenDark = Color3.fromHex("34A84A"),
	Orange = Color3.fromHex("FF9A3C"),
	Dark = Color3.fromHex("24243A"),
	DarkSoft = Color3.fromHex("34345A"),
	Panel = Color3.fromHex("F5F3FF"),
	Text = Color3.fromHex("FFFFFF"),
	TextDark = Color3.fromHex("24243A"),
	Muted = Color3.fromHex("9A98B8"),
}

Theme.Rarity = {
	Common = Color3.fromRGB(235, 235, 240),
	Uncommon = Color3.fromRGB(83, 215, 105),
	Rare = Color3.fromRGB(70, 150, 255),
	Epic = Color3.fromRGB(170, 90, 255),
	Legendary = Color3.fromRGB(255, 170, 40),
}

Theme.Font = Enum.Font.FredokaOne
Theme.FontBody = Enum.Font.GothamBold
Theme.Corner = UDim.new(0, 16)
Theme.CornerSmall = UDim.new(0, 10)
Theme.Stroke = 3

return Theme
