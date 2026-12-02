--!nonstrict
-- Menu windows: Upgrades, Cosmetics (+loadouts), Premium (Robux), Daily rewards, Profile
-- (+Rebirth), Settings. Every button calls a real server action through ClientState.Request;
-- the UI never decides prices, ownership or balances.

local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local UpgradeConfig = require(ReplicatedStorage.Shared.Config.UpgradeConfig)
local CosmeticConfig = require(ReplicatedStorage.Shared.Config.CosmeticConfig)
local Format = require(ReplicatedStorage.Shared.Utilities.Format)
local Theme = require(script.Parent.Theme)
local Kit = require(script.Parent.Kit)
local ClientState = require(script.Parent.Parent.ClientState)

local C = Theme.Colors
local player = Players.LocalPlayer

local Menus = {}

type Window = { Root: Frame, Body: ScrollingFrame, Render: () -> () }

function Menus.Build(gui: ScreenGui, notify: (string, string?) -> (), onSettingsChanged: (any) -> ())
	local windows: { [string]: Window } = {}
	local openName: string? = nil
	local self = {}

	local function clear(body: Instance)
		for _, ch in body:GetChildren() do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end
	end

	local function result(res: any, okText: string?)
		if res.ok then
			if okText then
				notify(okText, "reward")
			end
		else
			notify(res.err or "Couldn't do that", "warn")
		end
	end

	local function grid(body: Instance, cell: UDim2)
		local g = Instance.new("UIGridLayout")
		g.CellSize = cell
		g.CellPadding = UDim2.fromOffset(10, 10)
		g.SortOrder = Enum.SortOrder.LayoutOrder
		g.HorizontalAlignment = Enum.HorizontalAlignment.Center
		g.Parent = body
		return g
	end

	function self.Close()
		if openName then
			windows[openName].Root.Visible = false
			openName = nil
			GuiService.SelectedObject = nil
		end
	end

	function self.IsOpen(): boolean
		return openName ~= nil
	end

	function self.Open(name: string)
		local w = windows[name]
		if not w then
			return
		end
		if openName and openName ~= name then
			windows[openName].Root.Visible = false
		end
		openName = name
		w.Render()
		w.Root.Visible = true
		-- Gamepad: focus the first selectable button.
		task.defer(function()
			for _, d in w.Root:GetDescendants() do
				if d:IsA("GuiButton") and d.Selectable and d.Visible and d.Name ~= "Close" then
					GuiService.SelectedObject = d
					break
				end
			end
		end)
	end

	local function window(name: string, title: string, accent: Color3, render: (body: ScrollingFrame) -> ())
		local root, body, close = Kit.Window(gui, title, accent, self.Close)
		close.Name = "Close"
		local w: Window = {
			Root = root,
			Body = body,
			Render = function()
				clear(body)
				render(body)
			end,
		}
		windows[name] = w
	end

	ClientState.ProfileChanged:Connect(function()
		if openName then
			windows[openName].Render()
		end
	end)

	---------------------------------------------------------------- Upgrades
	window("Shop", "UPGRADES", C.Teal, function(body)
		grid(body, UDim2.new(0.31, 0, 0, 250))
		local prof = ClientState.Profile
		for i, id in UpgradeConfig.Order do
			local up = UpgradeConfig.Upgrades[id]
			local level = prof.Upgrades and prof.Upgrades[id] or 0
			local card = Kit.Panel(body, UDim2.new(), C.Panel)
			card.LayoutOrder = i
			Kit.Icon(card, up.Icon, UDim2.fromOffset(70, 70), C.Teal, string.sub(up.DisplayName, 1, 1)).Position = UDim2.new(0.5, -35, 0, 8)
			Kit.Label(card, up.DisplayName, UDim2.new(1, -16, 0, 30), { Position = UDim2.fromOffset(8, 82), TextColor3 = C.Purple })
			Kit.Label(card, up.Description, UDim2.new(1, -16, 0, 40), { Position = UDim2.fromOffset(8, 112), TextColor3 = C.TextDark, NoStroke = true, Font = Theme.FontBody })
			Kit.Label(card, string.format("Level %d / %d", level, up.MaxLevel), UDim2.new(1, -16, 0, 24), { Position = UDim2.fromOffset(8, 154), TextColor3 = C.Teal })
			local cost = UpgradeConfig.GetCost(id, level)
			local text = cost and (Format.Number(cost) .. " coins") or "MAXED"
			local b = Kit.Button(card, text, UDim2.new(1, -20, 0, 48), cost and C.Green or C.Muted, function()
				if not cost then
					return
				end
				result(ClientState.Request("BuyUpgrade", { Id = id }), up.DisplayName .. " upgraded!")
			end)
			b.Position = UDim2.new(0, 10, 1, -58)
			Kit.SetButtonEnabled(b, cost ~= nil and (prof.Coins or 0) >= cost, C.Green)
		end
	end)

	---------------------------------------------------------------- Cosmetics
	local cosmeticTab = "Backpack"
	local function sourceText(item: any): string
		if item.Source == "VIP" then
			return "VIP pass"
		elseif item.Source == "Bundle" then
			return "Premium bundle"
		elseif item.Source == "Level" then
			return "Reach Lv " .. tostring(item.Level)
		elseif item.Source == "Daily" then
			return "Daily day 7"
		elseif item.Source == "Rebirth" then
			return "Rebirth reward"
		elseif item.Source == "Product" then
			return "Effect bundle"
		end
		return "Locked"
	end
	local function owns(prof: any, item: any): boolean
		if item.Source == "Default" then
			return true
		end
		if item.Source == "VIP" and prof.Passes and prof.Passes.VIP then
			return true
		end
		if item.Source == "Bundle" and prof.Passes and prof.Passes.PremiumBundle then
			return true
		end
		return prof.Owned ~= nil and prof.Owned[item.Id] == true
	end
	window("Cosmetics", "COSMETICS", Color3.fromRGB(255, 120, 170), function(body)
		Kit.List(body, Enum.FillDirection.Vertical, 10)
		local prof = ClientState.Profile
		local tabs = Kit.Frame(body, { Size = UDim2.new(1, 0, 0, 46), BackgroundTransparency = 1, LayoutOrder = 1 })
		Kit.List(tabs, Enum.FillDirection.Horizontal, 8)
		for _, cat in CosmeticConfig.Categories do
			Kit.Button(tabs, cat, UDim2.fromOffset(130, 42), cat == cosmeticTab and C.Purple or C.DarkSoft, function()
				cosmeticTab = cat
				windows.Cosmetics.Render()
			end)
		end
		local area = Kit.Frame(body, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 2 })
		grid(area, UDim2.fromOffset(170, 150))
		for i, item in CosmeticConfig.Items do
			if item.Category ~= cosmeticTab then
				continue
			end
			local card = Kit.Panel(area, UDim2.new(), C.Panel)
			card.LayoutOrder = i
			local swatch = Kit.Frame(card, { Size = UDim2.fromOffset(46, 46), Position = UDim2.new(0.5, -23, 0, 8), BackgroundColor3 = item.Color or C.Muted })
			Kit.Corner(swatch, UDim.new(1, 0))
			Kit.Stroke(swatch, item.Color2 or C.Dark, 4)
			Kit.Label(card, item.DisplayName, UDim2.new(1, -10, 0, 26), { Position = UDim2.fromOffset(5, 58), TextColor3 = C.TextDark, NoStroke = true })
			local equipped = prof.Equipped and prof.Equipped[item.Category] == item.Id
			local owned = owns(prof, item)
			local b: TextButton
			if equipped then
				b = Kit.Button(card, "Equipped", UDim2.new(1, -16, 0, 40), C.Muted, nil)
			elseif owned then
				b = Kit.Button(card, "Equip", UDim2.new(1, -16, 0, 40), C.Teal, function()
					result(ClientState.Request("EquipCosmetic", { Id = item.Id }))
				end)
			elseif item.Source == "Coins" and item.Price then
				b = Kit.Button(card, Format.Number(item.Price) .. " coins", UDim2.new(1, -16, 0, 40), C.Green, function()
					result(ClientState.Request("BuyCosmetic", { Id = item.Id }), "Unlocked " .. item.DisplayName .. "!")
				end)
				Kit.SetButtonEnabled(b, (prof.Coins or 0) >= item.Price, C.Green)
			else
				b = Kit.Button(card, sourceText(item), UDim2.new(1, -16, 0, 40), C.Muted, nil)
			end
			b.Position = UDim2.new(0, 8, 1, -48)
		end
		-- Loadouts
		local maxL = prof.MaxLoadouts or 1
		local lrow = Kit.Frame(body, { Size = UDim2.new(1, 0, 0, 96), BackgroundTransparency = 1, LayoutOrder = 3 })
		Kit.Label(lrow, "Loadouts", UDim2.new(1, 0, 0, 28), { TextColor3 = C.Purple })
		local slots = Kit.Frame(lrow, { Size = UDim2.new(1, 0, 0, 60), Position = UDim2.fromOffset(0, 32), BackgroundTransparency = 1 })
		Kit.List(slots, Enum.FillDirection.Horizontal, 8)
		for slot = 1, 4 do
			local unlocked = slot <= maxL
			local has = prof.Loadouts and prof.Loadouts[slot] ~= nil
			local cell = Kit.Frame(slots, { Size = UDim2.fromOffset(150, 58), BackgroundTransparency = 1 })
			if unlocked then
				Kit.Button(cell, "Save " .. slot, UDim2.fromOffset(72, 54), C.Purple, function()
					result(ClientState.Request("SaveLoadout", { Slot = slot }), "Loadout saved")
				end)
				local lb = Kit.Button(cell, "Load", UDim2.fromOffset(72, 54), C.Teal, function()
					result(ClientState.Request("LoadLoadout", { Slot = slot }))
				end)
				lb.Position = UDim2.fromOffset(78, 0)
				Kit.SetButtonEnabled(lb, has, C.Teal)
			else
				Kit.Button(cell, "Locked", UDim2.fromOffset(150, 54), C.Muted, function()
					self.Open("Premium")
				end)
			end
		end
	end)

	---------------------------------------------------------------- Premium (Robux)
	window("Premium", "PREMIUM SHOP", C.Gold, function(body)
		Kit.List(body, Enum.FillDirection.Vertical, 10)
		local store = ClientState.Store
		if not store then
			Kit.Label(body, "Loading...", UDim2.new(1, 0, 0, 40), { TextColor3 = C.TextDark, NoStroke = true })
			task.spawn(function()
				ClientState.Store = ClientState.Request("GetStore")
				if openName == "Premium" then
					windows.Premium.Render()
				end
			end)
			return
		end
		local any = false
		local prof = ClientState.Profile
		local function card(title: string, desc: string, price: number, owned: boolean, buy: () -> (), order: number)
			any = true
			local c = Kit.Panel(body, UDim2.new(1, -10, 0, 96), C.Panel)
			c.LayoutOrder = order
			Kit.Icon(c, "VIP", UDim2.fromOffset(70, 70), C.Gold, "*").Position = UDim2.fromOffset(12, 13)
			Kit.Label(c, title, UDim2.new(0.55, 0, 0, 34), { Position = UDim2.fromOffset(94, 8), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.Purple })
			Kit.Label(c, desc, UDim2.new(0.55, 0, 0, 42), { Position = UDim2.fromOffset(94, 44), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.TextDark, NoStroke = true, Font = Theme.FontBody })
			local b = Kit.Button(c, owned and "Owned" or ("R$ " .. tostring(price)), UDim2.fromOffset(150, 56), owned and C.Muted or C.Green, function()
				if not owned then
					buy()
				end
			end)
			b.AnchorPoint = Vector2.new(1, 0.5)
			b.Position = UDim2.new(1, -14, 0.5, 0)
		end
		if store.ok and store.enabled then
			local order = 0
			for key, p in store.passes or {} do
				order += 1
				local owned = prof.Passes and prof.Passes[key] == true
				card(p.Name, p.Description or "", p.Price, owned, function()
					MarketplaceService:PromptGamePassPurchase(player, p.Id)
				end, order)
			end
			for _, p in store.products or {} do
				order += 1
				card(p.Name, p.Kind == "Coins" and "Coins for upgrades and style" or "One-time boost", p.Price, false, function()
					MarketplaceService:PromptProductPurchase(player, p.Id)
				end, 100 + order)
			end
		end
		if not any then
			Kit.Label(body, "Premium items are coming soon!", UDim2.new(1, 0, 0, 44), { TextColor3 = C.TextDark, NoStroke = true })
			Kit.Label(body, "Everything that affects gameplay can be earned for free.", UDim2.new(1, 0, 0, 30), { TextColor3 = C.Muted, NoStroke = true, Font = Theme.FontBody })
		end
	end)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function()
		ClientState.Store = nil
	end)

	---------------------------------------------------------------- Daily rewards
	window("Daily", "DAILY GIFTS", C.Green, function(body)
		local prof = ClientState.Profile
		local daily = prof.Daily
		Kit.List(body, Enum.FillDirection.Vertical, 12)
		if not daily then
			Kit.Label(body, "Loading your save...", UDim2.new(1, 0, 0, 40), { TextColor3 = C.TextDark, NoStroke = true })
			return
		end
		local row = Kit.Frame(body, { Size = UDim2.new(1, 0, 0, 130), BackgroundTransparency = 1, LayoutOrder = 1 })
		grid(row, UDim2.fromOffset(100, 120))
		for day = 1, 7 do
			local isNext = day == daily.NextDay
			local claimedThisCycle = day < daily.NextDay
			local tile = Kit.Panel(row, UDim2.new(), isNext and C.Gold or (claimedThisCycle and C.Muted or C.Panel))
			tile.LayoutOrder = day
			Kit.Label(tile, "Day " .. day, UDim2.new(1, -8, 0, 30), { Position = UDim2.fromOffset(4, 6), TextColor3 = C.Purple })
			Kit.Icon(tile, day == 7 and "Gift" or "Coin", UDim2.fromOffset(40, 40), C.Gold, day == 7 and "?" or "$").Position = UDim2.new(0.5, -20, 0, 38)
			Kit.Label(tile, Format.Number(daily.Rewards[day] or 0), UDim2.new(1, -8, 0, 26), { Position = UDim2.fromOffset(4, 84), TextColor3 = C.Gold })
		end
		local claim = Kit.Button(body, daily.CanClaim and ("Claim Day " .. daily.NextDay) or "Come back tomorrow!", UDim2.fromOffset(300, 60), daily.CanClaim and C.Green or C.Muted, function()
			if daily.CanClaim then
				local res = ClientState.Request("ClaimDaily")
				if res.ok then
					local extra = res.granted ~= "coins" and " + a new backpack!" or ""
					notify(string.format("+%d coins%s", res.coins, extra), "reward")
				else
					notify(res.err or "Not yet!", "warn")
				end
			end
		end)
		claim.LayoutOrder = 2
		Kit.Label(body, "Missing a day restarts the streak at Day 1 - you never lose what you earned.", UDim2.new(1, 0, 0, 26), { LayoutOrder = 3, TextColor3 = C.Muted, NoStroke = true, Font = Theme.FontBody })
	end)

	---------------------------------------------------------------- Profile + rebirth
	local confirmRebirth = false
	window("Profile", "PROFILE", C.Purple, function(body)
		local prof = ClientState.Profile
		Kit.List(body, Enum.FillDirection.Vertical, 8)
		local s = prof.Stats or {}
		local lines = {
			string.format("Level %d   (%s / %s XP)", prof.Level or 1, Format.Number(prof.XP or 0), Format.Number(prof.XPNeeded or 100)),
			"Coins: " .. Format.Number(prof.Coins or 0),
			"Heists played: " .. Format.Number(s.RoundsPlayed or 0),
			"Heists won: " .. Format.Number(s.Wins or 0),
			"Escapes: " .. Format.Number(s.Escapes or 0),
			"Total loot secured: " .. Format.Number(s.LootExtracted or 0),
			"Best heist: " .. Format.Number(s.BestRound or 0),
			"Rebirths: " .. tostring(prof.Rebirths or 0),
		}
		if prof.XPBoostUntil and prof.ServerTime and prof.XPBoostUntil > prof.ServerTime then
			table.insert(lines, string.format("XP boost: %d min left", math.ceil((prof.XPBoostUntil - prof.ServerTime) / 60)))
		end
		for i, line in lines do
			Kit.Label(body, line, UDim2.new(1, 0, 0, 30), { LayoutOrder = i, TextColor3 = C.TextDark, NoStroke = true })
		end
		if GameConfig.Features.Rebirth then
			local R = GameConfig.Rebirth
			local box = Kit.Panel(body, UDim2.new(1, -10, 0, 170), Color3.fromRGB(255, 236, 200))
			box.LayoutOrder = 50
			Kit.Label(box, "REBIRTH", UDim2.new(1, 0, 0, 34), { Position = UDim2.fromOffset(0, 6), TextColor3 = C.Orange })
			Kit.Label(box, string.format("Needs Lv %d + %s coins. RESETS coins, level and coin upgrades. KEEPS passes, cosmetics, stats. Reward: Reborn title + trail, +%d%% coins per rebirth (max %d%%).",
				R.RequiredLevel, Format.Number(R.RequiredCoins), R.CoinBonusPerRebirth * 100, R.MaxBonus * 100),
				UDim2.new(1, -20, 0, 64), { Position = UDim2.fromOffset(10, 40), TextColor3 = C.TextDark, NoStroke = true, Font = Theme.FontBody })
			local eligible = (prof.Level or 1) >= R.RequiredLevel and (prof.Coins or 0) >= R.RequiredCoins
			local b = Kit.Button(box, confirmRebirth and "Tap again to CONFIRM" or "Rebirth", UDim2.fromOffset(260, 50), confirmRebirth and C.Red or C.Orange, function()
				if not eligible then
					return
				end
				if not confirmRebirth then
					confirmRebirth = true
					windows.Profile.Render()
					task.delay(5, function()
						confirmRebirth = false
					end)
					return
				end
				confirmRebirth = false
				result(ClientState.Request("Rebirth"), "You have been reborn!")
			end)
			b.AnchorPoint = Vector2.new(0.5, 1)
			b.Position = UDim2.new(0.5, 0, 1, -10)
			Kit.SetButtonEnabled(b, eligible, confirmRebirth and C.Red or C.Orange)
		end
	end)

	---------------------------------------------------------------- Settings
	window("Settings", "SETTINGS", C.DarkSoft, function(body)
		local prof = ClientState.Profile
		local st = prof.Settings or { MusicVolume = 0.5, SfxVolume = 0.8, CameraShake = true }
		Kit.List(body, Enum.FillDirection.Vertical, 12)
		local function stepper(label: string, key: string, order: number)
			local row = Kit.Frame(body, { Size = UDim2.new(1, 0, 0, 56), BackgroundTransparency = 1, LayoutOrder = order })
			Kit.Label(row, string.format("%s: %d%%", label, math.floor((st[key] or 0) * 100 + 0.5)), UDim2.new(0.5, 0, 1, 0), { TextColor3 = C.TextDark, NoStroke = true, TextXAlignment = Enum.TextXAlignment.Left })
			local minus = Kit.Button(row, "-", UDim2.fromOffset(64, 50), C.Red, function()
				st[key] = math.clamp((st[key] or 0) - 0.1, 0, 1)
				onSettingsChanged(st)
				windows.Settings.Render()
			end)
			minus.Position = UDim2.new(0.55, 0, 0, 3)
			local plus = Kit.Button(row, "+", UDim2.fromOffset(64, 50), C.Green, function()
				st[key] = math.clamp((st[key] or 0) + 0.1, 0, 1)
				onSettingsChanged(st)
				windows.Settings.Render()
			end)
			plus.Position = UDim2.new(0.55, 74, 0, 3)
		end
		stepper("Music", "MusicVolume", 1)
		stepper("Sound effects", "SfxVolume", 2)
		local shake = Kit.Button(body, st.CameraShake and "Camera shake: ON" or "Camera shake: OFF", UDim2.fromOffset(320, 54), st.CameraShake and C.Teal or C.Muted, function()
			st.CameraShake = not st.CameraShake
			onSettingsChanged(st)
			windows.Settings.Render()
		end)
		shake.LayoutOrder = 3
		local tut = Kit.Button(body, "Replay tutorial tips", UDim2.fromOffset(320, 54), C.Purple, function()
			onSettingsChanged({ ReplayTutorial = true })
			notify("Tutorial tips will show next heist", "info")
		end)
		tut.LayoutOrder = 4
		Kit.Label(body, "Controls: WASD move - Shift sprint - C crouch - E interact - G drop - 1/2/3 sabotage - Space jump", UDim2.new(1, 0, 0, 44), { LayoutOrder = 5, TextColor3 = C.Muted, NoStroke = true, Font = Theme.FontBody })
		Kit.Label(body, "Gamepad: L3 sprint - B crouch - X interact - Y drop - D-pad sabotage", UDim2.new(1, 0, 0, 30), { LayoutOrder = 6, TextColor3 = C.Muted, NoStroke = true, Font = Theme.FontBody })
	end)

	return self
end

return Menus
