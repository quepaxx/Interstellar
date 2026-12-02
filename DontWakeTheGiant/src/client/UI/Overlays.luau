--!nonstrict
-- Toasts, banners, round results, map voting, loading screen, tutorial hints, spectator bar.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Format = require(ReplicatedStorage.Shared.Utilities.Format)
local Theme = require(script.Parent.Theme)
local Kit = require(script.Parent.Kit)
local ClientState = require(script.Parent.Parent.ClientState)

local C = Theme.Colors
local player = Players.LocalPlayer
local GameState = ClientState.GameState

local Overlays = {}

local KIND_COLORS = {
	info = C.Teal,
	reward = C.Gold,
	warn = C.Orange,
	danger = C.Red,
}

function Overlays.Build(gui: ScreenGui)
	local self = {}

	---------------------------------------------------------------- Toasts
	local toastCol = Kit.Frame(gui, { Name = "Toasts", Size = UDim2.new(0.4, 0, 0, 260), Position = UDim2.new(0.5, 0, 0, 200), AnchorPoint = Vector2.new(0.5, 0), BackgroundTransparency = 1, ZIndex = 20 })
	Kit.List(toastCol, Enum.FillDirection.Vertical, 6)
	local toastN = 0
	function self.Toast(text: string, kind: string?)
		toastN += 1
		local panel = Kit.Panel(toastCol, UDim2.new(1, 0, 0, 40), C.Dark)
		panel.LayoutOrder = toastN
		panel.ZIndex = 20
		local stroke = panel:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = KIND_COLORS[kind or "info"] or C.Teal
		end
		Kit.Label(panel, text, UDim2.new(1, -16, 1, -8), { Position = UDim2.fromOffset(8, 4), ZIndex = 21, TextColor3 = KIND_COLORS[kind or "info"] or C.Text })
		local count = 0
		for _, ch in toastCol:GetChildren() do
			if ch:IsA("Frame") then
				count += 1
			end
		end
		if count > 4 then
			local oldest, order = nil, math.huge
			for _, ch in toastCol:GetChildren() do
				if ch:IsA("Frame") and ch.LayoutOrder < order then
					oldest, order = ch, ch.LayoutOrder
				end
			end
			if oldest then
				oldest:Destroy()
			end
		end
		task.delay(3.5, function()
			if panel.Parent then
				panel:Destroy()
			end
		end)
	end

	---------------------------------------------------------------- Banner (big centre text)
	local banner = Kit.Label(gui, "", UDim2.new(0.8, 0, 0, 80), { Position = UDim2.fromScale(0.5, 0.36), AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, ZIndex = 25, TextColor3 = C.Gold })
	local bannerScale = Instance.new("UIScale")
	bannerScale.Parent = banner
	local bannerToken = 0
	function self.Banner(text: string, color: Color3?, duration: number?)
		bannerToken += 1
		local token = bannerToken
		banner.Text = text
		banner.TextColor3 = color or C.Gold
		banner.Visible = true
		bannerScale.Scale = 0.4
		TweenService:Create(bannerScale, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		task.delay(duration or 2, function()
			if token == bannerToken then
				banner.Visible = false
			end
		end)
	end

	---------------------------------------------------------------- Results
	local results = Kit.Panel(gui, UDim2.fromScale(0.6, 0.7), C.Purple)
	results.Name = "Results"
	results.AnchorPoint = Vector2.new(0.5, 0.5)
	results.Position = UDim2.fromScale(0.5, 0.52)
	results.Visible = false
	results.ZIndex = 30
	local rCons = Instance.new("UISizeConstraint")
	rCons.MaxSize = Vector2.new(820, 600)
	rCons.MinSize = Vector2.new(300, 300)
	rCons.Parent = results
	Kit.Label(results, "HEIST RESULTS", UDim2.new(0.8, 0, 0, 56), { Position = UDim2.new(0.5, 0, 0, -28), AnchorPoint = Vector2.new(0.5, 0), TextColor3 = C.Gold, ZIndex = 31 })
	local podium = Kit.Frame(results, { Size = UDim2.new(1, -30, 0.42, 0), Position = UDim2.new(0, 15, 0, 36), BackgroundTransparency = 1, ZIndex = 31 })
	local personal = Kit.Frame(results, { Size = UDim2.new(1, -30, 0.36, 0), Position = UDim2.new(0, 15, 0.46, 20), BackgroundColor3 = Color3.fromRGB(235, 228, 255), ZIndex = 31 })
	Kit.Corner(personal)
	local continueBtn = Kit.Button(results, "Continue", UDim2.fromOffset(220, 54), C.Green, function()
		results.Visible = false
	end)
	continueBtn.AnchorPoint = Vector2.new(0.5, 1)
	continueBtn.Position = UDim2.new(0.5, 0, 1, -10)
	continueBtn.ZIndex = 32

	function self.ShowResults(data: any)
		for _, ch in podium:GetChildren() do
			ch:Destroy()
		end
		for _, ch in personal:GetChildren() do
			if not ch:IsA("UICorner") then
				ch:Destroy()
			end
		end
		Kit.List(podium, Enum.FillDirection.Horizontal, 12, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Bottom)
		local heights = { 1, 0.78, 0.6 }
		local colors = { C.Gold, Color3.fromRGB(200, 205, 220), Color3.fromRGB(205, 130, 70) }
		local order = { 2, 1, 3 }
		for _, place in order do
			local row = data.Podium and data.Podium[place]
			if row then
				local col = Kit.Frame(podium, { Size = UDim2.new(0.3, 0, heights[place], 0), BackgroundColor3 = colors[place], LayoutOrder = place == 1 and 2 or (place == 2 and 1 or 3), ZIndex = 31 })
				Kit.Corner(col)
				Kit.Stroke(col, C.Dark, 3)
				Kit.Label(col, "#" .. place, UDim2.new(1, 0, 0.3, 0), { ZIndex = 32 })
				Kit.Label(col, row.Name, UDim2.new(1, -8, 0.25, 0), { Position = UDim2.new(0, 4, 0.32, 0), ZIndex = 32 })
				Kit.Label(col, Format.Number(row.Secured), UDim2.new(1, -8, 0.25, 0), { Position = UDim2.new(0, 4, 0.6, 0), TextColor3 = C.Dark, NoStroke = true, ZIndex = 32 })
			end
		end
		if not data.Podium or #data.Podium == 0 then
			Kit.Label(podium, "Nobody escaped with loot this time!", UDim2.new(1, 0, 0.4, 0), { ZIndex = 32 })
		end
		local p = data.Personal
		Kit.List(personal, Enum.FillDirection.Vertical, 2)
		Kit.Padding(personal, 8)
		local function line(text: string, color: Color3?)
			Kit.Label(personal, text, UDim2.new(1, 0, 0.18, 0), { TextColor3 = color or C.TextDark, NoStroke = true, ZIndex = 32 })
		end
		if p then
			line(string.format("You placed #%d of %d  -  secured %s%s", p.Rank, p.Total, Format.Number(p.Secured), p.NewBest and "  (NEW BEST!)" or ""), C.Purple)
			line(p.Survived and "You escaped alive! +survival bonus" or "You got squashed - unsecured loot was lost", p.Survived and C.GreenDark or C.RedDark)
			if p.DataLoaded and p.Meaningful then
				line(string.format("+%s coins    +%s XP", Format.Number(p.Coins), Format.Number(p.XP)), C.GoldDark)
			elseif not p.DataLoaded then
				line("Rewards paused: your save is still loading", C.Orange)
			else
				line("No rewards: you didn't take part in the heist", C.Muted)
			end
			line(string.format("Level %d  (%s / %s XP)   Personal best: %s", p.Level, Format.Number(p.LevelXP), Format.Number(p.XPNeeded), Format.Number(p.PersonalBest)))
		else
			line("You watched this heist. Join the next one!", C.Purple)
		end
		results.Visible = true
		task.delay(12, function()
			results.Visible = false
		end)
	end

	---------------------------------------------------------------- Map voting
	local voting = Kit.Panel(gui, UDim2.fromOffset(560, 230), C.Teal)
	voting.AnchorPoint = Vector2.new(0.5, 0)
	voting.Position = UDim2.new(0.5, 0, 0, 160)
	voting.Visible = false
	Kit.Label(voting, "VOTE FOR A MAP", UDim2.new(1, 0, 0, 40), { Position = UDim2.fromOffset(0, 6) })
	local voteRow = Kit.Frame(voting, { Size = UDim2.new(1, -20, 1, -60), Position = UDim2.fromOffset(10, 52), BackgroundTransparency = 1 })
	local myVote: string? = nil
	local function renderVoting()
		local st = ClientState.RoundState()
		local raw = GameState:GetAttribute("VoteOptions")
		if st ~= "MapVoting" or type(raw) ~= "string" or raw == "" then
			voting.Visible = false
			myVote = nil
			return
		end
		local okOpts, options = pcall(HttpService.JSONDecode, HttpService, raw)
		local okTally, tally = pcall(HttpService.JSONDecode, HttpService, GameState:GetAttribute("VoteTally") or "{}")
		if not okOpts then
			return
		end
		tally = okTally and tally or {}
		for _, ch in voteRow:GetChildren() do
			ch:Destroy()
		end
		Kit.List(voteRow, Enum.FillDirection.Horizontal, 10)
		for _, opt in options do
			local b = Kit.Button(voteRow, string.format("%s\n%d votes", opt.Name, tally[opt.Id] or 0), UDim2.new(1 / #options, -10, 1, 0), myVote == opt.Id and C.Gold or C.Purple, function()
				myVote = opt.Id
				ClientState.Request("Vote", { MapId = opt.Id })
				renderVoting()
			end)
			if opt.Thumbnail and opt.Thumbnail ~= "" then
				local img = Instance.new("ImageLabel")
				img.Size = UDim2.fromScale(1, 0.55)
				img.BackgroundTransparency = 1
				img.Image = opt.Thumbnail
				img.Parent = b
			end
		end
		voting.Visible = true
	end
	GameState:GetAttributeChangedSignal("RoundState"):Connect(renderVoting)
	GameState:GetAttributeChangedSignal("VoteOptions"):Connect(renderVoting)
	GameState:GetAttributeChangedSignal("VoteTally"):Connect(renderVoting)

	---------------------------------------------------------------- Loading screen
	local loading = Kit.Frame(gui, { Name = "Loading", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Purple, ZIndex = 100 })
	Kit.Gradient(loading, C.Purple, C.Dark)
	Kit.Label(loading, "DON'T WAKE THE GIANT!", UDim2.new(0.8, 0, 0.14, 0), { Position = UDim2.fromScale(0.5, 0.4), AnchorPoint = Vector2.new(0.5, 0.5), TextColor3 = C.Gold, ZIndex = 101 })
	local loadText = Kit.Label(loading, "Tiptoeing in...", UDim2.new(0.6, 0, 0.06, 0), { Position = UDim2.fromScale(0.5, 0.55), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 101 })
	function self.HideLoading()
		if not loading.Visible then
			return
		end
		loadText.Text = "Shhh!"
		TweenService:Create(loading, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
		for _, d in loading:GetDescendants() do
			if d:IsA("TextLabel") then
				TweenService:Create(d, TweenInfo.new(0.5), { TextTransparency = 1 }):Play()
			elseif d:IsA("UIStroke") then
				TweenService:Create(d, TweenInfo.new(0.5), { Transparency = 1 }):Play()
			end
		end
		task.delay(0.55, function()
			loading.Visible = false
		end)
	end

	---------------------------------------------------------------- Tutorial hint
	local hint = Kit.Panel(gui, UDim2.fromOffset(420, 70), C.Gold)
	hint.AnchorPoint = Vector2.new(0.5, 1)
	hint.Position = UDim2.new(0.5, 0, 1, -110)
	hint.Visible = false
	local hintText = Kit.Label(hint, "", UDim2.new(1, -110, 1, -10), { Position = UDim2.fromOffset(10, 5), TextColor3 = C.Dark, NoStroke = true })
	local skip = Kit.Button(hint, "Skip", UDim2.fromOffset(86, 46), C.DarkSoft, nil)
	skip.AnchorPoint = Vector2.new(1, 0.5)
	skip.Position = UDim2.new(1, -10, 0.5, 0)
	self.TutorialSkip = skip
	function self.Hint(text: string?)
		if not text then
			hint.Visible = false
			return
		end
		hintText.Text = text
		hint.Visible = true
	end

	---------------------------------------------------------------- Spectator bar
	local spec = Kit.Panel(gui, UDim2.fromOffset(460, 64), C.Dark)
	spec.AnchorPoint = Vector2.new(0.5, 1)
	spec.Position = UDim2.new(0.5, 0, 1, -16)
	spec.Visible = false
	local specName = Kit.Label(spec, "", UDim2.new(1, -140, 1, -10), { Position = UDim2.fromOffset(70, 5) })
	local prev = Kit.Button(spec, "<", UDim2.fromOffset(56, 50), C.Purple, nil)
	prev.Position = UDim2.fromOffset(7, 7)
	local nextB = Kit.Button(spec, ">", UDim2.fromOffset(56, 50), C.Purple, nil)
	nextB.AnchorPoint = Vector2.new(1, 0)
	nextB.Position = UDim2.new(1, -7, 0, 7)
	self.Spectator = { Root = spec, Name = specName, Prev = prev, Next = nextB }

	---------------------------------------------------------------- Hidden indicator
	local hidden = Kit.Label(gui, "", UDim2.fromOffset(420, 36), { Position = UDim2.new(0.5, 0, 0.62, 0), AnchorPoint = Vector2.new(0.5, 0.5), TextColor3 = C.Teal, Visible = false })
	function self.ShowHidden(spotName: string?, maxTime: number?)
		if not spotName then
			hidden.Visible = false
			return
		end
		hidden.Visible = true
		local endAt = os.clock() + (maxTime or 20)
		task.spawn(function()
			while hidden.Visible and player:GetAttribute("Hidden") do
				hidden.Text = string.format("Hiding: %s (%ds)  - Space to leave", spotName, math.max(0, math.ceil(endAt - os.clock())))
				task.wait(0.25)
			end
			hidden.Visible = false
		end)
	end

	return self
end

return Overlays
