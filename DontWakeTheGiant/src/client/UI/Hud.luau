--!nonstrict
-- Lobby HUD + gameplay HUD: currency/level, menu buttons, alertness meter + noise feed,
-- round timer, health/stamina, inventory/secured, sabotage + mobile action buttons.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Format = require(ReplicatedStorage.Shared.Utilities.Format)
local Theme = require(script.Parent.Theme)
local Kit = require(script.Parent.Kit)
local ClientState = require(script.Parent.Parent.ClientState)

local C = Theme.Colors
local player = Players.LocalPlayer
local GameState = ClientState.GameState

local Hud = {}

type Deps = {
	OpenMenu: (name: string) -> (),
	Action: (name: string, down: boolean?) -> (),
	DeviceHint: (action: string) -> string,
}

local MONSTER_TEXT = {
	Sleeping = "Sleeping  z z z",
	Suspicious = "Stirring...",
	Disturbed = "About to wake!",
	WakingUp = "WAKING UP!",
	Awake = "AWAKE!",
	Searching = "Searching...",
	ReturningToSleep = "Going back to bed...",
	Sleepwalking = "Sleepwalking!",
}

local STATE_TEXT = {
	WaitingForPlayers = "Waiting for players",
	Intermission = "Next heist",
	MapVoting = "Map vote",
	LoadingMap = "Loading...",
	PreparingRound = "Get ready!",
	MonsterSleeping = "Heist",
	MonsterAlert = "Heist",
	MonsterAwake = "RUN!",
	FinalEscape = "FINAL ESCAPE",
	RoundResults = "Results",
	Cleanup = "...",
}

