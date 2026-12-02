--!nonstrict
-- Coins, XP, levels, rebirths and the profile snapshot sent to the client UI.
-- The ONLY place persistent currency/XP changes (all callers are server-side services).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local UpgradeConfig = require(ReplicatedStorage.Shared.Config.UpgradeConfig)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Net = require(script.Parent.Parent.Util.Net)

local ProgressionService = {}
local S: any

local pendingSync: { [Player]: boolean } = {}

function ProgressionService.Init(services)
	S = services
end

local function applyAttributes(player: Player, data: any)
	player:SetAttribute(Constants.Attr.Coins, data.Coins)
	player:SetAttribute(Constants.Attr.Level, data.Level)
	player:SetAttribute(Constants.Attr.XP, data.XP)
	player:SetAttribute(Constants.Attr.Rebirths, data.Rebirths)
	player:SetAttribute(Constants.Attr.Capacity, UpgradeConfig.Capacity(data.Upgrades.Backpack))
	local ls = player:FindFirstChild("leaderstats")
	if ls then
		local lvl = ls:FindFirstChild("Level") :: IntValue?
		if lvl then
			lvl.Value = data.Level
		end
	end
end

function ProgressionService.BuildSnapshot(player: Player): any
	local data = S.PlayerDataService.Get(player)
	if not data then
		return { Loaded = false }
	end
	local daily = S.DailyRewardService.GetState(player)
	return {
		Loaded = true,
		Mock = S.PlayerDataService.IsMock(player),
		Coins = data.Coins,
		XP = data.XP,
		Level = data.Level,
		XPNeeded = GameConfig.XPForLevel(data.Level),
		Rebirths = data.Rebirths,
		Upgrades = data.Upgrades,
		Owned = data.OwnedCosmetics,
		Equipped = data.Equipped,
		Loadouts = data.Loadouts,
		MaxLoadouts = S.CosmeticService.MaxLoadouts(player),
		Daily = daily,
		Settings = data.Settings,
		Stats = data.Stats,
		Passes = S.PurchaseService.GetPassSnapshot(player),
		XPBoostUntil = data.XPBoostUntil,
		ServerTime = os.time(),
		Features = GameConfig.Features,
	}
end

-- Debounced: many changes in one frame produce one network message.
function ProgressionService.Sync(player: Player)
	if pendingSync[player] then
		return
	end
	pendingSync[player] = true
	task.defer(function()
		pendingSync[player] = nil
		if not player.Parent then
			return
		end
		local data = S.PlayerDataService.Get(player)
		if data then
			applyAttributes(player, data)
		end
		Net.Remote("ProfileUpdated"):FireClient(player, ProgressionService.BuildSnapshot(player))
	end)
end

function ProgressionService.AddCoins(player: Player, amount: number, reason: string): boolean
	amount = math.floor(amount)
	if amount <= 0 then
		return false
	end
	local endBalance = 0
	local ok = S.PlayerDataService.Update(player, function(data)
		data.Coins += amount
		endBalance = data.Coins
	end)
	if ok then
		S.AnalyticsService.Economy(player, "Source", amount, endBalance, reason)
		ProgressionService.Sync(player)
	end
	return ok
end

-- Atomic check-and-spend. Returns true only if the coins were deducted.
function ProgressionService.SpendCoins(player: Player, amount: number, reason: string): boolean
	amount = math.floor(amount)
	if amount <= 0 then
		return false
	end
	local data = S.PlayerDataService.Get(player)
	if not data or data.Coins < amount then
		return false
	end
	local endBalance = 0
	S.PlayerDataService.Update(player, function(d)
		d.Coins -= amount
		endBalance = d.Coins
	end)
	S.AnalyticsService.Economy(player, "Sink", amount, endBalance, reason)
	ProgressionService.Sync(player)
	return true
end

function ProgressionService.XPMultiplier(player: Player): number
	local data = S.PlayerDataService.Get(player)
	local mult = 1
	if S.PurchaseService.HasPass(player, "DoubleXP") then
		mult *= 2
	end
	if data and data.XPBoostUntil > os.time() then
		mult *= 2
	end
	return mult
end

