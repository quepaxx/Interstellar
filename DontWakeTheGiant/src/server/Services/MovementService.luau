--!nonstrict
-- Walk / sprint / crouch, stamina, carry-weight slowdown, roar slows, banana stuns, freezes.
-- The client only REQUESTS a move mode; the server decides speeds, drains stamina, and
-- detects jumps + distance moved from the replicated character physics.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local UpgradeConfig = require(ReplicatedStorage.Shared.Config.UpgradeConfig)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Net = require(script.Parent.Parent.Util.Net)

local P = GameConfig.Player

local MovementService = {}
local S: any

type MoveState = {
	Mode: string,
	Stamina: number,
	LastSprint: number,
	SlowUntil: number,
	SlowMult: number,
	StunUntil: number,
	StunImmuneUntil: number,
	Frozen: boolean,
	WasGrounded: boolean,
	LastJumpNoise: number,
	LastPos: Vector3?,
	LastStaminaSent: number,
}

local states: { [Player]: MoveState } = {}

local function newState(): MoveState
	return {
		Mode = "Walk",
		Stamina = P.Stamina.Max,
		LastSprint = 0,
		SlowUntil = 0,
		SlowMult = 1,
		StunUntil = 0,
		StunImmuneUntil = 0,
		Frozen = false,
		WasGrounded = true,
		LastJumpNoise = 0,
		LastPos = nil,
		LastStaminaSent = -1,
	}
end

local function get(player: Player): MoveState
	local st = states[player]
	if not st then
		st = newState()
		states[player] = st
	end
	return st
end

function MovementService.Init(services)
	S = services
end

function MovementService.MaxStamina(player: Player): number
	return P.Stamina.Max * UpgradeConfig.StaminaMultiplier(S.UpgradeService.GetLevel(player, "Stamina"))
end

function MovementService.GetMode(player: Player): string
	return get(player).Mode
end

local function humanoidOf(player: Player): Humanoid?
	local char = player.Character
	return char and char:FindFirstChildOfClass("Humanoid")
end

function MovementService.RefreshStats(player: Player)
	local hum = humanoidOf(player)
	if not hum then
		return
	end
	local st = get(player)
	local now = os.clock()
	local speed
	if st.Mode == "Sprint" then
		speed = P.SprintSpeed
	elseif st.Mode == "Crouch" then
		speed = P.CrouchSpeed
	else
		speed = P.WalkSpeed
	end
	-- Carry weight only matters during rounds.
	if S.RoundService.IsParticipant(player) then
		local weight = S.InventoryService.GetWeight(player)
		speed *= 1 - math.min(weight * P.WeightSlowPerUnit, P.MaxWeightSlow)
	end
	if now < st.SlowUntil then
		speed *= st.SlowMult
	end
	local stunned = now < st.StunUntil
	if st.Frozen or stunned or S.HidingService.IsHidden(player) then
		speed = 0
	end
	hum.WalkSpeed = speed
	hum.UseJumpPower = true
	hum.JumpPower = (st.Frozen or stunned or st.Mode == "Crouch") and P.CrouchJumpPower or P.JumpPower
	hum.PlatformStand = stunned
	player:SetAttribute(Constants.Attr.MoveMode, st.Mode)
end

function MovementService.SetFrozen(player: Player, frozen: boolean)
	get(player).Frozen = frozen
	MovementService.RefreshStats(player)
end

function MovementService.ApplySlow(player: Player, mult: number, duration: number)
	local st = get(player)
	st.SlowUntil = os.clock() + duration
	st.SlowMult = mult
	MovementService.RefreshStats(player)
	task.delay(duration + 0.05, function()
		if player.Parent then
			MovementService.RefreshStats(player)
		end
	end)
end

-- Returns false if the player is immune (prevents stun-lock griefing).
function MovementService.Stun(player: Player, duration: number): boolean
	local st = get(player)
	local now = os.clock()
	if now < st.StunImmuneUntil then
		return false
	end
	st.StunUntil = now + duration
	st.StunImmuneUntil = now + duration + GameConfig.Sabotage.StunImmunity
	MovementService.RefreshStats(player)
	task.delay(duration + 0.05, function()
		if player.Parent then
			MovementService.RefreshStats(player)
		end
	end)
	return true
