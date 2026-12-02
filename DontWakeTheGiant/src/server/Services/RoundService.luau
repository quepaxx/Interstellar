--!nonstrict
-- Server-authoritative round state machine.
-- WaitingForPlayers -> Intermission -> (MapVoting) -> LoadingMap -> PreparingRound
--   -> MonsterSleeping <-> MonsterAlert -> MonsterAwake ... -> FinalEscape -> RoundResults -> Cleanup
-- Only one round loop ever runs (guarded by `running`). Every per-round object is created
-- in LoadingMap and destroyed in Cleanup.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local MapConfig = require(ReplicatedStorage.Shared.Config.MapConfig)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Net = require(script.Parent.Parent.Util.Net)

local RS = Constants.RoundStates
local GameState = ReplicatedStorage:WaitForChild("GameState")

local RoundService = {}
local S: any

export type Record = {
	Player: Player,
	Name: string,
	UserId: number,
	Alive: boolean,
	Eliminated: boolean,
	Secured: number,
	ItemsSecured: number,
	LastExtractTime: number,
	Moved: number,
	Actions: number,
	StartTime: number,
}

local state = RS.WaitingForPlayers
local participants: { [Player]: Record } = {}
local records: { Record } = {} -- includes players who left (for fair results)
local votes: { [Player]: string } = {}
local running = false
local forceStart = false
local forceEnd = false
local roundStartClock = 0
local diedConns: { [Player]: RBXScriptConnection } = {}

local function setState(newState: string)
	state = newState
	GameState:SetAttribute("RoundState", newState)
end

local function setTime(t: number)
	GameState:SetAttribute("TimeLeft", math.max(0, math.floor(t)))
end

function RoundService.GetState(): string
	return state
end

function RoundService.IsActiveState(): boolean
	return Constants.ActiveStates[state] == true
end

function RoundService.IsParticipant(player: Player): boolean
	return participants[player] ~= nil
end

-- True if the player can currently interact with the round (alive participant, live state).
function RoundService.IsActivePlayer(player: Player): boolean
	local r = participants[player]
	return r ~= nil and r.Alive and RoundService.IsActiveState()
end

function RoundService.GetRecord(player: Player): Record?
	return participants[player]
end

function RoundService.GetActivePlayers(): { Player }
	local out = {}
	for p, r in participants do
		if r.Alive and p.Parent then
			table.insert(out, p)
		end
	end
	return out
end

function RoundService.MarkAction(player: Player)
	local r = participants[player]
	if r then
		r.Actions += 1
	end
end

function RoundService.AddMoved(player: Player, dist: number)
	local r = participants[player]
	if r then
		r.Moved += dist
	end
end

function RoundService.AddSecured(player: Player, value: number, items: number)
	local r = participants[player]
	if not r then
		return
	end
	r.Secured += value
	r.ItemsSecured += items
	r.LastExtractTime = os.clock() - roundStartClock
	r.Actions += 1
	player:SetAttribute(Constants.Attr.Secured, r.Secured)
	local ls = player:FindFirstChild("leaderstats")
	local loot = ls and ls:FindFirstChild("Loot") :: IntValue?
	if loot then
		loot.Value = r.Secured
	end
end

function RoundService.ForceStart()
	forceStart = true
end

function RoundService.ForceEnd()
	forceEnd = true
end

local function aliveCount(): number
	local n = 0
	for p, r in participants do
		if r.Alive and p.Parent then
			n += 1
		end
	end
	GameState:SetAttribute("PlayersAlive", n)
	return n
end

local function eligiblePlayers(): { Player }
	local out = {}
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 and char and char.PrimaryPart then
			table.insert(out, p)
		end
	end
	return out
end

-- Waits `seconds`, updating TimeLeft. Stops early if `stop()` returns true.
local function countdown(seconds: number, stop: (() -> boolean)?): boolean
	local endAt = os.clock() + seconds
	while os.clock() < endAt do
		setTime(endAt - os.clock())
		if stop and stop() then
			return true
		end
		task.wait(0.25)
	end
	setTime(0)
	return false
end

local function eliminate(player: Player, reason: string)
	local r = participants[player]
	if not r or not r.Alive then
		return
	end
	r.Alive = false
	r.Eliminated = true
	player:SetAttribute(Constants.Attr.Eliminated, true)
	local lost = S.InventoryService.GetValue(player)
	S.InventoryService.Clear(player)
	S.HidingService.ForceExit(player)
	if lost > 0 then
		Net.Notify(player, string.format("You dropped %d worth of loot!", lost), "danger")
	end
	Net.NotifyAll(player.DisplayName .. " " .. reason, "danger")
	S.AnalyticsService.Custom(player, "Eliminated", 1)
	aliveCount()
