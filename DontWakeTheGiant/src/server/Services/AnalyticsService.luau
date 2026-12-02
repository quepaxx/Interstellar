--!nonstrict
-- Thin, failure-tolerant wrapper over Roblox AnalyticsService. Aggregate gameplay events
-- only; no personal data. Every call is pcall'd so analytics can never break gameplay.

local Analytics = game:GetService("AnalyticsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)

local AnalyticsService = {}

local function enabled(): boolean
	return GameConfig.Features.Analytics
end

function AnalyticsService.Init() end
function AnalyticsService.Start() end

-- Onboarding funnel (steps must be logged in order, once per player).
function AnalyticsService.Funnel(player: Player, step: number, name: string)
	if not enabled() then
		return
	end
	pcall(function()
		Analytics:LogOnboardingFunnelStepEvent(player, step, name)
	end)
end

function AnalyticsService.Economy(player: Player, flow: "Source" | "Sink", amount: number, endBalance: number, transaction: string)
	if not enabled() then
		return
	end
	pcall(function()
		local flowType = flow == "Source" and Enum.AnalyticsEconomyFlowType.Source or Enum.AnalyticsEconomyFlowType.Sink
		local tType = flow == "Source" and Enum.AnalyticsEconomyTransactionType.Gameplay.Name
			or Enum.AnalyticsEconomyTransactionType.Shop.Name
		Analytics:LogEconomyEvent(player, flowType, "Coins", amount, endBalance, tType, transaction)
	end)
end

function AnalyticsService.Custom(player: Player, eventName: string, value: number?)
	if not enabled() then
		return
	end
	pcall(function()
		Analytics:LogCustomEvent(player, eventName, value or 1)
	end)
end

return AnalyticsService
