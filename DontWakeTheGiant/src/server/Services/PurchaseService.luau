--!nonstrict
-- Game passes + developer products via MarketplaceService.
--  * Rewards are granted ONLY from server callbacks (ProcessReceipt / ownership checks),
--    never from client messages.
--  * ProcessReceipt is idempotent: each PurchaseId is recorded in the player's profile and
--    PurchaseGranted is returned only after the profile containing it has been saved.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ProductConfig = require(ReplicatedStorage.Shared.Config.ProductConfig)
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Net = require(script.Parent.Parent.Util.Net)

local PurchaseService = {}
local S: any

local passCache: { [Player]: { [string]: boolean } } = {}

function PurchaseService.Init(services)
	S = services
end

function PurchaseService.HasPass(player: Player, key: string): boolean
	local cache = passCache[player]
	return cache ~= nil and cache[key] == true
end

function PurchaseService.GetPassSnapshot(player: Player): { [string]: boolean }
	local out = {}
	for key in ProductConfig.GamePasses do
		out[key] = PurchaseService.HasPass(player, key)
	end
	return out
end

local function grantPassPerks(player: Player, key: string)
	local pass = ProductConfig.GamePasses[key]
	if not pass then
		return
	end
	for _, cosmeticId in pass.Grants do
		S.CosmeticService.Grant(player, cosmeticId)
	end
	S.CosmeticService.Apply(player)
	S.ProgressionService.Sync(player)
end

local function refreshPasses(player: Player)
	local cache = passCache[player] or {}
	passCache[player] = cache
	for key, pass in ProductConfig.GamePasses do
		if pass.Id ~= 0 and not cache[key] then
			local ok, owns = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.Id)
			end)
			if ok and owns then
				cache[key] = true
			end
		end
	end
end

local function hasReceipt(data: any, purchaseId: string): boolean
	for _, id in data.Receipts do
		if id == purchaseId then
			return true
		end
	end
	return false
end

-- Applies a product's reward to the profile (in memory). Returns false if it can't.
local function applyProduct(player: Player, key: string, product: any): boolean
	if product.Kind == "Coins" then
		if not GameConfig.Features.CoinPacks then
			-- Still honour a purchase that somehow went through (never take Robux for nothing).
			warn("[DWTG] coin pack purchased while CoinPacks feature is off; granting anyway")
		end
		return S.PlayerDataService.Update(player, function(d)
			d.Coins += product.Amount
		end)
	elseif product.Kind == "XPBoost" then
		return S.PlayerDataService.Update(player, function(d)
			local base = math.max(d.XPBoostUntil, os.time())
			d.XPBoostUntil = base + product.Minutes * 60
		end)
	elseif product.Kind == "Cosmetics" then
		local data = S.PlayerDataService.Get(player)
		if not data then
			return false
		end
		local anyNew = false
		for _, id in product.Grants do
			if not data.OwnedCosmetics[id] then
				anyNew = true
			end
		end
		return S.PlayerDataService.Update(player, function(d)
			for _, id in product.Grants do
				d.OwnedCosmetics[id] = true
			end
			if not anyNew then
				d.Coins += product.FallbackCoins or 0
			end
		end)
	elseif product.Kind == "Celebration" then
		-- Purely cosmetic, server-wide; nothing persistent to store besides the receipt.
		Net.Effect(nil, "Celebration", { Name = player.DisplayName })
		Net.NotifyAll(player.DisplayName .. " started a party! Thanks for supporting the game!", "reward")
		return true
	end
	warn("[DWTG] unknown product kind", key)
	return false
end

local function processReceipt(receiptInfo: any): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local data = S.PlayerDataService.Get(player)
	if not data or (S.PlayerDataService.IsMock(player) and not game:GetService("RunService"):IsStudio()) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local purchaseId = tostring(receiptInfo.PurchaseId)
	if hasReceipt(data, purchaseId) then
		-- Already granted earlier (possibly in memory, not yet saved): make sure it's saved.
		if S.PlayerDataService.SaveNow(player) then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local key, product = ProductConfig.FindDevProduct(receiptInfo.ProductId)
	if not key or not product then
		warn("[DWTG] receipt for unknown product", receiptInfo.ProductId)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if not applyProduct(player, key, product) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	S.PlayerDataService.Update(player, function(d)
		table.insert(d.Receipts, purchaseId)
		while #d.Receipts > GameConfig.Data.MaxProcessedReceipts do
			table.remove(d.Receipts, 1)
		end
	end)
	S.AnalyticsService.Custom(player, "DevProduct_" .. key, product.Price)
	S.ProgressionService.Sync(player)
	Net.Notify(player, "Purchase complete: " .. product.DisplayName, "reward")
	if S.PlayerDataService.SaveNow(player) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	-- Grant + receipt are in memory; Roblox will retry and the receipt check above
	-- prevents a double grant. Autosave/leave-save will persist it.
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

function PurchaseService.Start()
	MarketplaceService.ProcessReceipt = processReceipt

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if not purchased then
			return
		end
		local key = ProductConfig.FindGamePass(passId)
		if not key then
			return
		end
		-- Verify with Roblox rather than trusting the event alone.
		local ok, owns = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
		end)
		if ok and owns then
			passCache[player] = passCache[player] or {}
			passCache[player][key] = true
			grantPassPerks(player, key)
			S.AnalyticsService.Custom(player, "GamePass_" .. key, 1)
			Net.Notify(player, "Thanks! " .. ProductConfig.GamePasses[key].DisplayName .. " unlocked!", "reward")
		end
	end)

	local function onJoin(player: Player)
		passCache[player] = {}
		task.spawn(function()
			refreshPasses(player)
			local cache = passCache[player]
			if cache then
				for key, owned in cache do
					if owned then
						grantPassPerks(player, key)
					end
				end
			end
		end)
	end
	Players.PlayerAdded:Connect(onJoin)
	for _, p in Players:GetPlayers() do
		onJoin(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		passCache[p] = nil
	end)
	S.PlayerDataService.ProfileLoaded:Connect(function(player)
		local cache = passCache[player]
		if cache then
			for key, owned in cache do
				if owned then
					grantPassPerks(player, key)
				end
			end
		end
	end)

	-- Client asks which products are configured (IDs are public anyway).
	Net.Handle("GetStore", function()
		local passes, products = {}, {}
		for key, p in ProductConfig.GamePasses do
			if p.Id ~= 0 then
				passes[key] = { Id = p.Id, Name = p.DisplayName, Price = p.Price, Description = p.Description }
			end
		end
		for key, p in ProductConfig.DevProducts do
			if p.Id ~= 0 and (p.Kind ~= "Coins" or GameConfig.Features.CoinPacks) then
				products[key] = { Id = p.Id, Name = p.DisplayName, Price = p.Price, Kind = p.Kind }
			end
		end
		return { ok = true, passes = passes, products = products, enabled = GameConfig.Features.Monetization }
	end)
end

return PurchaseService
