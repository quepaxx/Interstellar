--!strict
-- Central balancing + feature configuration. Every tunable gameplay number lives here
-- (or in the sibling Config modules) so balancing never requires touching service code.

local GameConfig = {}

GameConfig.Version = "0.1.0"

GameConfig.Features = {
	MapVoting = true, -- only shown when >= 2 maps are Enabled in MapConfig
	Sabotage = true,
	RandomEvents = true,
	Hiding = true,
	DailyRewards = true,
	Cosmetics = true,
	Monetization = true, -- prompts only appear for products whose IDs are configured
	CoinPacks = false, -- keep off until the economy has been play-tested
	Rebirth = false, -- implemented; enable after Studio testing (see DEVELOPMENT_LOG.md)
	Tutorial = true,
	Analytics = true,
}

GameConfig.Players = {
	MaxPerServer = 12,
	MinToStart = 1,
}

GameConfig.Round = {
	IntermissionTime = 20,
	VotingTime = 10,
	PreparingTime = 5,
	GameplayTime = 180,
	FinalEscapeTime = 30,
	ResultsTime = 10,
	-- Round ends early if every participant has been eliminated.
	EndWhenAllEliminated = true,
}

GameConfig.Player = {
	MaxHealth = 100,
	WalkSpeed = 16,
	SprintSpeed = 22,
	CrouchSpeed = 8,
	JumpPower = 50,
	CrouchJumpPower = 0,
	-- Each weight unit carried reduces speed by this fraction, capped.
	WeightSlowPerUnit = 0.025,
	MaxWeightSlow = 0.25,
	Stamina = {
		Max = 100,
		DrainPerSecond = 22,
		RegenPerSecond = 16,
		RegenDelay = 0.8, -- seconds after sprinting stops before regen starts
		MinToStartSprint = 15,
	},
	InteractDistance = 14, -- server-side validation distance for prompts
}

GameConfig.Alertness = {
	Max = 100,
	SuspiciousAt = 40,
	DisturbedAt = 70,
	TickRate = 0.2, -- seconds between server noise ticks
	-- Continuous (per second, per player) contributions. Scaled by ScaleForPlayers().
	WalkPerSecond = 0.05,
	SprintPerSecond = 1.0,
	CrouchPerSecond = 0,
	ProximityPerSecond = 0.9, -- while inside the monster's proximity zone (sleeping)
	ProximityRadius = 38,
	-- One-shot events.
	Jump = 2,
	DropLoot = 3,
	SqueakyToy = 8,
	FakeTreasure = 3,
	BananaSlip = 2,
	-- Decay.
	QuietDelay = 3, -- seconds with no noise before decay starts
	DecayPerSecond = 1.4,
	-- After the giant goes back to sleep, the meter resets to this value.
	ResetAfterSleep = 35,
	-- Noise feed: only events >= this amount are broadcast to the HUD feed.
	FeedThreshold = 2,
}

-- Continuous noise multiplier so full servers don't wake the giant in seconds.
function GameConfig.ScaleForPlayers(activeCount: number): number
	if activeCount <= 1 then
		return 1
	end
	return 1 / math.sqrt(activeCount)
end

GameConfig.Hiding = {
	MaxDuration = 20, -- seconds before being pushed out
	Cooldown = 4, -- seconds between hides for one player
	-- Chance per targeting check that the giant notices a hidden player within DiscoverRadius.
	DiscoverChance = 0.15,
	DiscoverRadius = 14,
}

GameConfig.Sabotage = {
	PlaceCooldown = 6,
	MaxActivePerPlayer = 3,
	MaxActiveTotal = 24,
	ArmDelay = 1.5,
	TriggerRadius = 3.2,
	StunImmunity = 4, -- seconds a player can't be stunned again
	MinDistanceFromExtraction = 18,
	MinDistanceFromSpawn = 14,
	Traps = {
		SqueakyToy = { Charges = 2, DisplayName = "Squeaky Toy", Lifetime = 90 },
		BananaPeel = { Charges = 2, DisplayName = "Banana Peel", Lifetime = 90, StunTime = 1.2 },
		FakeTreasure = { Charges = 1, DisplayName = "Fake Treasure", Lifetime = 120 },
	},
}

GameConfig.RandomEvents = {
	FirstEventDelay = 35, -- seconds into gameplay before the first event can happen
	MinInterval = 35,
	MaxInterval = 55,
	WarningTime = 3,
	Sneeze = { Weight = 3, Alertness = 4, ShakeRadius = 60 },
	AlarmClock = { Weight = 2, AlertnessPerSecond = 1.5, MaxDuration = 25 },
	Sleepwalk = { Weight = 2, Duration = 12, Speed = 7 },
}

GameConfig.Rewards = {
	Participation = 10,
	Survival = 25,
	Placement = { 75, 40, 20 },
	CoinsPerLootValue = 0.5,
	XPBase = 20,
	XPPerLootValue = 0.1,
	XPSurvival = 15,
	XPPlacement = { 40, 25, 10 },
	-- Anti-AFK: a participant must move at least this far OR perform a loot action.
	MinDistanceForParticipation = 60,
}

GameConfig.Progression = {
	MaxLevel = 500,
}

-- XP required to go from `level` to `level + 1`.
function GameConfig.XPForLevel(level: number): number
	return math.floor(100 * level ^ 1.25)
end

GameConfig.Rebirth = {
	RequiredLevel = 25,
	RequiredCoins = 25000,
	CoinBonusPerRebirth = 0.05, -- +5% round coins per rebirth
	MaxBonus = 0.25,
}

GameConfig.Daily = {
	-- Index 1..7; day 7 also grants a cosmetic (if not owned) else the coins.
	Coins = { 50, 100, 150, 200, 300, 500, 750 },
	Day7Cosmetic = "Backpack_Cookie",
	-- If the player misses more than this many days the streak restarts at day 1.
	StreakGraceDays = 1,
}

GameConfig.Data = {
	StoreName = "DWTG_PlayerData_v1",
	DevStoreName = "DWTG_PlayerData_DEV_v1", -- used automatically in Studio
	AutosaveInterval = 120,
	SessionLockTimeout = 600, -- seconds before a stale session lock may be taken over
	MaxLoadAttempts = 6,
	MaxProcessedReceipts = 100,
}

GameConfig.Admin = {
	-- Roblox UserIds allowed to use dev commands in live servers. Studio always allowed.
	UserIds = {} :: { number },
	ChatPrefix = ";",
}

GameConfig.RateLimits = {
	MoveMode = { Rate = 8, Burst = 12 },
	DropLoot = { Rate = 2, Burst = 3 },
	PlaceTrap = { Rate = 1, Burst = 2 },
	ExitHide = { Rate = 2, Burst = 3 },
	Request = { Rate = 6, Burst = 10 },
	AdminCommand = { Rate = 4, Burst = 6 },
}

return GameConfig