end

function MovementService.ResetForRound(player: Player)
	local st = get(player)
	st.Mode = "Walk"
	st.Stamina = MovementService.MaxStamina(player)
	st.SlowUntil = 0
	st.StunUntil = 0
	st.StunImmuneUntil = 0
	st.Frozen = false
	st.LastPos = nil
	player:SetAttribute(Constants.Attr.MaxStamina, MovementService.MaxStamina(player))
	player:SetAttribute(Constants.Attr.Stamina, st.Stamina)
	MovementService.RefreshStats(player)
end

local function setMode(player: Player, mode: any)
	if mode ~= "Walk" and mode ~= "Sprint" and mode ~= "Crouch" then
		Net.LogSuspicious(player, "bad move mode")
		return
	end
	local st = get(player)
	if mode == "Sprint" and st.Stamina < P.Stamina.MinToStartSprint then
		mode = "Walk"
	end
	if st.Mode ~= mode then
		st.Mode = mode
		MovementService.RefreshStats(player)
	end
end

local function update(dt: number)
	local now = os.clock()
	local active = S.RoundService.IsActiveState()
	for _, player in Players:GetPlayers() do
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hum or not root or hum.Health <= 0 then
			continue
		end
		local st = get(player)
		local maxStamina = MovementService.MaxStamina(player)
		local vel = root.AssemblyLinearVelocity
		local horizontal = Vector3.new(vel.X, 0, vel.Z).Magnitude

		-- Stamina
		if st.Mode == "Sprint" and horizontal > 2 then
			st.Stamina = math.max(0, st.Stamina - P.Stamina.DrainPerSecond * dt)
			st.LastSprint = now
			if st.Stamina <= 0 then
				st.Mode = "Walk"
				MovementService.RefreshStats(player)
			end
		elseif now - st.LastSprint > P.Stamina.RegenDelay then
			st.Stamina = math.min(maxStamina, st.Stamina + P.Stamina.RegenPerSecond * dt)
		end
		if math.abs(st.Stamina - st.LastStaminaSent) >= 1 or (st.Stamina == maxStamina and st.LastStaminaSent ~= maxStamina) then
			st.LastStaminaSent = st.Stamina
			player:SetAttribute(Constants.Attr.Stamina, math.floor(st.Stamina))
			player:SetAttribute(Constants.Attr.MaxStamina, math.floor(maxStamina))
		end

		local isParticipant = S.RoundService.IsActivePlayer(player)
		-- Jump detection (server-side, from physics state).
		local grounded = hum.FloorMaterial ~= Enum.Material.Air
		if isParticipant and active and st.WasGrounded and not grounded and vel.Y > 8 and now - st.LastJumpNoise > 0.5 then
			st.LastJumpNoise = now
			S.AlertnessService.AddNoise(player, GameConfig.Alertness.Jump, "jumped", false)
		end
		st.WasGrounded = grounded

		-- Distance moved (anti-AFK reward check).
		if isParticipant and st.LastPos then
			local d = (root.Position - st.LastPos).Magnitude
			if d < 60 then -- ignore teleports
				S.RoundService.AddMoved(player, d)
			end
		end
		st.LastPos = root.Position
	end
end

function MovementService.Start()
	Net.On("MoveMode", setMode)
	Players.PlayerRemoving:Connect(function(p)
		states[p] = nil
	end)
	local function onChar(player: Player)
		player.CharacterAdded:Connect(function(char)
			local st = get(player)
			st.Mode = "Walk"
			st.Frozen = false
			st.StunUntil = 0
			st.LastPos = nil
			char:WaitForChild("Humanoid", 10)
			MovementService.RefreshStats(player)
		end)
	end
	Players.PlayerAdded:Connect(onChar)
	for _, p in Players:GetPlayers() do
		onChar(p)
	end
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(0.1)
			local now = os.clock()
			local ok, err = pcall(update, now - last)
			if not ok then
				warn("[DWTG] movement update error", err)
			end
			last = now
		end
	end)
end

return MovementService
