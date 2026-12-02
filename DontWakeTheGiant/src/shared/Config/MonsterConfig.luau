--!strict
-- Monster definitions. New monsters reuse MonsterService; only data + a builder are new.

local MonsterConfig = {}

MonsterConfig.Monsters = {
	Grumble = {
		Id = "Grumble",
		DisplayName = "Grumble",
		Builder = "Grumble", -- Builders.MonsterBuilder entry
		WalkSpeed = 13,
		RunSpeed = 19, -- players sprint at 22: escapable, but not trivially
		DetectionRange = 120,
		LoseTargetRange = 150,
		AwakeDuration = 38, -- seconds awake before trying to go back to sleep
		WakeUpTime = 3.2, -- seconds of wake-up animation before hunting
		ReturnToSleepTime = 3,
		SearchTime = 6,
		Pathfinding = {
			AgentRadius = 5,
			AgentHeight = 30,
			AgentCanJump = false,
			RecomputeInterval = 0.8,
			StuckTime = 2.5,
			StuckDistance = 2,
		},
		Attacks = {
			Stomp = {
				Damage = 50,
				Radius = 11,
				Range = 22, -- max distance from monster to target to attempt
				WarningTime = 1.1,
				Cooldown = 4.5,
				Knockback = 55,
			},
			Swipe = {
				Damage = 35,
				Range = 18,
				Arc = 100, -- degrees in front
				WarningTime = 0.7,
				Cooldown = 3.5,
				Knockback = 70,
			},
			Roar = {
				Radius = 45,
				SlowMultiplier = 0.6,
				SlowDuration = 2.5,
				WarningTime = 0.6,
				Cooldown = 16,
				StandTime = 1.6,
			},
		},
		-- Targeting weights (higher = more likely to chase).
		Targeting = {
			DistanceWeight = 1.0,
			RecentNoiseWeight = 35,
			VisibleWeight = 25,
			HiddenPenalty = 0.1, -- multiplier applied to hidden players' scores
			RecentTargetPenalty = 0.6, -- multiplier for the previous target (spread the chaos)
			RetargetInterval = 4,
		},
		Colors = {
			Body = Color3.fromRGB(64, 196, 186), -- teal
			Belly = Color3.fromRGB(130, 226, 214),
			Spots = Color3.fromRGB(38, 138, 140),
			Horns = Color3.fromRGB(250, 236, 200),
			Accent = Color3.fromRGB(255, 166, 60),
			Eye = Color3.fromRGB(30, 30, 40),
			Nose = Color3.fromRGB(240, 120, 110),
		},
		-- Sound keys from AudioConfig.
		Sounds = {
			Snore = "Snore",
			Wake = "MonsterWake",
			Roar = "Roar",
			Stomp = "Stomp",
			Footstep = "MonsterStep",
		},
	},
}

function MonsterConfig.Get(id: string)
	return MonsterConfig.Monsters[id]
end

return MonsterConfig
