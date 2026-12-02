--!nonstrict
-- Spawns loot on the active map's spawn points, handles collection (ProximityPrompt,
-- server-validated) and dropping. Each spawned loot has a unique id and a Taken flag that
-- is set synchronously before any yield, so two players can never collect the same item.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local LootConfig = require(ReplicatedStorage.Shared.Config.LootConfig)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Net = require(script.Parent.Parent.Util.Net)
local LootModels = require(script.Parent.Parent.Builders.LootModels)

local LootService = {}
local S: any

type Spawned = {
	Uid: string,
	Item: LootConfig.LootItem,
	Value: number,
	Model: Model,
	SpawnPoint: BasePart?,
	Taken: boolean,
	Fake: boolean,
	Owner: Player?,
}

local spawned: { [string]: Spawned } = {}
local occupied: { [BasePart]: string } = {}
local folder: Folder? = nil
local rng = Random.new()
local respawnThread: thread? = nil
local firstLoot: { [Player]: boolean } = {}

function LootService.Init(services)
	S = services
end

local function getFolder(): Folder
	if folder and folder.Parent then
		return folder
	end
	local map = S.MapService.Current()
	local f = Instance.new("Folder")
	f.Name = "Loot"
	f.Parent = map or workspace
	folder = f
	return f
end

