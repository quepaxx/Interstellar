--!nonstrict
-- Server-side monster AI (no external APIs). One monster per round.
--
-- States: Sleeping -> Suspicious (>=40) -> Disturbed (>=70) -> WakingUp (100) -> Awake (chase)
--   Awake <-> Searching (lost target) -> ReturningToSleep -> Sleeping. Sleepwalking is a
--   random-event state. Visual animation is driven client-side from model attributes:
--   AnimState (string), Eyes ("Closed"|"One"|"Open"|"Angry"), AttackTime (warning seconds).
--
-- Movement: Humanoid + PathfindingService (furniture carries PathfindingModifier.PassThrough,
-- and the giant's collision group ignores furniture, so it strides "over" toys). Paths are
-- computed asynchronously with a cooldown; stuck detection falls back to direct MoveTo.

local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local MonsterConfig = require(ReplicatedStorage.Shared.Config.MonsterConfig)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Net = require(script.Parent.Parent.Util.Net)
local MonsterBuilder = require(script.Parent.Parent.Builders.MonsterBuilder)

local MS = Constants.MonsterStates
local GameState = ReplicatedStorage:WaitForChild("GameState")

local MonsterService = {}
local S: any

local monster: Model? = nil
local cfg: any = nil
local hum: Humanoid? = nil
local root: BasePart? = nil
local head: BasePart? = nil
local sleepCF: CFrame = CFrame.new()
local wakeCF: CFrame = CFrame.new()

local state = MS.Sleeping
local stateSince = 0
local awakeUntil = 0
local forceAwake = false
local busy = false -- attacking / transitioning
local generation = 0 -- bumps on spawn/despawn so stale tasks exit

local target: Player? = nil
local targetSince = 0
local lastRetarget = 0
local lastKnownPos: Vector3? = nil
local searchUntil = 0
local searchGoal: Vector3? = nil

local cooldowns = { Stomp = 0, Swipe = 0, Roar = 0 }
local contactCooldown: { [Player]: number } = {}
local discoverRolls: { [Player]: number } = {} -- one hidden-player sniff roll per 2s

-- Navigation
local path: Path? = nil
local waypoints: { PathWaypoint } = {}
local wpIndex = 0
local computing = false
local lastCompute = 0
local pathGoal: Vector3? = nil
local progressPos: Vector3? = nil
local progressTime = 0
local stuckCount = 0

local sleepwalkPoints: { Vector3 } = {}
local sleepwalkUntil = 0
local nextPeek = 0
local nextRumble = 0

function MonsterService.Init(services)
	S = services
end

local function setState(s: string)
	state = s
	stateSince = os.clock()
	GameState:SetAttribute("MonsterState", s)
end

local function setAnim(anim: string, eyes: string?, attackTime: number?)
	if not monster then
		return
	end
	monster:SetAttribute("AnimState", anim)
	if eyes then
		monster:SetAttribute("Eyes", eyes)
	end
	monster:SetAttribute("AttackTime", attackTime or 0)
	monster:SetAttribute("AnimStamp", os.clock())
end

function MonsterService.GetState(): string
	return state
end

function MonsterService.GetModel(): Model?
	return monster
end

function MonsterService.GetHeadPosition(): Vector3?
	if head and head.Parent and (state == MS.Sleeping or state == MS.Suspicious or state == MS.Disturbed) then
		return head.Position
	end
	return nil
end

local function isSleepingState(): boolean
	return state == MS.Sleeping or state == MS.Suspicious or state == MS.Disturbed
end

---------------------------------------------------------------------------------------
-- Spawn / despawn

function MonsterService.Spawn(monsterId: string)
	MonsterService.Despawn()
	generation += 1
	cfg = MonsterConfig.Get(monsterId)
	assert(cfg, "unknown monster " .. monsterId)
	local builder = (MonsterBuilder :: any)[cfg.Builder]
	local model: Model = builder()
	local map = S.MapService.Current()
	sleepCF = map:GetAttribute("SleepCFrame")
	wakeCF = map:GetAttribute("WakeCFrame")
	model:PivotTo(sleepCF)
	model.Parent = map
	monster = model
	hum = model:FindFirstChildOfClass("Humanoid")
	root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	head = model:FindFirstChild("Head") :: BasePart
	;(root :: BasePart).Anchored = true
	forceAwake = false
	busy = false
	target = nil
	cooldowns = { Stomp = 0, Swipe = 0, Roar = 0 }
	path = PathfindingService:CreatePath({
		AgentRadius = cfg.Pathfinding.AgentRadius,
		AgentHeight = cfg.Pathfinding.AgentHeight,
		AgentCanJump = cfg.Pathfinding.AgentCanJump,
		AgentCanClimb = false,
		WaypointSpacing = 8,
	})
	setState(MS.Sleeping)
	setAnim("Sleep", "Closed")
end

function MonsterService.Despawn()
	generation += 1
	if monster then
		monster:Destroy()
	end
	monster, hum, root, head = nil, nil, nil, nil
	target = nil
	busy = false
	waypoints = {}
	path = nil
	table.clear(contactCooldown)
	table.clear(discoverRolls)
	setState(MS.Sleeping)
end

---------------------------------------------------------------------------------------
-- Helpers

local function playerRoot(p: Player): BasePart?
	local char = p.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local h = char and char:FindFirstChildOfClass("Humanoid")
	if hrp and h and h.Health > 0 then
		return hrp
	end
	return nil
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function anchorAndTween(goal: CFrame, duration: number): boolean
	local r = root
	if not r then
		return false
	end
	r.Anchored = true
	local tw = TweenService:Create(r, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), { CFrame = goal })
	tw:Play()
	local gen = generation
	task.wait(duration)
	return gen == generation and monster ~= nil
