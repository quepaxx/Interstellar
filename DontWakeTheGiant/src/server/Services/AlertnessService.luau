--!nonstrict
-- Shared, server-authoritative alertness meter (0..100). Clients only ever READ it via the
-- GameState "Alertness" attribute; there is no remote that can change it.
-- Sources: movement (from server-observed velocity + server-side move mode), jumps (server
-- detected), loot pickups/drops, noisy objects, sabotage, random events, monster proximity.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local UpgradeConfig = require(ReplicatedStorage.Shared.Config.UpgradeConfig)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Net = require(script.Parent.Parent.Util.Net)

local A = GameConfig.Alertness
local GameState = ReplicatedStorage:WaitForChild("GameState")

local AlertnessService = {}
local S: any

local value = 0
local lastNoise = 0
local mapMultiplier = 1
local recent: { [Player]: { { t: number, amount: number } } } = {}
local noisyCooldown: { [Instance]: { [Player]: number } } = {}
local lastBroadcast: { [Player]: number } = {}
local frozen = false -- true while the monster is awake (meter pinned)

function AlertnessService.Init(services)
	S = services
end

function AlertnessService.Get(): number
	return value
end

local function publish(trend: number)
	GameState:SetAttribute("Alertness", math.floor(value * 10 + 0.5) / 10)
	GameState:SetAttribute("AlertTrend", trend)
end

local function canAccumulate(): boolean
	if frozen then
		return false
	end
	local st = S.RoundService.GetState()
	return st == Constants.RoundStates.MonsterSleeping or st == Constants.RoundStates.MonsterAlert
end

local function add(amount: number)
	if amount <= 0 or not canAccumulate() then
		return
	end
	value = math.min(A.Max, value + amount)
	lastNoise = os.clock()
	if value >= A.Max then
		S.MonsterService.OnAlertMax()
	end
end

local function stealthMult(player: Player): number
	return UpgradeConfig.NoiseMultiplier(S.UpgradeService.GetLevel(player, "Stealth"))
end

local function remember(player: Player, amount: number)
	local list = recent[player]
	if not list then
		list = {}
		recent[player] = list
	end
	table.insert(list, { t = os.clock(), amount = amount })
	if #list > 30 then
		table.remove(list, 1)
	end
end

-- One-shot noise caused by `player`. `fixed` = ignore the stealth upgrade (sabotage, mistakes).
function AlertnessService.AddNoise(player: Player?, amount: number, label: string, fixed: boolean?)
	if player and not fixed then
		amount *= stealthMult(player)
	end
	amount *= mapMultiplier
	if amount <= 0 or not canAccumulate() then
		return
	end
	add(amount)
	if player then
		remember(player, amount)
	end
	if amount >= A.FeedThreshold then
		local name = player and player.DisplayName or "Something"
		local now = os.clock()
		if not player or (now - (lastBroadcast[player] or 0)) > 0.6 then
			if player then
				lastBroadcast[player] = now
			end
			Net.Remote("NoiseEvent"):FireAllClients({
				Text = string.format("%s %s", name, label),
				Amount = math.floor(amount * 10 + 0.5) / 10,
				UserId = player and player.UserId or 0,
			})
		end
	end
end

-- Noise not attributable to a player (random events).
function AlertnessService.AddRaw(amount: number, label: string)
	AlertnessService.AddNoise(nil, amount, label, true)
end

-- Sum of noise a player made in the last `window` seconds (used by monster targeting).
function AlertnessService.RecentNoise(player: Player, window: number?): number
	local list = recent[player]
	if not list then
		return 0
	end
	local cutoff = os.clock() - (window or 6)
	local sum = 0
	for _, e in list do
		if e.t >= cutoff then
			sum += e.amount
		end
	end
	return sum
end

function AlertnessService.SetMapMultiplier(m: number)
	mapMultiplier = m
end

