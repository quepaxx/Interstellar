--!strict
-- Server entry point. Loads every service, injects the shared registry, then Init -> Start.
-- Order matters only for Start (data before gameplay); Init never yields.

local ServerScriptService = game:GetService("ServerScriptService")

local Services = script.Parent:WaitForChild("Services")
local Net = require(script.Parent.Util.Net)

local ORDER = {
	"AnalyticsService",
	"PlayerDataService",
	"PurchaseService",
	"ProgressionService",
	"UpgradeService",
	"CosmeticService",
	"DailyRewardService",
	"MapService",
	"LobbyService",
	"InventoryService",
	"MovementService",
	"AlertnessService",
	"HidingService",
	"LootService",
	"ExtractionService",
	"MonsterService",
	"SabotageService",
	"RandomEventService",
	"RewardService",
	"AdminService",
	"RoundService",
}

local registry: { [string]: any } = {}
for _, name in ORDER do
	local module = Services:FindFirstChild(name)
	assert(module, "missing service " .. name)
	registry[name] = require(module :: ModuleScript)
end
for _, name in ORDER do
	registry[name].Init(registry)
end
Net.StartRouter()
for _, name in ORDER do
	registry[name].Start()
end

print("[DWTG] Don't Wake the Giant server started", ServerScriptService.Name)