end

local function release()
	local r = root
	if not r then
		return
	end
	r.Anchored = false
	pcall(function()
		r:SetNetworkOwner(nil)
	end)
end

local function stopMoving()
	if hum and root then
		hum:MoveTo(root.Position)
	end
	waypoints = {}
	pathGoal = nil
end

local function faceTowards(pos: Vector3)
	local r = root
	if r and not r.Anchored then
		local p = r.Position
		local look = Vector3.new(pos.X, p.Y, pos.Z)
		if (look - p).Magnitude > 0.5 then
			r.CFrame = CFrame.lookAt(p, look)
		end
	end
end

local function hasLineOfSight(from: Vector3, to: Vector3, ignore: { Instance }): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local result = workspace:Raycast(from, to - from, params)
	return result == nil
end

---------------------------------------------------------------------------------------
-- Navigation

local function computePathAsync(goal: Vector3)
	if computing or not path or not root then
		return
	end
	computing = true
	lastCompute = os.clock()
	local gen = generation
	local from = root.Position
	task.spawn(function()
		local ok = pcall(function()
			(path :: Path):ComputeAsync(from, goal)
		end)
		computing = false
		if gen ~= generation or not path then
			return
		end
		if ok and path.Status == Enum.PathStatus.Success then
			waypoints = path:GetWaypoints()
			wpIndex = math.min(2, #waypoints)
		else
			-- Fallback: walk straight (giant ignores furniture anyway).
			waypoints = {}
		end
	end)
end

local function moveTowards(goal: Vector3, speed: number)
	local h, r = hum, root
	if not h or not r then
		return
	end
	goal = S.MapService.ClampToBounds(goal)
	h.WalkSpeed = speed
	local now = os.clock()
	if (not pathGoal or (pathGoal - goal).Magnitude > 4) and now - lastCompute > cfg.Pathfinding.RecomputeInterval then
		pathGoal = goal
		computePathAsync(goal)
	end
	local nextPos = goal
	if #waypoints > 0 and wpIndex <= #waypoints then
		local wp = waypoints[wpIndex].Position
		if flat(wp - r.Position).Magnitude < 5 then
			wpIndex += 1
		end
		if wpIndex <= #waypoints then
			nextPos = waypoints[wpIndex].Position
		end
	end
	h:MoveTo(nextPos)

	-- Stuck detection
	if not progressPos or flat(r.Position - progressPos).Magnitude > cfg.Pathfinding.StuckDistance then
		progressPos = r.Position
		progressTime = now
		stuckCount = 0
	elseif now - progressTime > cfg.Pathfinding.StuckTime and flat(goal - r.Position).Magnitude > 8 then
		stuckCount += 1
		progressTime = now
		waypoints = {}
		if stuckCount >= 2 then
			-- Unstick: nudge towards the room centre.
			local _, mapCfg = S.MapService.Current()
			local centre = mapCfg and mapCfg.Origin or Vector3.zero
			r.CFrame = r.CFrame + flat(centre - r.Position).Unit * 6
			stuckCount = 0
		end
	end
end

local function randomSearchPoint(): Vector3?
	local map = S.MapService.Current()
	local folder = map and map:FindFirstChild("SearchPoints")
	if not folder then
		return nil
	end
	local pts = folder:GetChildren()
	if #pts == 0 then
		return nil
	end
	return (pts[math.random(1, #pts)] :: BasePart).Position
end

---------------------------------------------------------------------------------------
-- Targeting

local function chooseTarget(): Player?
	local r = root
	if not r then
		return nil
	end
	local t = cfg.Targeting
	local best, bestScore = nil, -math.huge
	local candidates = S.RoundService.GetActivePlayers()
	local now = os.clock()
	for _, p in candidates do
		local hrp = playerRoot(p)
		if not hrp then
			continue
		end
		local dist = (hrp.Position - r.Position).Magnitude
		local range = (p == target) and cfg.LoseTargetRange or cfg.DetectionRange
		if dist > range then
			continue
		end
		if S.HidingService.IsHidden(p) then
			-- Hiding greatly reduces detection but is not perfect.
			local canRoll = now - (discoverRolls[p] or 0) >= 2
			if canRoll and dist < GameConfig.Hiding.DiscoverRadius then
				discoverRolls[p] = now
			end
			if canRoll and dist < GameConfig.Hiding.DiscoverRadius and math.random() < GameConfig.Hiding.DiscoverChance then
				S.HidingService.ForceExit(p)
				Net.Notify(p, "Grumble sniffed you out!", "danger")
			else
				continue
			end
		end
		local score = t.DistanceWeight * (1 - dist / range) * 100
		score += math.min(S.AlertnessService.RecentNoise(p, 6), 10) / 10 * t.RecentNoiseWeight
		if head and hasLineOfSight(head.Position, hrp.Position, { monster :: Model, p.Character :: Model }) then
			score += t.VisibleWeight
		end
		if p == target and now - targetSince > 12 and #candidates > 1 then
			score *= t.RecentTargetPenalty
		end
		if score > bestScore then
			best, bestScore = p, score
		end
	end
	return best
end

---------------------------------------------------------------------------------------
-- Attacks

local function damagePlayer(p: Player, amount: number, from: Vector3, knockback: number)
	local char = p.Character
	local h = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = playerRoot(p)
	if not h or not hrp or S.HidingService.IsHidden(p) then
		return
	end
	h:TakeDamage(amount)
	local dir = flat(hrp.Position - from)
	dir = dir.Magnitude > 0.1 and dir.Unit or Vector3.new(0, 0, 1)
	Net.Effect(p, "Knockback", { Velocity = dir * knockback + Vector3.new(0, knockback * 0.6, 0) })
	Net.Effect(p, "Hit", { Damage = amount })
end

local function floorBelow(pos: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { monster :: Model }
	for _, pl in Players:GetPlayers() do
		if pl.Character then
			table.insert(ignore, pl.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(pos + Vector3.new(0, 2, 0), Vector3.new(0, -60, 0), params)
	return hit and hit.Position or pos
end

local function makeIndicator(position: Vector3, radius: number): BasePart
	local p = Instance.new("Part")
	p.Name = "DangerCircle"
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(0.3, radius * 2, radius * 2)
	p.CFrame = CFrame.new(position + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90))
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(255, 82, 82)
	p.Transparency = 0.55
	p.CastShadow = false
	p.Parent = monster
	TweenService:Create(p, TweenInfo.new(0.35, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Transparency = 0.25 }):Play()
	return p
end

local function doStomp(tp: Player)
	local a = cfg.Attacks.Stomp
	local hrp = playerRoot(tp)
	local r = root
	if not hrp or not r or not hum then
		return
	end
	local center = floorBelow(hrp.Position + flat(hrp.AssemblyLinearVelocity) * 0.25)
	local indicator = makeIndicator(center, a.Radius)
	setAnim("Stomp", "Angry", a.WarningTime)
	faceTowards(center)
	-- Lunge so the foot lands on the circle.
	local toCenter = flat(center - r.Position)
	local stopAt = center - (toCenter.Magnitude > 0.1 and toCenter.Unit or Vector3.zero) * 4
	hum.WalkSpeed = math.max(cfg.RunSpeed, toCenter.Magnitude / a.WarningTime)
	hum:MoveTo(stopAt)
	local gen = generation
	task.wait(a.WarningTime)
	if gen ~= generation then
		return
	end
	indicator:Destroy()
	Net.Effect(nil, "Stomp", { Position = center, Radius = a.Radius })
	for _, p in S.RoundService.GetActivePlayers() do
		local pr = playerRoot(p)
		if pr and flat(pr.Position - center).Magnitude <= a.Radius and math.abs(pr.Position.Y - center.Y) < 9 then
			damagePlayer(p, a.Damage, center, a.Knockback)
		end
	end
	cooldowns.Stomp = os.clock() + a.Cooldown
	task.wait(0.35)
end

local function doSwipe(tp: Player)
	local a = cfg.Attacks.Swipe
	local hrp = playerRoot(tp)
	local r = root
	if not hrp or not r then
		return
	end
	stopMoving()
	faceTowards(hrp.Position)
	setAnim("Swipe", "Angry", a.WarningTime)
	Net.Effect(nil, "SwipeWarn", { Position = r.Position, Look = r.CFrame.LookVector, Range = a.Range })
	local gen = generation
	task.wait(a.WarningTime)
	if gen ~= generation or not root then
		return
	end
	local look = flat(root.CFrame.LookVector).Unit
	local origin = root.Position
	for _, p in S.RoundService.GetActivePlayers() do
		local pr = playerRoot(p)
		if pr then
			local to = flat(pr.Position - origin)
			if to.Magnitude <= a.Range and to.Magnitude > 0.1 then
				local angle = math.deg(math.acos(math.clamp(look:Dot(to.Unit), -1, 1)))
				if angle <= a.Arc / 2 and math.abs(pr.Position.Y - origin.Y) < 18 then
					damagePlayer(p, a.Damage, origin, a.Knockback)
				end
			end
		end
	end
	cooldowns.Swipe = os.clock() + a.Cooldown
	task.wait(0.3)
end

local function doRoar()
	local a = cfg.Attacks.Roar
	local r = root
	if not r then
		return
	end
	stopMoving()
	setAnim("Roar", "Angry", a.WarningTime)
	local gen = generation
	task.wait(a.WarningTime)
	if gen ~= generation or not root then
		return
	end
	Net.Effect(nil, "Roar", { Position = root.Position, Radius = a.Radius })
	for _, p in S.RoundService.GetActivePlayers() do
		local pr = playerRoot(p)
		if pr and (pr.Position - root.Position).Magnitude <= a.Radius then
			S.MovementService.ApplySlow(p, a.SlowMultiplier, a.SlowDuration)
		end
	end
	cooldowns.Roar = os.clock() + a.Cooldown
	task.wait(math.max(0, a.StandTime - a.WarningTime))
end

local function tryAttack(tp: Player, dist: number): boolean
	local now = os.clock()
	local A = cfg.Attacks
	local r = root
	local hrp = playerRoot(tp)
	if not r or not hrp then
		return false
	end
	local attack: (() -> ())? = nil
	if now >= cooldowns.Roar and dist < A.Roar.Radius * 0.7 and dist > A.Swipe.Range and math.random() < 0.08 then
		attack = doRoar
	elseif now >= cooldowns.Swipe and dist <= A.Swipe.Range then
		local to = flat(hrp.Position - r.Position)
		local look = flat(r.CFrame.LookVector)
		if to.Magnitude < 0.1 or look:Dot(to.Unit) > 0.2 then
			attack = function()
				doSwipe(tp)
			end
		end
	end
	if not attack and now >= cooldowns.Stomp and dist <= A.Stomp.Range then
		attack = function()
			doStomp(tp)
		end
	end
	if not attack then
		return false
	end
	busy = true
	local gen = generation
	task.spawn(function()
		local ok, err = pcall(attack :: () -> ())
		if not ok then
			warn("[DWTG] monster attack error", err)
		end
		if gen == generation then
			busy = false
			setAnim("Move", "Angry")
		end
	end)
	return true
end

---------------------------------------------------------------------------------------
-- Wake / sleep transitions

local function wake(reason: string)
	if not monster or busy then
		return
	end
	if not (isSleepingState() or state == MS.Sleepwalking or state == MS.ReturningToSleep) then
		return
	end
	local wasStanding = state == MS.Sleepwalking or state == MS.ReturningToSleep
	busy = true
	setState(MS.WakingUp)
	S.AlertnessService.SetFrozen(true, GameConfig.Alertness.Max)
	setAnim("WakeUp", "Open")
	Net.Effect(nil, "MonsterWake", { Reason = reason })
	for _, p in S.RoundService.GetActivePlayers() do
		S.AnalyticsService.Custom(p, "MonsterWoke", 1)
	end
	local gen = generation
	task.spawn(function()
		if not wasStanding then
			task.wait(0.8)
			if not anchorAndTween(wakeCF, 1.6) then
				return
			end
		end
		task.wait(math.max(0.2, cfg.WakeUpTime - (wasStanding and 0 or 2.4)))
		if gen ~= generation then
			return
		end
		release()
		busy = false
		awakeUntil = os.clock() + cfg.AwakeDuration
		target = nil
		lastRetarget = 0
		setState(MS.Awake)
		setAnim("Move", "Angry")
	end)
end

function MonsterService.OnAlertMax()
	if monster and (isSleepingState() or state == MS.Sleepwalking) then
		wake("noise")
	end
end

function MonsterService.ForceAwake(reason: string)
	forceAwake = true
	awakeUntil = math.huge
	if monster and (isSleepingState() or state == MS.Sleepwalking) then
		wake(reason)
	end
end

local function lieDown(resetAlertness: boolean)
	local gen = generation
	busy = true
	stopMoving()
	setAnim("LieDown", "Closed")
	task.spawn(function()
		if not anchorAndTween(wakeCF, 0.6) then
			return
		end
		if not anchorAndTween(sleepCF, cfg.ReturnToSleepTime) then
			return
		end
		if gen ~= generation then
			return
		end
		busy = false
		setState(MS.Sleeping)
		setAnim("Sleep", "Closed")
		if resetAlertness then
			S.AlertnessService.SetFrozen(false, GameConfig.Alertness.ResetAfterSleep)
			Net.NotifyAll("Grumble went back to sleep... for now.", "info")
		end
	end)
end

---------------------------------------------------------------------------------------
-- Sleepwalking (random event)

function MonsterService.Sleepwalk(duration: number, speed: number): boolean
	if not monster or busy or not isSleepingState() then
		return false
	end
	busy = true
	setState(MS.Sleepwalking)
	setAnim("Sleepwalk", "Closed")
	sleepwalkPoints = {}
	for _ = 1, 3 do
		local p = randomSearchPoint()
		if p then
			table.insert(sleepwalkPoints, p)
		end
	end
	local gen = generation
	task.spawn(function()
		if not anchorAndTween(wakeCF, 1.4) then
			return
		end
		if gen ~= generation then
			return
		end
		release()
		sleepwalkUntil = os.clock() + duration
		if hum then
			hum.WalkSpeed = speed
		end
		busy = false
	end)
	return true
end

---------------------------------------------------------------------------------------
-- Sneeze (random event)

function MonsterService.Sneeze()
	if not monster or not isSleepingState() or busy then
		return
	end
	setAnim("Sneeze", "Closed")
	local pos = head and head.Position or Vector3.zero
	Net.Effect(nil, "Sneeze", { Position = pos })
	task.delay(1.2, function()
		if monster and isSleepingState() then
			setAnim("Sleep", "Closed")
		end
	end)
end

---------------------------------------------------------------------------------------
-- Main update

local function updateSleeping(now: number)
	local alert = S.AlertnessService.Get()
	local A = GameConfig.Alertness
	local newState = MS.Sleeping
	if alert >= A.DisturbedAt then
		newState = MS.Disturbed
	elseif alert >= A.SuspiciousAt then
		newState = MS.Suspicious
	end
	if newState ~= state then
		setState(newState)
		if newState == MS.Sleeping then
			setAnim("Sleep", "Closed")
		elseif newState == MS.Suspicious then
			setAnim("Twitch", "Closed")
			Net.Effect(nil, "Warning", { Text = "Grumble stirs..." })
		else
			setAnim("Twitch", "One")
			Net.Effect(nil, "Warning", { Text = "Grumble is about to wake up!" })
		end
	end
	if state == MS.Suspicious and now > nextPeek then
		nextPeek = now + math.random(4, 7)
		;(monster :: Model):SetAttribute("Eyes", "One")
		task.delay(1.1, function()
			if monster and state == MS.Suspicious then
				monster:SetAttribute("Eyes", "Closed")
			end
		end)
	elseif state == MS.Disturbed and now > nextRumble then
		nextRumble = now + math.random(5, 8)
		Net.Effect(nil, "Rumble", { Strength = 0.4 })
	end
end

local function updateSleepwalk(now: number)
	local r = root
	if not r or busy then
		return
	end
	if now > sleepwalkUntil or #sleepwalkPoints == 0 then
		-- Shuffle back to the bed, then lie down (no alertness reset).
		local home = wakeCF.Position
		moveTowards(home, (hum and hum.WalkSpeed) or 7)
		if flat(home - r.Position).Magnitude < 7 or now > sleepwalkUntil + 15 then
			lieDown(false)
			return
		end
	else
		local goal = sleepwalkPoints[1]
		moveTowards(goal, (hum and hum.WalkSpeed) or 7)
		if flat(goal - r.Position).Magnitude < 8 then
			table.remove(sleepwalkPoints, 1)
		end
	end
	-- Contact damage: avoid its feet!
	for _, p in S.RoundService.GetActivePlayers() do
		local pr = playerRoot(p)
		if pr and flat(pr.Position - r.Position).Magnitude < 8 and pr.Position.Y < r.Position.Y + 6 then
			if now > (contactCooldown[p] or 0) then
				contactCooldown[p] = now + 2
				damagePlayer(p, 20, r.Position, 50)
			end
		end
	end
end

local function updateAwake(now: number)
	local r = root
	if not r or not hum or busy then
		return
	end
	-- Time to go back to bed?
	if not forceAwake and now > awakeUntil then
		setState(MS.ReturningToSleep)
		setAnim("Move", "Open")
		target = nil
		return
	end
	if now - lastRetarget > cfg.Targeting.RetargetInterval or not target or not playerRoot(target :: Player)
		or not S.RoundService.IsActivePlayer(target :: Player) or S.HidingService.IsHidden(target :: Player) then
		lastRetarget = now
		local newTarget = chooseTarget()
		if newTarget ~= target then
			target = newTarget
			targetSince = now
		end
	end
	local tp = target
	local hrp = tp and playerRoot(tp)
	if not tp or not hrp then
		target = nil
		setState(MS.Searching)
		setAnim("LookAround", "Open")
		searchUntil = now + cfg.SearchTime
		searchGoal = lastKnownPos
		return
	end
	lastKnownPos = hrp.Position
	local dist = flat(hrp.Position - r.Position).Magnitude
	if tryAttack(tp, dist) then
		return
	end
	moveTowards(hrp.Position, cfg.RunSpeed)
end

local function updateSearching(now: number)
	local r = root
	if not r or busy then
		return
	end
	local found = chooseTarget()
	if found then
		target = found
		targetSince = now
		setState(MS.Awake)
		setAnim("Move", "Angry")
		return
	end
	if now > searchUntil then
		if not forceAwake and now > awakeUntil then
			setState(MS.ReturningToSleep)
			setAnim("Move", "Open")
			return
		end
		searchUntil = now + cfg.SearchTime
		searchGoal = randomSearchPoint()
		setAnim("LookAround", "Open")
	end
	if searchGoal then
		moveTowards(searchGoal, cfg.WalkSpeed)
		if flat(searchGoal - r.Position).Magnitude < 6 then
			searchGoal = randomSearchPoint()
			setAnim("LookAround", "Open")
		end
	end
end

local function updateReturning(now: number)
	local r = root
	if not r or busy then
		return
	end
	-- Noise can drag it right back into the hunt.
	local found = chooseTarget()
	if found and S.AlertnessService.RecentNoise(found, 3) > 3 then
		target = found
		awakeUntil = now + cfg.AwakeDuration * 0.5
		setState(MS.Awake)
		setAnim("Move", "Angry")
		return
	end
	local goal = wakeCF.Position
	moveTowards(goal, cfg.WalkSpeed)
	if flat(goal - r.Position).Magnitude < 7 or now - stateSince > 15 then
		lieDown(true)
	end
end

function MonsterService.Start()
	task.spawn(function()
		while true do
			task.wait(0.1)
			if monster and monster.Parent then
				local now = os.clock()
				local ok, err = pcall(function()
					if isSleepingState() then
						updateSleeping(now)
					elseif state == MS.Sleepwalking then
						updateSleepwalk(now)
					elseif state == MS.Awake then
						updateAwake(now)
					elseif state == MS.Searching then
						updateSearching(now)
					elseif state == MS.ReturningToSleep then
						updateReturning(now)
					end
				end)
				if not ok then
					warn("[DWTG] monster update error", err)
				end
			end
		end
	end)
end

-- Admin helpers
function MonsterService.AdminWake()
	S.AlertnessService.Set(GameConfig.Alertness.Max)
	MonsterService.OnAlertMax()
end

function MonsterService.AdminReset()
	if not monster then
		return
	end
	forceAwake = false
	busy = false
	target = nil
	lieDown(true)
end

return MonsterService
