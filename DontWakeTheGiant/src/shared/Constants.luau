--!strict
-- Shared enums / names so client and server never disagree on strings.

local Constants = {}

Constants.RoundStates = {
	WaitingForPlayers = "WaitingForPlayers",
	Intermission = "Intermission",
	MapVoting = "MapVoting",
	LoadingMap = "LoadingMap",
	PreparingRound = "PreparingRound",
	MonsterSleeping = "MonsterSleeping",
	MonsterAlert = "MonsterAlert",
	MonsterAwake = "MonsterAwake",
	FinalEscape = "FinalEscape",
	RoundResults = "RoundResults",
	Cleanup = "Cleanup",
}

-- Round states in which loot/extraction/sabotage are live.
Constants.ActiveStates = {
	MonsterSleeping = true,
	MonsterAlert = true,
	MonsterAwake = true,
	FinalEscape = true,
}

Constants.MonsterStates = {
	Sleeping = "Sleeping",
	Suspicious = "Suspicious",
	Disturbed = "Disturbed",
	WakingUp = "WakingUp",
	Awake = "Awake",
	Searching = "Searching",
	ReturningToSleep = "ReturningToSleep",
	Sleepwalking = "Sleepwalking",
}

Constants.MoveModes = { Walk = "Walk", Sprint = "Sprint", Crouch = "Crouch" }

Constants.Tags = {
	Loot = "DWTG_Loot",
	LootSpawn = "DWTG_LootSpawn",
	PlayerSpawn = "DWTG_PlayerSpawn",
	Extraction = "DWTG_Extraction",
	HidingSpot = "DWTG_HidingSpot",
	NoisyObject = "DWTG_NoisyObject",
	Trap = "DWTG_Trap",
	Monster = "DWTG_Monster",
	AlarmClock = "DWTG_AlarmClock",
	MenuStand = "DWTG_MenuStand",
}

-- Player attribute names (replicated, read-only for clients).
Constants.Attr = {
	Coins = "Coins",
	Level = "Level",
	XP = "XP",
	Rebirths = "Rebirths",
	Capacity = "Capacity",
	Carried = "CarriedWeight",
	CarriedValue = "CarriedValue",
	Secured = "Secured",
	Stamina = "Stamina",
	MaxStamina = "MaxStamina",
	MoveMode = "MoveMode",
	Participant = "Participant",
	Eliminated = "Eliminated",
	Hidden = "Hidden",
	DataLoaded = "DataLoaded",
	DataMock = "DataMock",
	Title = "Title",
	VIP = "VIP",
	Admin = "Admin",
}

return Constants