end

function RoundService.Eliminate(player: Player, reason: string)
	eliminate(player, reason)
end

local function addParticipant(player: Player, spawnCF: CFrame)
	local record: Record = {
		Player = player,
		Name = player.DisplayName,
		UserId = player.UserId,
		Alive = true,
		Eliminated = false,
		Secured = 0,
		ItemsSecured = 0,
		LastExtractTime = math.huge,
		Moved = 0,
		Actions = 0,
		StartTime = os.clock(),
	}
	participants[player] = record
	table.insert(records, record)
	player:SetAttribute(Constants.Attr.Participant, true)
	player:SetAttribute(Constants.Attr.Eliminated, false)
	player:SetAttribute(Constants.Attr.Secured, 0)
	local ls = player:FindFirstChild("leaderstats")
	local loot = ls and ls:FindFirstChild("Loot") :: IntValue?
	if loot then
		loot.Value = 0
	end
	local char = player.Character :: Model
	char:PivotTo(spawnCF + Vector3.new(0, 3, 0))
	local hum = char:FindFirstChildOfClass("Humanoid") :: Humanoid
	hum.Health = hum.MaxHealth
	diedConns[player] = hum.Died:Connect(function()
		eliminate(player, "got squashed!")
	end)
	S.InventoryService.Reset(player)
	S.MovementService.ResetForRound(player)
	S.SabotageService.ResetCharges(player)
end

local function clearParticipants()
	for p in participants do
		if diedConns[p] then
			diedConns[p]:Disconnect()
			diedConns[p] = nil
		end
		if p.Parent then
			p:SetAttribute(Constants.Attr.Participant, false)
			p:SetAttribute(Constants.Attr.Eliminated, false)
			p:SetAttribute(Constants.Attr.Secured, 0)
		end
	end
	table.clear(participants)
	table.clear(records)
	GameState:SetAttribute("PlayersAlive", 0)
end

---------------------------------------------------------------------------------------
-- Voting

