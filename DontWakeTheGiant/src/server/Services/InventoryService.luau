--!nonstrict
-- Per-round carried loot. Capacity comes from the Backpack upgrade. All mutations are
-- server-side and each item has a unique id, so duplication via repeated requests is impossible.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UpgradeConfig = require(ReplicatedStorage.Shared.Config.UpgradeConfig)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Net = require(script.Parent.Parent.Util.Net)

export type CarriedItem = {
	Uid: string,
	ItemId: string,
	DisplayName: string,
	Rarity: string,
	Value: number,
	Weight: number,
}

local InventoryService = {}
local S: any

local carried: { [Player]: { CarriedItem } } = {}

function InventoryService.Init(services)
	S = services
end

function InventoryService.Capacity(player: Player): number
	return UpgradeConfig.Capacity(S.UpgradeService.GetLevel(player, "Backpack"))
end

function InventoryService.Get(player: Player): { CarriedItem }
	return carried[player] or {}
end

function InventoryService.GetWeight(player: Player): number
	local w = 0
	for _, it in InventoryService.Get(player) do
		w += it.Weight
	end
	return w
end

function InventoryService.GetValue(player: Player): number
	local v = 0
	for _, it in InventoryService.Get(player) do
		v += it.Value
	end
	return v
end

function InventoryService.CanFit(player: Player, weight: number): boolean
	return InventoryService.GetWeight(player) + weight <= InventoryService.Capacity(player)
end

local function sync(player: Player)
	if not player.Parent then
		return
	end
	player:SetAttribute(Constants.Attr.Carried, InventoryService.GetWeight(player))
	player:SetAttribute(Constants.Attr.CarriedValue, InventoryService.GetValue(player))
	player:SetAttribute(Constants.Attr.Capacity, InventoryService.Capacity(player))
	Net.Remote("InventoryUpdated"):FireClient(player, InventoryService.Get(player))
	S.MovementService.RefreshStats(player)
end

function InventoryService.RefreshCapacity(player: Player)
	sync(player)
end

function InventoryService.Add(player: Player, item: CarriedItem): boolean
	if not InventoryService.CanFit(player, item.Weight) then
		return false
	end
	carried[player] = carried[player] or {}
	table.insert(carried[player], item)
	sync(player)
	return true
end

function InventoryService.RemoveLast(player: Player): CarriedItem?
	local list = carried[player]
	if not list or #list == 0 then
		return nil
	end
	local item = table.remove(list)
	sync(player)
	return item
end

-- Removes and returns everything (used by extraction).
function InventoryService.TakeAll(player: Player): { CarriedItem }
	local list = carried[player] or {}
	carried[player] = {}
	sync(player)
	return list
end

function InventoryService.Clear(player: Player)
	carried[player] = {}
	sync(player)
end

function InventoryService.Reset(player: Player)
	InventoryService.Clear(player)
end

function InventoryService.Start()
	Players.PlayerRemoving:Connect(function(p)
		carried[p] = nil
	end)
end

return InventoryService
