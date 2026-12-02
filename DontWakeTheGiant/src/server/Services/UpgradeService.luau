--!nonstrict
-- Coin upgrades (backpack capacity, stealth, stamina). Fully server-validated.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UpgradeConfig = require(ReplicatedStorage.Shared.Config.UpgradeConfig)
local Net = require(script.Parent.Parent.Util.Net)

local UpgradeService = {}
local S: any

function UpgradeService.Init(services)
	S = services
end

function UpgradeService.GetLevel(player: Player, id: string): number
	local data = S.PlayerDataService.Get(player)
	return data and data.Upgrades[id] or 0
end

function UpgradeService.Buy(player: Player, id: any): any
	if typeof(id) ~= "string" or not UpgradeConfig.Upgrades[id] then
		Net.LogSuspicious(player, "bad upgrade id")
		return { ok = false, err = "Unknown upgrade" }
	end
	local data = S.PlayerDataService.Get(player)
	if not data then
		return { ok = false, err = "Your data is still loading" }
	end
	local level = data.Upgrades[id] or 0
	local cost = UpgradeConfig.GetCost(id, level)
	if not cost then
		return { ok = false, err = "Already maxed!" }
	end
	if not S.ProgressionService.SpendCoins(player, cost, "Upgrade_" .. id) then
		return { ok = false, err = "Not enough coins" }
	end
	S.PlayerDataService.Update(player, function(d)
		d.Upgrades[id] = level + 1
	end)
	S.MovementService.RefreshStats(player)
	S.InventoryService.RefreshCapacity(player)
	S.AnalyticsService.Custom(player, "UpgradePurchased_" .. id, level + 1)
	S.ProgressionService.Sync(player)
	return { ok = true, level = level + 1 }
end

function UpgradeService.Start()
	Net.Handle("BuyUpgrade", function(player, args)
		return UpgradeService.Buy(player, type(args) == "table" and args.Id or nil)
	end)
end

return UpgradeService
