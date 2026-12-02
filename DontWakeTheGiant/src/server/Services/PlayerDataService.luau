--!nonstrict
-- Persistent player data.
--  * Versioned schema + migrations + reconcile with defaults.
--  * Session locking through UpdateAsync (a second server can't overwrite our session).
--  * Retries with exponential backoff, autosave, save on leave, BindToClose.
--  * Studio uses a separate DEV DataStore; if API access is disabled in Studio, an
--    in-memory mock profile is used (clearly flagged, never persisted).
--  * If a live load fails, the player is NOT given a default profile that could overwrite
--    their real data: DataLoaded stays false, rewards/purchases are blocked, and loading
--    keeps retrying in the background.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local CosmeticConfig = require(ReplicatedStorage.Shared.Config.CosmeticConfig)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)

local SCHEMA_VERSION = 1

local PlayerDataService = {}
PlayerDataService.ProfileLoaded = Signal.new() -- (player, data)
PlayerDataService.MockMode = false

type Profile = {
	Data: any,
	Loaded: boolean,
	Mock: boolean,
	Dirty: boolean,
	Saving: boolean,
	Released: boolean,
}

local profiles: { [Player]: Profile } = {}
local store: DataStore? = nil
local shuttingDown = false

local function deepCopy(t: any): any
	if type(t) ~= "table" then
		return t
	end
	local out = {}
	for k, v in t do
		out[k] = deepCopy(v)
	end
	return out
end

function PlayerDataService.DefaultData(): any
	local owned = {}
	for _, id in CosmeticConfig.Defaults do
		owned[id] = true
	end
	return {
		Version = SCHEMA_VERSION,
		Coins = 0,
		XP = 0,
		Level = 1,
		Rebirths = 0,
		Upgrades = { Backpack = 0, Stealth = 0, Stamina = 0 },
		OwnedCosmetics = owned,
		Equipped = deepCopy(CosmeticConfig.Defaults),
		Loadouts = {},
		Daily = { LastClaimDay = 0, Streak = 0 },
		Stats = {
			Wins = 0,
			RoundsPlayed = 0,
			LootExtracted = 0,
			BestRound = 0,
			Escapes = 0,
			Eliminations = 0,
		},
		Settings = { MusicVolume = 0.5, SfxVolume = 0.8, CameraShake = true, TutorialDone = false },
		Receipts = {},
		XPBoostUntil = 0,
		CreatedAt = os.time(),
	}
end

-- Fill missing keys from defaults without overwriting existing values.
local function reconcile(target: any, template: any)
	for k, v in template do
		if target[k] == nil then
			target[k] = deepCopy(v)
		elseif type(v) == "table" and type(target[k]) == "table" and k ~= "Receipts" and k ~= "Loadouts" then
			reconcile(target[k], v)
		end
	end
end

-- Sequential migrations: migrations[n] upgrades version n -> n+1.
local migrations: { [number]: (any) -> () } = {
	-- [1] = function(data) ... data.Version = 2 end,
}

local function migrate(data: any): any
	if type(data) ~= "table" then
		return PlayerDataService.DefaultData()
	end
	data.Version = tonumber(data.Version) or 1
	while data.Version < SCHEMA_VERSION do
		local step = migrations[data.Version]
		if not step then
			break
		end
		step(data)
	end
	reconcile(data, PlayerDataService.DefaultData())
	-- Validate numeric fields (defensive against corrupt data).
	for _, key in { "Coins", "XP", "Level", "Rebirths", "XPBoostUntil" } do
		if type(data[key]) ~= "number" or data[key] ~= data[key] then
			data[key] = (key == "Level") and 1 or 0
		end
	end
	data.Coins = math.max(0, math.floor(data.Coins))
	data.Level = math.clamp(math.floor(data.Level), 1, GameConfig.Progression.MaxLevel)
	return data
end

local function keyFor(userId: number): string
	return "u_" .. tostring(userId)
end

local function backoff(attempt: number)
	task.wait(math.min(2 ^ attempt, 30) + math.random())
end

-- Returns (success, data | nil). success=false -> could not load safely.
local function loadFromStore(player: Player): (boolean, any)
	assert(store)
	local key = keyFor(player.UserId)
	for attempt = 1, GameConfig.Data.MaxLoadAttempts do
		local lockedElsewhere = false
		local ok, result = pcall(function()
			return (store :: DataStore):UpdateAsync(key, function(old: any)
				lockedElsewhere = false
				local record = old
				if type(record) ~= "table" then
					record = { Data = nil }
				elseif record.Data == nil and record.Version ~= nil then
					-- Legacy: raw data stored without wrapper.
					record = { Data = record }
				end
				local lock = record.Lock
				if type(lock) == "table" and lock.JobId ~= game.JobId
					and (os.time() - (tonumber(lock.Time) or 0)) < GameConfig.Data.SessionLockTimeout then
					lockedElsewhere = true
					return nil -- cancel write
				end
				record.Lock = { JobId = game.JobId, Time = os.time() }
				return record
			end)
		end)
		if not player.Parent then
			return false, nil
		end
		if ok and not lockedElsewhere then
			local record = result
			return true, migrate(record and record.Data or PlayerDataService.DefaultData())
		end
		if not ok then
			warn("[DWTG][Data] load failed for", player.UserId, result)
		else
			warn("[DWTG][Data] session locked elsewhere for", player.UserId, "- retrying")
		end
		backoff(attempt)
	end
	return false, nil
end