function Hud.Build(gui: ScreenGui, deps: Deps)
	local self = {}

	---------------------------------------------------------------- Top-left: coins + level
	local stats = Kit.Frame(gui, { Name = "Stats", Size = UDim2.fromOffset(250, 96), Position = UDim2.fromOffset(12, 58), BackgroundTransparency = 1 })
	local coinRow = Kit.Panel(stats, UDim2.fromOffset(230, 42), C.Dark)
	Kit.Icon(coinRow, "Coin", UDim2.fromOffset(46, 46), C.Gold, "$").Position = UDim2.fromOffset(-8, -3)
	local coinText = Kit.Label(coinRow, "0", UDim2.new(1, -54, 1, -8), { Position = UDim2.fromOffset(46, 4), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.Gold })
	local levelRow = Kit.Frame(stats, { Size = UDim2.fromOffset(230, 34), Position = UDim2.fromOffset(0, 50), BackgroundTransparency = 1 })
	local lvlBadge = Kit.Panel(levelRow, UDim2.fromOffset(64, 34), C.Purple)
	local lvlText = Kit.Label(lvlBadge, "Lv 1", UDim2.fromScale(1, 1))
	local xpFrame, setXP = Kit.Bar(levelRow, UDim2.fromOffset(156, 18), C.Teal)
	xpFrame.Position = UDim2.fromOffset(72, 8)
	local warnLabel = Kit.Label(stats, "", UDim2.fromOffset(300, 22), { Position = UDim2.fromOffset(0, 90), TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Visible = false })

	local function renderProfile()
		local prof = ClientState.Profile
		coinText.Text = Format.Number(prof.Coins or player:GetAttribute("Coins") or 0, true)
		lvlText.Text = "Lv " .. tostring(prof.Level or 1)
		setXP((prof.XP or 0) / math.max(1, prof.XPNeeded or 100))
		if prof.Loaded == false then
			warnLabel.Text = "Loading your save... progress paused"
			warnLabel.Visible = true
		elseif prof.Mock then
			warnLabel.Text = "Studio mock data (not saved)"
			warnLabel.Visible = true
		else
			warnLabel.Visible = false
		end
	end
	ClientState.ProfileChanged:Connect(renderProfile)
	renderProfile()

	---------------------------------------------------------------- Left: menu buttons (lobby)
	local menuCol = Kit.Frame(gui, { Name = "MenuButtons", Size = UDim2.fromOffset(120, 380), Position = UDim2.new(0, 12, 0.5, -150), BackgroundTransparency = 1 })
	Kit.List(menuCol, Enum.FillDirection.Vertical, 8, Enum.HorizontalAlignment.Left)
	local menus = {
		{ "Shop", "Upgrades", C.Teal },
		{ "Cosmetics", "Style", Color3.fromRGB(255, 120, 170) },
		{ "Premium", "Premium", C.Gold },
		{ "Daily", "Daily", C.Green },
		{ "Profile", "Profile", C.Purple },
		{ "Settings", "Settings", C.DarkSoft },
	}
	local dailyDot: Frame? = nil
	for i, m in menus do
		local b = Kit.Button(menuCol, m[2], UDim2.fromOffset(116, 48), m[3], function()
			deps.OpenMenu(m[1])
		end)
		b.LayoutOrder = i
		if m[1] == "Daily" then
			local dot = Kit.Frame(b, { Size = UDim2.fromOffset(16, 16), Position = UDim2.new(1, -6, 0, -6), BackgroundColor3 = C.Red, Visible = false })
			Kit.Corner(dot, UDim.new(1, 0))
			dailyDot = dot
		end
	end
	ClientState.ProfileChanged:Connect(function(prof)
		if dailyDot then
			dailyDot.Visible = prof.Daily ~= nil and prof.Daily.CanClaim == true
		end
	end)

	---------------------------------------------------------------- Top-right: round timer
	local timerPanel = Kit.Panel(gui, UDim2.fromOffset(190, 74), C.Dark)
	timerPanel.AnchorPoint = Vector2.new(1, 0)
	timerPanel.Position = UDim2.new(1, -12, 0, 58)
	local stateLabel = Kit.Label(timerPanel, "Waiting", UDim2.new(1, -12, 0, 24), { Position = UDim2.fromOffset(6, 4), TextColor3 = C.Teal })
	local timeLabel = Kit.Label(timerPanel, "0:00", UDim2.new(1, -12, 0, 30), { Position = UDim2.fromOffset(6, 26) })
	local aliveLabel = Kit.Label(timerPanel, "", UDim2.new(1, -12, 0, 16), { Position = UDim2.fromOffset(6, 55), TextColor3 = C.Muted, NoStroke = true })

	---------------------------------------------------------------- Top-centre: alertness
	local alertRoot = Kit.Frame(gui, { Name = "Alertness", Size = UDim2.new(0.42, 0, 0, 96), Position = UDim2.new(0.5, 0, 0, 52), AnchorPoint = Vector2.new(0.5, 0), BackgroundTransparency = 1, Visible = false })
	local alertCons = Instance.new("UISizeConstraint")
	alertCons.MaxSize = Vector2.new(520, 140)
	alertCons.MinSize = Vector2.new(240, 60)
	alertCons.Parent = alertRoot
	local eye = Kit.Icon(alertRoot, "Alert", UDim2.fromOffset(52, 52), C.Teal, "!")
	eye.Position = UDim2.fromOffset(-10, -6)
	eye.ZIndex = 3
	local alertBarFrame, setAlert = Kit.Bar(alertRoot, UDim2.new(1, -40, 0, 30), C.Green)
	alertBarFrame.Position = UDim2.fromOffset(34, 6)
	local alertPct = Kit.Label(alertBarFrame, "0%", UDim2.fromScale(1, 1), { ZIndex = 3 })
	local monsterLabel = Kit.Label(alertRoot, "Sleeping", UDim2.new(1, -40, 0, 22), { Position = UDim2.fromOffset(34, 38) })
	local trendLabel = Kit.Label(alertRoot, "", UDim2.fromOffset(40, 26), { Position = UDim2.new(1, -4, 0, 8), AnchorPoint = Vector2.new(1, 0), ZIndex = 4 })
	local feed = Kit.Frame(alertRoot, { Size = UDim2.new(1, -40, 0, 60), Position = UDim2.fromOffset(34, 62), BackgroundTransparency = 1 })
	Kit.List(feed, Enum.FillDirection.Vertical, 2)
	local feedCount = 0

	local awakeBanner = Kit.Label(gui, "THE GIANT IS AWAKE! RUN!", UDim2.new(0.6, 0, 0, 46), {
		Position = UDim2.new(0.5, 0, 0, 150),
		AnchorPoint = Vector2.new(0.5, 0),
		TextColor3 = C.Red,
		Visible = false,
	})

	local function alertColor(v: number): Color3
		if v >= 100 then
			return C.Red
		elseif v >= GameConfig.Alertness.DisturbedAt then
			return C.Orange
		elseif v >= GameConfig.Alertness.SuspiciousAt then
			return C.Gold
		end
		return C.Green
	end

	local function renderAlert()
		local v = GameState:GetAttribute("Alertness") or 0
		local ms = GameState:GetAttribute("MonsterState") or "Sleeping"
		local awake = ms == "WakingUp" or ms == "Awake" or ms == "Searching"
		local shown = awake and 100 or v
		setAlert(shown / 100, alertColor(shown))
		alertPct.Text = string.format("%d%%", math.floor(shown))
		monsterLabel.Text = "Grumble: " .. (MONSTER_TEXT[ms] or ms)
		monsterLabel.TextColor3 = awake and C.Red or C.Text
		local trend = GameState:GetAttribute("AlertTrend") or 0
		trendLabel.Text = (trend > 0 and "▲") or (trend < 0 and "▼") or ""
		trendLabel.TextColor3 = trend > 0 and C.Red or C.Green
		awakeBanner.Visible = awake and ClientState.IsActiveRound()
	end
	GameState:GetAttributeChangedSignal("Alertness"):Connect(renderAlert)
	GameState:GetAttributeChangedSignal("MonsterState"):Connect(renderAlert)
	GameState:GetAttributeChangedSignal("AlertTrend"):Connect(renderAlert)
	renderAlert()

	-- Pulse the awake banner.
	task.spawn(function()
		while gui.Parent do
			if awakeBanner.Visible then
				awakeBanner.TextTransparency = 0
				task.wait(0.35)
				awakeBanner.TextTransparency = 0.35
			end
			task.wait(0.35)
		end
	end)

	function self.PushNoise(text: string, amount: number)
		feedCount += 1
		local l = Kit.Label(feed, string.format("%s  <font color='#FF5252'>+%s</font>", text, tostring(amount)), UDim2.new(1, 0, 0, 18), { LayoutOrder = -feedCount, TextColor3 = C.Text })
		local items = {}
		for _, ch in feed:GetChildren() do
			if ch:IsA("TextLabel") then
				table.insert(items, ch)
			end
		end
		if #items > 3 then
			table.sort(items, function(a, b)
				return a.LayoutOrder > b.LayoutOrder
			end)
			items[1]:Destroy()
		end
		task.delay(4, function()
			if l.Parent then
				TweenService:Create(l, TweenInfo.new(0.5), { TextTransparency = 1 }):Play()
				task.wait(0.5)
				l:Destroy()
			end
		end)
	end

	---------------------------------------------------------------- Bottom-left: health + stamina
	local vitals = Kit.Frame(gui, { Name = "Vitals", Size = UDim2.fromOffset(260, 76), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 12, 1, -14), BackgroundTransparency = 1, Visible = false })
	Kit.Icon(vitals, "Heart", UDim2.fromOffset(34, 34), C.Red, "+")
	local hpFrame, setHP = Kit.Bar(vitals, UDim2.new(1, -44, 0, 26), C.Red)
	hpFrame.Position = UDim2.fromOffset(42, 4)
	local hpText = Kit.Label(hpFrame, "100", UDim2.fromScale(1, 1), { ZIndex = 3 })
	Kit.Icon(vitals, "Stamina", UDim2.fromOffset(30, 30), C.Green, ">").Position = UDim2.fromOffset(2, 42)
	local stFrame, setStamina = Kit.Bar(vitals, UDim2.new(1, -44, 0, 18), C.Green)
	stFrame.Position = UDim2.fromOffset(42, 48)
	local moveLabel = Kit.Label(vitals, "", UDim2.fromOffset(120, 18), { Position = UDim2.fromOffset(42, -20), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.Teal })

	local function renderStamina()
		local s = player:GetAttribute("Stamina") or 100
		local m = player:GetAttribute("MaxStamina") or 100
		setStamina(s / math.max(1, m))
		local mode = player:GetAttribute("MoveMode") or "Walk"
		moveLabel.Text = mode == "Sprint" and "SPRINTING (loud!)" or (mode == "Crouch" and "SNEAKING" or "")
		moveLabel.TextColor3 = mode == "Sprint" and C.Orange or C.Teal
	end
	player:GetAttributeChangedSignal("Stamina"):Connect(renderStamina)
	player:GetAttributeChangedSignal("MoveMode"):Connect(renderStamina)

	local healthConn: RBXScriptConnection? = nil
	local function bindHumanoid(char: Model)
		local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
		if not hum then
			return
		end
		if healthConn then
			healthConn:Disconnect()
		end
		local function upd()
			setHP(hum.Health / math.max(1, hum.MaxHealth))
			hpText.Text = tostring(math.max(0, math.floor(hum.Health)))
		end
		healthConn = hum.HealthChanged:Connect(upd)
		upd()
	end
	player.CharacterAdded:Connect(bindHumanoid)
	if player.Character then
		task.spawn(bindHumanoid, player.Character)
	end

	---------------------------------------------------------------- Bottom-centre: inventory
	local inv = Kit.Panel(gui, UDim2.fromOffset(380, 84), C.Dark)
	inv.Name = "Inventory"
	inv.AnchorPoint = Vector2.new(0.5, 1)
	inv.Position = UDim2.new(0.5, 0, 1, -12)
	inv.Visible = false
	Kit.Icon(inv, "Backpack", UDim2.fromOffset(52, 52), C.Purple, "B").Position = UDim2.fromOffset(-14, -18)
	local slots = Kit.Frame(inv, { Size = UDim2.new(1, -60, 0, 26), Position = UDim2.fromOffset(46, 8), BackgroundTransparency = 1 })
	Kit.List(slots, Enum.FillDirection.Horizontal, 3, Enum.HorizontalAlignment.Left)
	local carriedLabel = Kit.Label(inv, "", UDim2.new(0.5, -30, 0, 34), { Position = UDim2.fromOffset(46, 40), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.Gold })
	local securedLabel = Kit.Label(inv, "", UDim2.new(0.5, -10, 0, 34), { Position = UDim2.new(0.5, 10, 0, 40), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = C.Green })

	local function renderInventory()
		for _, ch in slots:GetChildren() do
			if ch:IsA("Frame") then
				ch:Destroy()
			end
		end
		local cap = player:GetAttribute("Capacity") or 5
		local used = 0
		local value = 0
		local idx = 0
		for _, it in ClientState.Inventory do
			value += it.Value
			for _ = 1, it.Weight do
				idx += 1
				local seg = Kit.Frame(slots, { Size = UDim2.new(1 / cap, -3, 1, 0), BackgroundColor3 = Theme.Rarity[it.Rarity] or C.Panel, LayoutOrder = idx })
				Kit.Corner(seg, UDim.new(0, 6))
			end
			used += it.Weight
		end
		for i = used + 1, cap do
			local seg = Kit.Frame(slots, { Size = UDim2.new(1 / cap, -3, 1, 0), BackgroundColor3 = C.DarkSoft, LayoutOrder = 100 + i })
			Kit.Corner(seg, UDim.new(0, 6))
		end
		carriedLabel.Text = string.format("Carrying %s  (%d/%d)", Format.Number(value), used, cap)
		securedLabel.Text = "Secured " .. Format.Number(player:GetAttribute("Secured") or 0)
	end
	ClientState.InventoryChanged:Connect(renderInventory)
	player:GetAttributeChangedSignal("Secured"):Connect(renderInventory)
	player:GetAttributeChangedSignal("Capacity"):Connect(renderInventory)
	renderInventory()

	---------------------------------------------------------------- Right: sabotage + mobile actions
	local right = Kit.Frame(gui, { Name = "Actions", Size = UDim2.fromOffset(110, 420), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -12, 1, -110), BackgroundTransparency = 1, Visible = false })
	Kit.List(right, Enum.FillDirection.Vertical, 8, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Bottom)
	local trapButtons: { [string]: TextButton } = {}
	local trapDefs = {
		{ "SqueakyToy", "Squeak", Color3.fromRGB(255, 140, 180) },
		{ "BananaPeel", "Banana", Color3.fromRGB(240, 200, 40) },
		{ "FakeTreasure", "Fake", C.Purple },
	}
	for i, t in trapDefs do
		local b = Kit.Button(right, t[2], UDim2.fromOffset(104, 46), t[3], function()
			deps.Action("Trap_" .. t[1])
		end)
		b.LayoutOrder = i
		trapButtons[t[1]] = b
	end
	local mobileButtons: { TextButton } = {}
	local function mobile(name: string, text: string, color: Color3, order: number)
		local b = Kit.Button(right, text, UDim2.fromOffset(104, 54), color, function()
			deps.Action(name)
		end)
		b.LayoutOrder = order
		table.insert(mobileButtons, b)
		return b
	end
	local sprintBtn = mobile("ToggleSprint", "Sprint", C.Orange, 10)
	local crouchBtn = mobile("ToggleCrouch", "Crouch", C.Teal, 11)
	mobile("Drop", "Drop", C.Red, 12)
	local unhideBtn = Kit.Button(gui, "Leave hiding", UDim2.fromOffset(200, 54), C.Green, function()
		deps.Action("ExitHide")
	end)
	unhideBtn.AnchorPoint = Vector2.new(0.5, 1)
	unhideBtn.Position = UDim2.new(0.5, 0, 1, -110)
	unhideBtn.Visible = false

	local function renderTraps()
		for kind, b in trapButtons do
			local n = player:GetAttribute("Charges_" .. kind) or 0
			local def = (GameConfig.Sabotage.Traps :: any)[kind]
			b.Text = string.format("%s x%d  %s", def and def.DisplayName:match("^%S+") or kind, n, deps.DeviceHint("Trap_" .. kind))
			Kit.SetButtonEnabled(b, n > 0)
		end
		local mode = player:GetAttribute("MoveMode")
		sprintBtn.Text = mode == "Sprint" and "Sprint ON" or "Sprint"
		crouchBtn.Text = mode == "Crouch" and "Crouch ON" or "Crouch"
	end
	for _, t in trapDefs do
		player:GetAttributeChangedSignal("Charges_" .. t[1]):Connect(renderTraps)
	end
	player:GetAttributeChangedSignal("MoveMode"):Connect(renderTraps)

	---------------------------------------------------------------- Visibility by state
	local function renderVisibility()
		local playing = ClientState.IsPlaying() and ClientState.IsActiveRound()
		local roundOn = ClientState.IsActiveRound() or ClientState.RoundState() == "PreparingRound"
		local inRound = ClientState.IsPlaying() and roundOn
		alertRoot.Visible = roundOn
		vitals.Visible = inRound
		inv.Visible = inRound
		right.Visible = playing
		menuCol.Visible = not inRound
			local touch = UserInputService.TouchEnabled
		-- Keep vitals clear of the mobile thumbstick (bottom-left) on touch devices.
		if touch then
			vitals.AnchorPoint = Vector2.new(0, 0)
			vitals.Position = UDim2.new(0, 12, 0, 170)
		else
			vitals.AnchorPoint = Vector2.new(0, 1)
			vitals.Position = UDim2.new(0, 12, 1, -14)
		end
		for _, b in mobileButtons do
			b.Visible = touch
		end
		for _, b in trapButtons do
			b.Visible = GameConfig.Features.Sabotage
		end
		unhideBtn.Visible = player:GetAttribute("Hidden") == true
		renderTraps()
	end
	for _, attr in { "Participant", "Eliminated", "Hidden" } do
		player:GetAttributeChangedSignal(attr):Connect(renderVisibility)
	end
	GameState:GetAttributeChangedSignal("RoundState"):Connect(renderVisibility)
	UserInputService.LastInputTypeChanged:Connect(renderVisibility)
	renderVisibility()

	local function renderTimer()
		local st = ClientState.RoundState()
		stateLabel.Text = STATE_TEXT[st] or st
		stateLabel.TextColor3 = (st == "MonsterAwake" or st == "FinalEscape") and C.Red or C.Teal
		timeLabel.Text = Format.Time(GameState:GetAttribute("TimeLeft") or 0)
		local alive = GameState:GetAttribute("PlayersAlive") or 0
		aliveLabel.Text = ClientState.IsActiveRound() and string.format("%d thieves left", alive) or ""
	end
	GameState:GetAttributeChangedSignal("TimeLeft"):Connect(renderTimer)
	GameState:GetAttributeChangedSignal("RoundState"):Connect(renderTimer)
	GameState:GetAttributeChangedSignal("PlayersAlive"):Connect(renderTimer)
	renderTimer()

	self.Refresh = function()
		renderVisibility()
		renderInventory()
		renderStamina()
	end
	return self
end

return Hud
