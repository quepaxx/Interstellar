--!nonstrict
-- End-of-round ranking + rewards. Ranking: secured loot (desc), then survival, then earliest
-- final extraction. Rewards are granted only through ProgressionService (server-side) and
-- only for meaningful participation (anti-AFK).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Net = require(script.Parent.Parent.Util.Net)

local R = GameConfig.Rewards

local RewardService = {}
local S: any

function RewardService.Init(services)
	S = services
end

function RewardService.Start() end

function RewardService.ProcessRound(records: { any }, mapId: string)
	local list = {}
	for _, r in records do
		if r.Player and r.Player.Parent then
			table.insert(list, r)
		end
	end
	table.sort(list, function(a, b)
		if a.Secured ~= b.Secured then
			return a.Secured > b.Secured
		end
		if a.Alive ~= b.Alive then
			return a.Alive
		end
		return a.LastExtractTime < b.LastExtractTime
	end)

	local rows = {}
	local podium = {}
	for i, r in list do
		local row = { Rank = i, Name = r.Name, UserId = r.UserId, Secured = r.Secured, Survived = r.Alive }
		table.insert(rows, row)
		if i <= 3 and r.Secured > 0 then
			table.insert(podium, row)
		end
	end

	for i, r in list do
		local player: Player = r.Player
		local meaningful = r.Moved >= R.MinDistanceForParticipation or r.Actions > 0
		local placed = (i <= 3 and r.Secured > 0) and i or nil
		local coins, xp = 0, 0
		if meaningful then
			coins = R.Participation + math.floor(r.Secured * R.CoinsPerLootValue)
			xp = R.XPBase + math.floor(r.Secured * R.XPPerLootValue)
			if r.Alive then
				coins += R.Survival
				xp += R.XPSurvival
			end
			if placed then
				coins += R.Placement[placed] or 0
				xp += R.XPPlacement[placed] or 0
			end
			coins = math.floor(coins * S.ProgressionService.CoinBonus(player))
		end

		local loaded = S.PlayerDataService.IsLoaded(player)
		local data = S.PlayerDataService.Get(player)
		local previousBest = data and data.Stats.BestRound or 0
		local grantedXP = 0
		if loaded and meaningful then
			S.ProgressionService.AddCoins(player, coins, "RoundReward")
			grantedXP = S.ProgressionService.AddXP(player, xp)
			S.PlayerDataService.Update(player, function(d)
				d.Stats.RoundsPlayed += 1
				d.Stats.LootExtracted += r.Secured
				d.Stats.BestRound = math.max(d.Stats.BestRound, r.Secured)
				if placed == 1 then
					d.Stats.Wins += 1
				end
				if r.Alive then
					d.Stats.Escapes += 1
				end
				if r.Eliminated then
					d.Stats.Eliminations += 1
				end
			end)
		end
		data = S.PlayerDataService.Get(player)
		local personal = {
			Rank = i,
			Total = #list,
			Secured = r.Secured,
			Survived = r.Alive,
			Coins = (loaded and meaningful) and coins or 0,
			XP = grantedXP,
			Meaningful = meaningful,
			DataLoaded = loaded,
			PersonalBest = data and data.Stats.BestRound or 0,
			NewBest = r.Secured > previousBest and r.Secured > 0,
			Level = data and data.Level or 1,
			LevelXP = data and data.XP or 0,
			XPNeeded = data and GameConfig.XPForLevel(data.Level) or 100,
		}
		Net.Remote("RoundResults"):FireClient(player, { Podium = podium, Rows = rows, Personal = personal, MapId = mapId })
		S.AnalyticsService.Custom(player, "RoundCompleted", r.Secured)
	end

	-- Players who weren't in the round still see the podium.
	for _, p in Players:GetPlayers() do
		if not S.RoundService.IsParticipant(p) then
			Net.Remote("RoundResults"):FireClient(p, { Podium = podium, Rows = rows, Personal = nil, MapId = mapId })
		end
	end

	local winner = list[1]
	if winner and winner.Secured > 0 and winner.Player.Parent then
		S.CosmeticService.PlayVictory(winner.Player)
	end
	S.LobbyService.RecordRound(rows)
end

return RewardService
