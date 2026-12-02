--!nonstrict
-- Player-placed sabotage: Squeaky Toy, Banana Peel, Fake Treasure.
-- Limited charges per round, cooldown, max active traps, placement rules, owner immunity,
-- arming delay, stun immunity window. All validated server-side.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local LootConfig = require(ReplicatedStorage.Shared.Config.LootConfig)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Net = require(script.Parent.Parent.Util.Net)
local LootModels = require(script.Parent.Parent.Builders.LootModels)

local SG = GameConfig.Sabotage

local SabotageService = {}
local S: any

type Trap = { Kind: string, Owner: Player, Model: Model, Position: Vector3, ArmedAt: number, ExpiresAt: number }

local traps: { Trap } = {}
local charges: { [Player]: { [string]: number } } = {}
local lastPlace: { [Player]: number } = {}
local folder: Folder? = nil

function SabotageService.Init(services)
	S = services
end

function SabotageService.ResetCharges(player: Player)
	local c = {}
	for kind, def in SG.Traps do
		c[kind] = def.Charges
		player:SetAttribute("Charges_" .. kind, def.Charges)
	end
	charges[player] = c
end

local function getFolder(): Folder
	if folder and folder.Parent then
		return folder
	end
	local f = Instance.new("Folder")
	f.Name = "Traps"
	f.Parent = S.MapService.Current() or workspace
	folder = f
	return f
end

local function removeTrap(i: number)
	local t = table.remove(traps, i)
	if t then
		t.Model:Destroy()
	end
end

function SabotageService.ClearAll()
	for i = #traps, 1, -1 do
		removeTrap(i)
	end
	if folder then
		folder:Destroy()
		folder = nil
	end
end

local function activeCount(player: Player): number
	local n = 0
	for _, t in traps do
		if t.Owner == player then
			n += 1
		end
	end
	return n
end

local function validPlacement(pos: Vector3): (boolean, string?)
	if not S.MapService.InBounds(pos) then
		return false, "Can't place that here"
	end
	for _, z in S.MapService.Tagged(Constants.Tags.Extraction) do
		if ((z :: BasePart).Position - pos).Magnitude < SG.MinDistanceFromExtraction then
			return false, "Too close to the safe zone"
		end
	end
	for _, sp in S.MapService.PlayerSpawns() do
		if (sp.Position - pos).Magnitude < SG.MinDistanceFromSpawn then
			return false, "Too close to the spawn"
		end
	end
	for _, t in traps do
		if (t.Position - pos).Magnitude < 4 then
			return false, "Too close to another trap"
		end
	end
	return true, nil
end

local function place(player: Player, kind: any)
	if not GameConfig.Features.Sabotage then
		return
	end
	if typeof(kind) ~= "string" or not SG.Traps[kind] then
		Net.LogSuspicious(player, "bad trap kind")
		return
	end
	if not S.RoundService.IsActivePlayer(player) or S.HidingService.IsHidden(player) then
		return
	end
	local now = os.clock()
	if now - (lastPlace[player] or 0) < SG.PlaceCooldown then
		Net.Notify(player, "Sabotage on cooldown", "warn")
		return
	end
	local c = charges[player]
	if not c or (c[kind] or 0) <= 0 then
		Net.Notify(player, "No charges left", "warn")
		return
	end
	if activeCount(player) >= SG.MaxActivePerPlayer or #traps >= SG.MaxActiveTotal then
		Net.Notify(player, "Too many traps out already", "warn")
		return
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or not char then
		return
	end
	-- Place on the floor just behind the player (server picks the position).
	local behind = root.Position - root.CFrame.LookVector * 3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char }
	local hit = workspace:Raycast(behind + Vector3.new(0, 2, 0), Vector3.new(0, -12, 0), params)
	if not hit then
		Net.Notify(player, "Needs solid ground", "warn")
		return
	end
	local pos = hit.Position
	local ok, why = validPlacement(pos)
	if not ok then
		Net.Notify(player, why or "Can't place here", "warn")
		return
	end
	lastPlace[player] = now
	c[kind] -= 1
	player:SetAttribute("Charges_" .. kind, c[kind])
	S.RoundService.MarkAction(player)
	local def = SG.Traps[kind]
	if kind == "FakeTreasure" then
		local item = LootConfig.GetItem("TreasureBox") :: LootConfig.LootItem
		S.LootService.SpawnItem(item, CFrame.new(pos + Vector3.new(0, 1.2, 0)), nil, 80, player)
		Net.Notify(player, "Fake treasure placed. Hehehe.", "info")
		return
	end
	local model = LootModels.Trap(kind, CFrame.new(pos) * CFrame.Angles(0, math.random() * math.pi * 2, 0))
	model:SetAttribute("Owner", player.UserId)
	model.Parent = getFolder()
	table.insert(traps, { Kind = kind, Owner = player, Model = model, Position = pos, ArmedAt = now + SG.ArmDelay, ExpiresAt = now + def.Lifetime })
	Net.Notify(player, def.DisplayName .. " placed!", "info")
end

local function trigger(t: Trap, victim: Player)
	if t.Kind == "SqueakyToy" then
		S.AlertnessService.AddNoise(victim, GameConfig.Alertness.SqueakyToy, "stepped on a squeaky toy!", true)
		Net.Effect(nil, "Squeak", { Position = t.Position })
	elseif t.Kind == "BananaPeel" then
		if not S.MovementService.Stun(victim, SG.Traps.BananaPeel.StunTime) then
			return false
		end
		S.AlertnessService.AddNoise(victim, GameConfig.Alertness.BananaSlip, "slipped on a banana!", true)
		Net.Effect(nil, "Slip", { Position = t.Position, UserId = victim.UserId })
	end
	if t.Owner.Parent and t.Owner ~= victim then
		Net.Notify(t.Owner, victim.DisplayName .. " fell for your " .. SG.Traps[t.Kind].DisplayName .. "!", "reward")
	end
	return true
end

function SabotageService.Start()
	Net.On("PlaceTrap", place)
	Players.PlayerRemoving:Connect(function(p)
		charges[p] = nil
		lastPlace[p] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(0.1)
			if #traps == 0 then
				continue
			end
			local now = os.clock()
			local active = S.RoundService.GetActivePlayers()
			for i = #traps, 1, -1 do
				local t = traps[i]
				if now > t.ExpiresAt or not t.Model.Parent then
					removeTrap(i)
					continue
				end
				if now < t.ArmedAt then
					continue
				end
				for _, p in active do
					if p ~= t.Owner and not S.HidingService.IsHidden(p) then
						local char = p.Character
						local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
						if root then
							local d = root.Position - t.Position
							if Vector3.new(d.X, 0, d.Z).Magnitude < SG.TriggerRadius and math.abs(d.Y) < 5 then
								if trigger(t, p) then
									removeTrap(i)
									break
								end
							end
						end
					end
				end
			end
		end
	end)
end

return SabotageService