function AlertnessService.Set(v: number)
	value = math.clamp(v, 0, A.Max)
	lastNoise = os.clock()
	publish(0)
	if value >= A.Max then
		S.MonsterService.OnAlertMax()
	end
end

-- Called by MonsterService.
function AlertnessService.SetFrozen(isFrozen: boolean, newValue: number?)
	frozen = isFrozen
	if newValue then
		value = newValue
	end
	publish(0)
end

function AlertnessService.Reset()
	value = 0
	frozen = false
	lastNoise = 0
	table.clear(recent)
	table.clear(noisyCooldown)
	publish(0)
end

local function inFootprint(part: BasePart, pos: Vector3): boolean
	local rel = part.CFrame:PointToObjectSpace(pos)
	local half = part.Size / 2
	return math.abs(rel.X) <= half.X + 0.5 and math.abs(rel.Z) <= half.Z + 0.5 and rel.Y > -1 and rel.Y < 6
end

local function tick(dt: number)
	if not canAccumulate() then
		if frozen then
			publish(0)
		end
		return
	end
	local before = value
	local active = S.RoundService.GetActivePlayers()
	local scale = GameConfig.ScaleForPlayers(#active)
	local monsterHead = S.MonsterService.GetHeadPosition()
	local noisyParts = S.MapService.Tagged(Constants.Tags.NoisyObject)
	local now = os.clock()
	local continuous = 0

	for _, player in active do
		if S.HidingService.IsHidden(player) then
			continue
		end
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			continue
		end
		local mode = S.MovementService.GetMode(player)
		local vel = root.AssemblyLinearVelocity
		local speed = Vector3.new(vel.X, 0, vel.Z).Magnitude
		local rate = 0
		if speed > 2 then
			if mode == "Sprint" and speed > GameConfig.Player.WalkSpeed + 1 then
				rate = A.SprintPerSecond
			elseif mode == "Crouch" then
				rate = A.CrouchPerSecond
			else
				rate = A.WalkPerSecond
			end
		end
		if monsterHead and (root.Position - monsterHead).Magnitude < A.ProximityRadius then
			rate += A.ProximityPerSecond
		end
		local personal = rate * stealthMult(player) * dt
		if personal > 0 then
			continuous += personal
			remember(player, personal)
		end

		-- Noisy objects (creaky boards, rattles). Crouching is safe on "CrouchSafe" objects.
		for _, obj in noisyParts do
			local part = obj :: BasePart
			if inFootprint(part, root.Position) then
				if part:GetAttribute("CrouchSafe") and mode == "Crouch" then
					continue
				end
				noisyCooldown[part] = noisyCooldown[part] or {}
				local last = noisyCooldown[part][player] or 0
				if now - last > 4 then
					noisyCooldown[part][player] = now
					local amount = tonumber(part:GetAttribute("Noise")) or 5
					AlertnessService.AddNoise(player, amount, "stepped on " .. tostring(part:GetAttribute("Label") or "something noisy"), false)
					Net.Effect(nil, "NoisyObject", { Position = part.Position })
				end
			end
		end
	end

	if continuous > 0 then
		add(continuous * scale * mapMultiplier)
	end
	if now - lastNoise > A.QuietDelay and value > 0 then
		value = math.max(0, value - A.DecayPerSecond * dt)
	end
	local trend = 0
	if value > before + 0.001 then
		trend = 1
	elseif value < before - 0.001 then
		trend = -1
	end
	publish(trend)
end

function AlertnessService.Start()
	Players.PlayerRemoving:Connect(function(p)
		recent[p] = nil
		lastBroadcast[p] = nil
		for _, map in noisyCooldown do
			map[p] = nil
		end
	end)
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(A.TickRate)
			local now = os.clock()
			local ok, err = pcall(tick, now - last)
			if not ok then
				warn("[DWTG] alertness tick error", err)
			end
			last = now
		end
	end)
	publish(0)
end

return AlertnessService
