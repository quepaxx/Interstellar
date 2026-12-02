--!strict
-- Sound registry. Ids are intentionally empty: no audio asset IDs have been invented.
-- Fill these with rbxassetid://<id> of sounds YOU uploaded (or ForgeGUI-generated + published)
-- and record their licence in ASSET_LICENSES.md. Empty ids are skipped silently, so the game
-- runs fine without audio. Volume is a 0..1 base volume; Group is "SFX" or "Music".

local AudioConfig = {}

AudioConfig.Sounds = {
	-- Monster
	Snore = { Id = "", Volume = 0.6, Group = "SFX", Looped = true },
	MonsterWake = { Id = "", Volume = 0.9, Group = "SFX" },
	MonsterStep = { Id = "", Volume = 0.7, Group = "SFX" },
	Stomp = { Id = "", Volume = 1, Group = "SFX" },
	Roar = { Id = "", Volume = 1, Group = "SFX" },
	Sneeze = { Id = "", Volume = 0.9, Group = "SFX" },
	AlarmRing = { Id = "", Volume = 0.7, Group = "SFX", Looped = true },
	-- Player / loot
	LootPickup = { Id = "", Volume = 0.6, Group = "SFX" },
	RareLoot = { Id = "", Volume = 0.8, Group = "SFX" },
	Extract = { Id = "", Volume = 0.8, Group = "SFX" },
	Coins = { Id = "", Volume = 0.6, Group = "SFX" },
	LevelUp = { Id = "", Volume = 0.8, Group = "SFX" },
	Squeak = { Id = "", Volume = 0.9, Group = "SFX" },
	Slip = { Id = "", Volume = 0.8, Group = "SFX" },
	Poof = { Id = "", Volume = 0.7, Group = "SFX" },
	-- UI
	Click = { Id = "", Volume = 0.4, Group = "SFX" },
	Countdown = { Id = "", Volume = 0.5, Group = "SFX" },
	Warning = { Id = "", Volume = 0.6, Group = "SFX" },
	-- Music
	LobbyMusic = { Id = "", Volume = 0.35, Group = "Music", Looped = true },
	BedroomAmbience = { Id = "", Volume = 0.3, Group = "Music", Looped = true },
	ChaseMusic = { Id = "", Volume = 0.4, Group = "Music", Looped = true },
}

return AudioConfig
