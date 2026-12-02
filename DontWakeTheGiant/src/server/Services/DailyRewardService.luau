--!nonstrict
-- 7-day daily reward cycle using SERVER time (os.time on the server, UTC days).
-- Missing a day only restarts the streak at day 1; nothing already earned is lost.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local CosmeticConfig = require(ReplicatedStorage.Shared.Config.CosmeticConfig)
local Net = require(script.Parent.Parent.Util.Net)

local DailyRewardService = {}
local S: any

local function today(): number
	return os.time() // 86400
end

function DailyRewardService.Init(services)
	S = services
end

-- Which cycle day (1..7) the next claim will be.
local function nextDay(daily: any): number
	local gap = today() - (daily.LastClaimDay or 0)
	if daily.LastClaimDay == 0 or gap > 1 + GameConfig.Daily.StreakGraceDays then
		return 1
	end
	return (daily.Streak % 7) + 1
end

function DailyRewardService.GetState(player: Player): any
	local data = S.PlayerDataService.Get(player)
	if not data then
		return nil
	end
	local daily = data.Daily
	return {
		CanClaim = GameConfig.Features.DailyRewards and today() > daily.LastClaimDay,
		NextDay = nextDay(daily),
		Streak = daily.Streak,
		SecondsUntilNext = (daily.LastClaimDay + 1) * 86400 - os.time(),
		Rewards = GameConfig.Daily.Coins,
	}
end

function DailyRewardService.Claim(player: Player): any
	if not GameConfig.Features.DailyRewards then
		return { ok = false, err = "Daily rewards are disabled" }
	end
	local data = S.PlayerDataService.Get(player)
	if not data then
		return { ok = false, err = "Your data is still loading" }
	end
	if today() <= data.Daily.LastClaimDay then
		return { ok = false, err = "Come back tomorrow!" }
	end
	local day = nextDay(data.Daily)
	-- Commit the claim BEFORE granting so a double request cannot claim twice.
	S.PlayerDataService.Update(player, function(d)
		d.Daily.LastClaimDay = today()
		d.Daily.Streak = (day == 1) and 1 or d.Daily.Streak + 1
	end)
	local coins = GameConfig.Daily.Coins[day] or 50
	local granted = "coins"
	if day == 7 then
		local cosmeticId = GameConfig.Daily.Day7Cosmetic
		if CosmeticConfig.Get(cosmeticId) and not S.CosmeticService.Owns(player, cosmeticId) then
			S.CosmeticService.Grant(player, cosmeticId)
			granted = cosmeticId
			coins = math.floor(coins / 2)
		end
	end
	S.ProgressionService.AddCoins(player, coins, "DailyReward")
	S.AnalyticsService.Custom(player, "DailyClaim", day)
	Net.Effect(player, "Coins", { Amount = coins })
	S.ProgressionService.Sync(player)
	return { ok = true, day = day, coins = coins, granted = granted }
end

function DailyRewardService.Start()
	Net.Handle("ClaimDaily", function(player)
		return DailyRewardService.Claim(player)
	end)
end

return DailyRewardService