local function rollItem(zone: string): LootConfig.LootItem
	local rarity = LootConfig.RollRarity(zone, rng)
	local items = LootConfig.GetItemsOfRarity(rarity)
	return items[rng:NextInteger(1, #items)]
end

local function promptText(entry: Spawned): string
	return string.format("%s (%d)", entry.Item.DisplayName, entry.Value)
end

local collect: (Player, string) -> ()

local function attachPrompt(entry: Spawned)
	local handle = entry.Model.PrimaryPart :: BasePart
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "LootPrompt"
	prompt.ActionText = "Steal"
	prompt.ObjectText = promptText(entry)
	prompt.HoldDuration = 0.25 + (LootConfig.Rarities[entry.Item.Rarity].Order - 1) * 0.15
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.Style = Enum.ProximityPromptStyle.Default
	prompt:SetAttribute("Rarity", entry.Item.Rarity)
	prompt.Parent = handle
	prompt.Triggered:Connect(function(player)
		collect(player, entry.Uid)
	end)
end

-- Creates a loot object. `fakeOwner` makes it a sabotage Fake Treasure.
function LootService.SpawnItem(item: LootConfig.LootItem, cf: CFrame, spawnPoint: BasePart?, value: number?, fakeOwner: Player?): string
	local uid = HttpService:GenerateGUID(false)
	local model = fakeOwner and LootModels.Trap("FakeTreasure", cf * CFrame.new(0, -1.2, 0)) or LootModels.Build(item, cf)
	model:SetAttribute("LootUid", uid)
	model:SetAttribute("Rarity", item.Rarity)
	model.Parent = getFolder()
	local entry: Spawned = {
		Uid = uid,
		Item = item,
		Value = value or rng:NextInteger(item.MinValue, item.MaxValue),
		Model = model,
		SpawnPoint = spawnPoint,
		Taken = false,
		Fake = fakeOwner ~= nil,
		Owner = fakeOwner,
	}
	spawned[uid] = entry
	if spawnPoint then
		occupied[spawnPoint] = uid
	end
	attachPrompt(entry)
	return uid
end

local function despawn(uid: string)
	local entry = spawned[uid]
	if not entry then
		return
	end
	spawned[uid] = nil
	if entry.SpawnPoint and occupied[entry.SpawnPoint] == uid then
		occupied[entry.SpawnPoint] = nil
	end
	entry.Model:Destroy()
end

local function fillPoints(fraction: number)
	local points = S.MapService.Tagged(Constants.Tags.LootSpawn) :: { any }
	local free = {}
	for _, p in points do
		if not occupied[p] then
			table.insert(free, p)
		end
	end
	-- Shuffle
	for i = #free, 2, -1 do
		local j = rng:NextInteger(1, i)
		free[i], free[j] = free[j], free[i]
	end
	local target = math.floor(#points * fraction + 0.5)
	local current = #points - #free
	local toSpawn = math.max(0, target - current)
	for i = 1, math.min(toSpawn, #free) do
		local point = free[i] :: BasePart
		local zone = point:GetAttribute("Zone") or "Low"
		local item = rollItem(zone)
		LootService.SpawnItem(item, point.CFrame * CFrame.Angles(0, rng:NextNumber() * math.pi * 2, 0), point)
	end
end

function LootService.SpawnInitial()
	LootService.ClearAll()
	fillPoints(LootConfig.SpawnFill)
	respawnThread = task.spawn(function()
		while true do
			task.wait(LootConfig.RespawnInterval)
			if S.RoundService.IsActiveState() then
				fillPoints(LootConfig.RespawnFill)
			end
		end
	end)
end

function LootService.ClearAll()
	if respawnThread then
		pcall(task.cancel, respawnThread)
		respawnThread = nil
	end
	for uid in spawned do
		despawn(uid)
	end
	table.clear(occupied)
	if folder then
		folder:Destroy()
		folder = nil
	end
end

local function characterPos(player: Player): Vector3?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root and root.Position
end

collect = function(player: Player, uid: string)
	local entry = spawned[uid]
	if not entry or entry.Taken then
		return
	end
	if not S.RoundService.IsActivePlayer(player) then
		return
	end
	if S.HidingService.IsHidden(player) then
		return
	end
	local pos = characterPos(player)
	local handle = entry.Model.PrimaryPart
	if not pos or not handle or (pos - handle.Position).Magnitude > GameConfig.Player.InteractDistance then
		Net.LogSuspicious(player, "loot collect out of range")
		return
	end
	if entry.Fake then
		if entry.Owner == player then
			Net.Notify(player, "That's your own fake treasure!", "info")
			return
		end
		entry.Taken = true
		local at = handle.Position
		despawn(uid)
		Net.Effect(nil, "Poof", { Position = at })
		Net.Notify(player, "It was a FAKE! *honk*", "danger")
		if entry.Owner and entry.Owner.Parent then
			Net.Notify(entry.Owner, player.DisplayName .. " fell for your fake treasure!", "reward")
		end
		S.AlertnessService.AddNoise(player, GameConfig.Alertness.FakeTreasure, "fell for a fake treasure", true)
		return
	end
	local rarity = LootConfig.Rarities[entry.Item.Rarity]
	if not S.InventoryService.CanFit(player, rarity.Weight) then
		Net.Notify(player, "Backpack full! Extract or drop loot (G).", "warn")
		return
	end
	-- Commit synchronously (no yields between check and set).
	entry.Taken = true
	local ok = S.InventoryService.Add(player, {
		Uid = uid,
		ItemId = entry.Item.Id,
		DisplayName = entry.Item.DisplayName,
		Rarity = entry.Item.Rarity,
		Value = entry.Value,
		Weight = rarity.Weight,
	})
	if not ok then
		entry.Taken = false
		return
	end
	local at = handle.Position
	despawn(uid)
	S.RoundService.MarkAction(player)
	S.AlertnessService.AddNoise(player, rarity.Noise, "grabbed " .. entry.Item.DisplayName, false)
	Net.Effect(player, "LootPickup", { Name = entry.Item.DisplayName, Rarity = entry.Item.Rarity, Value = entry.Value, Position = at })
	if rarity.Order >= 4 then
		Net.NotifyAll(string.format("%s grabbed %s!", player.DisplayName, entry.Item.DisplayName), "reward")
	end
	if not firstLoot[player] then
		firstLoot[player] = true
		S.AnalyticsService.Funnel(player, 2, "FirstLootCollected")
	end
end

-- Drop the most recent item in front of the player (makes noise, item can be re-collected).
function LootService.Drop(player: Player)
	if not S.RoundService.IsActivePlayer(player) or S.HidingService.IsHidden(player) then
		return
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local carried = S.InventoryService.RemoveLast(player)
	if not carried then
		return
	end
	local item = LootConfig.GetItem(carried.ItemId)
	if not item then
		return
	end
	local dropPos = root.Position + root.CFrame.LookVector * 4
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char }
	local hit = workspace:Raycast(dropPos + Vector3.new(0, 3, 0), Vector3.new(0, -20, 0), params)
	local y = hit and hit.Position.Y + 1.5 or root.Position.Y
	LootService.SpawnItem(item, CFrame.new(dropPos.X, y, dropPos.Z), nil, carried.Value)
	S.AlertnessService.AddNoise(player, GameConfig.Alertness.DropLoot, "dropped loot", true)
	S.RoundService.MarkAction(player)
end

function LootService.Start()
	Net.On("DropLoot", function(player)
		LootService.Drop(player)
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(p)
		firstLoot[p] = nil
	end)
end

return LootService