-- Returns the amount actually granted (after multipliers).
function ProgressionService.AddXP(player: Player, amount: number): number
	amount = math.floor(amount * ProgressionService.XPMultiplier(player))
	if amount <= 0 then
		return 0
	end
	local levelsGained = 0
	local newLevel = 1
	S.PlayerDataService.Update(player, function(data)
		data.XP += amount
		while data.Level < GameConfig.Progression.MaxLevel and data.XP >= GameConfig.XPForLevel(data.Level) do
			data.XP -= GameConfig.XPForLevel(data.Level)
			data.Level += 1
			levelsGained += 1
		end
		newLevel = data.Level
	end)
	if levelsGained > 0 then
		Net.Effect(player, "LevelUp", { Level = newLevel })
		S.CosmeticService.GrantLevelUnlocks(player)
	end
	ProgressionService.Sync(player)
	return amount
end

function ProgressionService.CoinBonus(player: Player): number
	local data = S.PlayerDataService.Get(player)
	if not data then
		return 1
	end
	return 1 + math.min(data.Rebirths * GameConfig.Rebirth.CoinBonusPerRebirth, GameConfig.Rebirth.MaxBonus)
end

function ProgressionService.Rebirth(player: Player): any
	if not GameConfig.Features.Rebirth then
		return { ok = false, err = "Rebirths are coming soon!" }
	end
	local data = S.PlayerDataService.Get(player)
	if not data then
		return { ok = false, err = "Data not loaded" }
	end
	if S.RoundService.IsParticipant(player) then
		return { ok = false, err = "Finish the round first" }
	end
	if data.Level < GameConfig.Rebirth.RequiredLevel or data.Coins < GameConfig.Rebirth.RequiredCoins then
		return { ok = false, err = "Requirements not met" }
	end
	S.PlayerDataService.Update(player, function(d)
		d.Coins = 0
		d.Level = 1
		d.XP = 0
		d.Upgrades = { Backpack = 0, Stealth = 0, Stamina = 0 }
		d.Rebirths += 1
		d.OwnedCosmetics.Title_Reborn = true
		d.OwnedCosmetics.Trail_Rebirth = true
	end)
	S.CosmeticService.GrantLevelUnlocks(player)
	S.CosmeticService.Apply(player)
	S.AnalyticsService.Custom(player, "Rebirth", data.Rebirths)
	Net.Effect(player, "Celebrate", { Text = "REBORN!" })
	ProgressionService.Sync(player)
	return { ok = true }
end

function ProgressionService.Start()
	S.PlayerDataService.ProfileLoaded:Connect(function(player: Player, data: any)
		applyAttributes(player, data)
		S.CosmeticService.GrantLevelUnlocks(player)
		ProgressionService.Sync(player)
	end)

	local function makeLeaderstats(player: Player)
		if player:FindFirstChild("leaderstats") then
			return
		end
		local ls = Instance.new("Folder")
		ls.Name = "leaderstats"
		local loot = Instance.new("IntValue")
		loot.Name = "Loot"
		loot.Parent = ls
		local lvl = Instance.new("IntValue")
		lvl.Name = "Level"
		lvl.Value = 1
		lvl.Parent = ls
		ls.Parent = player
	end
	Players.PlayerAdded:Connect(makeLeaderstats)
	for _, p in Players:GetPlayers() do
		makeLeaderstats(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		pendingSync[p] = nil
	end)

	Net.Handle("GetProfile", function(player)
		return ProgressionService.BuildSnapshot(player)
	end)
	Net.Handle("Rebirth", function(player)
		return ProgressionService.Rebirth(player)
	end)
	Net.Handle("UpdateSettings", function(player, args)
		if type(args) ~= "table" then
			return { ok = false }
		end
		local ok = S.PlayerDataService.Update(player, function(data)
			local s = data.Settings
			if typeof(args.MusicVolume) == "number" then
				s.MusicVolume = math.clamp(args.MusicVolume, 0, 1)
			end
			if typeof(args.SfxVolume) == "number" then
				s.SfxVolume = math.clamp(args.SfxVolume, 0, 1)
			end
			if typeof(args.CameraShake) == "boolean" then
				s.CameraShake = args.CameraShake
			end
			if args.TutorialDone == true then
				if not s.TutorialDone then
					S.AnalyticsService.Funnel(player, 5, "TutorialCompleted")
				end
				s.TutorialDone = true
			end
		end)
		return { ok = ok }
	end)
end

return ProgressionService
