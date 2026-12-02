--!nonstrict
-- Map registry. Each map has a builder (Builders.<Builder>) that creates a Model with
-- tagged/named markers (see docs in Builders/BedroomBuilder.luau). Gameplay systems only
-- read those markers, so new maps plug into the same round/loot/alertness systems.

local MapConfig = {}

MapConfig.Maps = {
	GiantBedroom = {
		Id = "GiantBedroom",
		DisplayName = "The Giant's Bedroom",
		Description = "Grumble is napping. Don't step on the squeaky floorboards!",
		Builder = "BedroomBuilder",
		MonsterId = "Grumble",
		Enabled = true,
		Origin = Vector3.new(0, 0, 0),
		Size = Vector3.new(220, 90, 180),
		RoundTime = 180, -- overrides GameConfig.Round.GameplayTime when set
		AlertnessMultiplier = 1.0,
		RandomEvents = { "Sneeze", "AlarmClock", "Sleepwalk" },
		Lighting = {
			Ambient = Color3.fromRGB(120, 110, 140),
			OutdoorAmbient = Color3.fromRGB(150, 140, 170),
			Brightness = 2,
			ClockTime = 20.5,
			FogColor = Color3.fromRGB(60, 50, 90),
			FogEnd = 900,
		},
		Music = "BedroomAmbience",
		Thumbnail = "", -- rbxassetid:// once a thumbnail image is uploaded
	},
	-- Future maps (P2). Keep Enabled = false until their builder + monster exist.
	ChefKitchen = {
		Id = "ChefKitchen",
		DisplayName = "Don't Wake the Chef",
		Description = "Coming soon",
		Builder = "",
		MonsterId = "ChefChomps",
		Enabled = false,
		Origin = Vector3.new(0, 0, 0),
		Size = Vector3.new(220, 90, 180),
		RandomEvents = {},
	},
}

MapConfig.DefaultMap = "GiantBedroom"

-- The lobby lives away from the arena so both can coexist.
MapConfig.LobbyOrigin = Vector3.new(0, 0, -400)

function MapConfig.GetEnabled(): { any }
	local list = {}
	for _, map in MapConfig.Maps do
		if map.Enabled then
			table.insert(list, map)
		end
	end
	table.sort(list, function(a, b)
		return a.Id < b.Id
	end)
	return list
end

return MapConfig