local function runVoting(): string
	local maps = MapConfig.GetEnabled()
	if not GameConfig.Features.MapVoting or #maps < 2 then
		return (maps[1] and maps[1].Id) or MapConfig.DefaultMap
	end
	table.clear(votes)
	setState(RS.MapVoting)
	local options = {}
	for _, m in maps do
		table.insert(options, { Id = m.Id, Name = m.DisplayName, Thumbnail = m.Thumbnail or "" })
	end
	GameState:SetAttribute("VoteOptions", game:GetService("HttpService"):JSONEncode(options))
	countdown(GameConfig.Round.VotingTime)
	local tally: { [string]: number } = {}
	for _, id in votes do
		tally[id] = (tally[id] or 0) + 1
	end
	local best, bestCount = {}, -1
	for _, m in maps do
		local c = tally[m.Id] or 0
		if c > bestCount then
			best, bestCount = { m.Id }, c
		elseif c == bestCount then
			table.insert(best, m.Id)
		end
	end
	GameState:SetAttribute("VoteOptions", "")
	return best[math.random(1, #best)]
end

local function broadcastVotes()
	local tally: { [string]: number } = {}
	for _, id in votes do
		tally[id] = (tally[id] or 0) + 1
	end
	GameState:SetAttribute("VoteTally", game:GetService("HttpService"):JSONEncode(tally))
end

---------------------------------------------------------------------------------------
-- Main loop

local function gameplayPhase(mapCfg: any)
	local duration = mapCfg.RoundTime or GameConfig.Round.GameplayTime
	local endAt = os.clock() + duration
	setState(RS.MonsterSleeping)
	while true do
		local now = os.clock()
		setTime(endAt - now)
		if now >= endAt or forceEnd then
			break
		end
		if GameConfig.Round.EndWhenAllEliminated and aliveCount() == 0 then
			return "AllEliminated"
		end
		local ms = S.MonsterService.GetState()
		local newState
		if ms == Constants.MonsterStates.WakingUp or ms == Constants.MonsterStates.Awake or ms == Constants.MonsterStates.Searching or ms == Constants.MonsterStates.ReturningToSleep then
			newState = RS.MonsterAwake
		elseif S.AlertnessService.Get() >= GameConfig.Alertness.SuspiciousAt then
			newState = RS.MonsterAlert
		else
			newState = RS.MonsterSleeping
		end
		if newState ~= state then
			setState(newState)
		end
		task.wait(0.25)
	end
	if forceEnd then
		return "Forced"
	end
	return "Timer"
end

local function finalEscape()
	setState(RS.FinalEscape)
	S.MonsterService.ForceAwake("FinalEscape")
	Net.NotifyAll("TIME'S UP! The giant is waking for good - GET TO THE SAFE ZONE!", "danger")
	countdown(GameConfig.Round.FinalEscapeTime, function()
		return forceEnd or aliveCount() == 0
	end)
end

local function teleportAllToLobby()
	for _, p in Players:GetPlayers() do
		local char = p.Character
		if char and char.Parent then
			S.HidingService.ForceExit(p)
			S.MovementService.SetFrozen(p, false)
			char:PivotTo(S.MapService.LobbySpawnCFrame())
		end
	end
end

local function cleanup()
	setState(RS.Cleanup)
	S.RandomEventService.Stop()
	S.MonsterService.Despawn()
	S.LootService.ClearAll()
	S.SabotageService.ClearAll()
	S.HidingService.Reset()
	S.AlertnessService.Reset()
	for _, p in Players:GetPlayers() do
		S.InventoryService.Reset(p)
		S.MovementService.ResetForRound(p)
	end
	clearParticipants()
	S.MapService.Unload()
	forceEnd = false
	task.wait(0.5)
end

local function runRound()
	-- Intermission
	setState(RS.Intermission)
	forceStart = false
	local cancelled = countdown(GameConfig.Round.IntermissionTime, function()
		return forceStart or #Players:GetPlayers() < GameConfig.Players.MinToStart
	end)
	if cancelled and not forceStart then
		return
	end
	forceStart = false

	local mapId = runVoting()
	setState(RS.LoadingMap)
	setTime(0)
	local map = S.MapService.Load(mapId)
	local mapCfg = MapConfig.Maps[mapId]
	if not map then
		warn("[DWTG] failed to load map", mapId)
		cleanup()
		return
	end
	S.LootService.SpawnInitial()
	S.HidingService.SetupMap()
	S.MonsterService.Spawn(mapCfg.MonsterId)
	S.AlertnessService.Reset()
	S.AlertnessService.SetMapMultiplier(mapCfg.AlertnessMultiplier or 1)

	-- Preparing: move everyone in, frozen, short countdown.
	setState(RS.PreparingRound)
	local spawns = S.MapService.PlayerSpawns()
	local players = eligiblePlayers()
	for i, p in players do
		local sp = spawns[((i - 1) % math.max(1, #spawns)) + 1]
		addParticipant(p, sp and sp.CFrame or CFrame.new(mapCfg.Origin + Vector3.new(0, 5, 60)))
		S.MovementService.SetFrozen(p, true)
	end
	aliveCount()
	if #players == 0 then
		cleanup()
		return
	end
	Net.NotifyAll("Shhh... the giant is sleeping. Grab treasure and get out!", "info")
	countdown(GameConfig.Round.PreparingTime)
	for p in participants do
		S.MovementService.SetFrozen(p, false)
		S.AnalyticsService.Funnel(p, 1, "FirstRoundStarted")
	end

	roundStartClock = os.clock()
	S.RandomEventService.Begin(mapCfg)
	local reason = gameplayPhase(mapCfg)
	if reason == "Timer" then
		finalEscape()
	end

	-- Results
	S.RandomEventService.Stop()
	setState(RS.RoundResults)
	for p, r in participants do
		if r.Alive then
			-- Anything still in the backpack when the round ends is lost.
			S.InventoryService.Clear(p)
		end
	end
	S.RewardService.ProcessRound(records, mapId)
	S.MonsterService.Despawn()
	teleportAllToLobby()
	countdown(GameConfig.Round.ResultsTime)
	cleanup()
end

function RoundService.Init(services)
	S = services
end

function RoundService.Start()
	Players.PlayerRemoving:Connect(function(player)
		votes[player] = nil
		local r = participants[player]
		if r then
			r.Alive = false
			participants[player] = nil
			if diedConns[player] then
				diedConns[player]:Disconnect()
				diedConns[player] = nil
			end
			aliveCount()
		end
	end)

	Net.Handle("Vote", function(player, args)
		if state ~= RS.MapVoting or type(args) ~= "table" or typeof(args.MapId) ~= "string" then
			return { ok = false }
		end
		local cfg = MapConfig.Maps[args.MapId]
		if not cfg or not cfg.Enabled then
			return { ok = false }
		end
		votes[player] = args.MapId
		broadcastVotes()
		return { ok = true }
	end)

	if running then
		return
	end
	running = true
	task.spawn(function()
		while true do
			setState(RS.WaitingForPlayers)
			setTime(0)
			while #Players:GetPlayers() < GameConfig.Players.MinToStart do
				task.wait(1)
			end
			local ok, err = pcall(runRound)
			if not ok then
				warn("[DWTG] round crashed:", err)
				pcall(cleanup)
				task.wait(2)
			end
		end
	end)
end

return RoundService