local function saveToStore(player: Player, profile: Profile, release: boolean): boolean
	if profile.Mock or not profile.Loaded or not store then
		return true
	end
	if profile.Saving and not release then
		return false
	end
	profile.Saving = true
	local key = keyFor(player.UserId)
	local dataCopy = deepCopy(profile.Data)
	local success = false
	for attempt = 1, 4 do
		local stolen = false
		local ok, err = pcall(function()
			(store :: DataStore):UpdateAsync(key, function(old: any)
				stolen = false
				if type(old) == "table" and type(old.Lock) == "table" and old.Lock.JobId ~= game.JobId then
					stolen = true
					return nil -- another server owns this session; never overwrite
				end
				-- Second return value = UserIds associated with the key (GDPR tooling).
				return {
					Data = dataCopy,
					Lock = (not release) and { JobId = game.JobId, Time = os.time() } or nil,
				}, { player.UserId }
			end)
		end)
		if ok then
			if stolen then
				warn("[DWTG][Data] save skipped: session owned by another server", player.UserId)
			end
			success = not stolen
			break
		end
		warn("[DWTG][Data] save failed", player.UserId, err)
		if shuttingDown and attempt >= 2 then
			break
		end
		backoff(attempt)
	end
	if success then
		profile.Dirty = false
	end
	profile.Saving = false
	return success
end

function PlayerDataService.Get(player: Player): any?
	local p = profiles[player]
	if p and p.Loaded then
		return p.Data
	end
	return nil
end

function PlayerDataService.IsLoaded(player: Player): boolean
	local p = profiles[player]
	return p ~= nil and p.Loaded
end

function PlayerDataService.IsMock(player: Player): boolean
	local p = profiles[player]
	return p ~= nil and p.Mock
end

-- Mutate data through this so the profile is marked dirty. Returns false if not loaded.
function PlayerDataService.Update(player: Player, fn: (any) -> ()): boolean
	local p = profiles[player]
	if not p or not p.Loaded then
		return false
	end
	fn(p.Data)
	p.Dirty = true
	return true
end

-- Immediate save (used after purchases). Returns true when the write succeeded.
function PlayerDataService.SaveNow(player: Player): boolean
	local p = profiles[player]
	if not p then
		return false
	end
	if p.Mock then
		return true
	end
	-- Wait for an in-flight save, then save again so this change is included.
	local t0 = os.clock()
	while p.Saving and os.clock() - t0 < 15 do
		task.wait(0.2)
	end
	return saveToStore(player, p, false)
end

local function finishLoad(player: Player, data: any, mock: boolean)
	local p = profiles[player]
	if not p then
		return
	end
	p.Data = data
	p.Loaded = true
	p.Mock = mock
	player:SetAttribute(Constants.Attr.DataLoaded, true)
	player:SetAttribute(Constants.Attr.DataMock, mock)
	PlayerDataService.ProfileLoaded:Fire(player, data)
end

local function onPlayerAdded(player: Player)
	if profiles[player] then
		return
	end
	local profile: Profile = { Data = nil, Loaded = false, Mock = false, Dirty = false, Saving = false, Released = false }
	profiles[player] = profile
	player:SetAttribute(Constants.Attr.DataLoaded, false)

	if PlayerDataService.MockMode then
		finishLoad(player, PlayerDataService.DefaultData(), true)
		return
	end

	task.spawn(function()
		while player.Parent and not profile.Loaded do
			local ok, data = loadFromStore(player)
			if ok and player.Parent then
				finishLoad(player, data, false)
				return
			end
			if not player.Parent then
				return
			end
			-- Never hand out a default profile that could overwrite real data.
			player:SetAttribute(Constants.Attr.DataLoaded, false)
			task.wait(30)
		end
	end)
end

local function onPlayerRemoving(player: Player)
	local p = profiles[player]
	if not p then
		return
	end
	if p.Loaded and not p.Released then
		p.Released = true
		saveToStore(player, p, true)
	end
	profiles[player] = nil
end

function PlayerDataService.Init()
	local storeName = RunService:IsStudio() and GameConfig.Data.DevStoreName or GameConfig.Data.StoreName
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(storeName)
	end)
	if ok then
		store = result
	end
	if RunService:IsStudio() then
		-- Probe API access; Studio without "Enable Studio Access to API Services" fails here.
		local probeOk = ok and pcall(function()
			(store :: DataStore):GetAsync("__probe")
		end)
		if not probeOk then
			PlayerDataService.MockMode = true
			warn("[DWTG][Data] Studio API access unavailable -> using in-memory MOCK profiles (nothing is saved).")
		end
	elseif not ok then
		warn("[DWTG][Data] Could not open DataStore:", result)
	end
end

function PlayerDataService.Start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, p in Players:GetPlayers() do
		task.spawn(onPlayerAdded, p)
	end

	task.spawn(function()
		while true do
			task.wait(GameConfig.Data.AutosaveInterval)
			for player, p in profiles do
				if p.Loaded and not p.Mock and not p.Released then
					task.spawn(saveToStore, player, p, false)
				end
			end
		end
	end)

	game:BindToClose(function()
		shuttingDown = true
		if RunService:IsStudio() and PlayerDataService.MockMode then
			return
		end
		local pending = 0
		for player, p in profiles do
			if p.Loaded and not p.Released then
				p.Released = true
				pending += 1
				task.spawn(function()
					saveToStore(player, p, true)
					pending -= 1
				end)
			end
		end
		local t0 = os.clock()
		while pending > 0 and os.clock() - t0 < 25 do
			task.wait(0.1)
		end
	end)
end

-- Dev tool: wipe the current profile back to defaults (Studio/admin only, never production).
function PlayerDataService.ResetProfile(player: Player)
	local p = profiles[player]
	if p and p.Loaded then
		p.Data = PlayerDataService.DefaultData()
		p.Dirty = true
		PlayerDataService.ProfileLoaded:Fire(player, p.Data)
	end
end

return PlayerDataService
