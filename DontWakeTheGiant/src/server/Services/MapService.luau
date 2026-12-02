--!nonstrict
-- Map lifecycle: builds each enabled map ONCE into ServerStorage (deterministic, from code in
-- Builders/), clones it into Workspace for a round, and destroys it on cleanup. Also owns
-- collision groups and the lobby.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local MapConfig = require(ReplicatedStorage.Shared.Config.MapConfig)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Builders = script.Parent.Parent.Builders

local MapService = {}

local templates: Folder
local current: Model? = nil
local currentConfig: any = nil
local lobby: Model? = nil
local savedLighting: { [string]: any } = {}

local GROUPS = { "Furniture", "Monster", "Players", "Loot" }

local function setupCollisionGroups()
	for _, g in GROUPS do
		pcall(function()
			PhysicsService:RegisterCollisionGroup(g)
		end)
	end
	PhysicsService:CollisionGroupSetCollidable("Monster", "Furniture", false)
	PhysicsService:CollisionGroupSetCollidable("Monster", "Players", false)
	PhysicsService:CollisionGroupSetCollidable("Monster", "Loot", false)
	PhysicsService:CollisionGroupSetCollidable("Monster", "Monster", false)
	PhysicsService:CollisionGroupSetCollidable("Loot", "Players", false)
end

local function setCharacterGroup(character: Model)
	local function apply(d: Instance)
		if d:IsA("BasePart") then
			d.CollisionGroup = "Players"
		end
	end
	for _, d in character:GetDescendants() do
		apply(d)
	end
	character.DescendantAdded:Connect(apply)
end

function MapService.Init(_services)
	setupCollisionGroups()
	templates = Instance.new("Folder")
	templates.Name = "DWTG_MapTemplates"
	templates.Parent = ServerStorage
end

local function buildTemplate(mapId: string): Model?
	local cfg = MapConfig.Maps[mapId]
	if not cfg or cfg.Builder == "" then
		return nil
	end
	local existing = templates:FindFirstChild(mapId)
	if existing then
		return existing :: Model
	end
	local builderModule = Builders:FindFirstChild(cfg.Builder)
	if not builderModule then
		warn("[DWTG] missing builder", cfg.Builder)
		return nil
	end
	local t0 = os.clock()
	local model = (require(builderModule :: ModuleScript) :: any).Build(cfg.Origin)
	model.Name = mapId
	model.Parent = templates
	print(string.format("[DWTG] built map %s (%d parts) in %.2fs", mapId, #model:GetDescendants(), os.clock() - t0))
	return model
end

function MapService.Start()
	local lobbyBuilder = require(Builders.LobbyBuilder) :: any
	lobby = lobbyBuilder.Build(MapConfig.LobbyOrigin)
	;(lobby :: Model).Parent = workspace
	for _, map in MapConfig.GetEnabled() do
		buildTemplate(map.Id)
	end
	for _, name in { "Ambient", "OutdoorAmbient", "Brightness", "ClockTime", "FogColor", "FogEnd" } do
		savedLighting[name] = (Lighting :: any)[name]
	end

	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(setCharacterGroup)
		if player.Character then
			setCharacterGroup(player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		onPlayer(p)
	end
end

function MapService.GetLobby(): Model?
	return lobby
end

function MapService.LobbySpawnCFrame(): CFrame
	local spawnLoc = lobby and lobby:FindFirstChild("LobbySpawn") :: BasePart?
	if spawnLoc then
		return spawnLoc.CFrame + Vector3.new(math.random(-5, 5), 4, math.random(-5, 5))
	end
	return CFrame.new(MapConfig.LobbyOrigin + Vector3.new(0, 5, 0))
end

function MapService.Load(mapId: string): Model?
	MapService.Unload()
	local template = buildTemplate(mapId)
	if not template then
		return nil
	end
	local map = template:Clone()
	map.Name = "ActiveMap"
	map.Parent = workspace
	current = map
	currentConfig = MapConfig.Maps[mapId]
	ReplicatedStorage.GameState:SetAttribute("MapId", mapId)
	local lightCfg = currentConfig.Lighting
	if lightCfg then
		for k, v in lightCfg do
			pcall(function()
				(Lighting :: any)[k] = v
			end)
		end
	end
	return map
end

function MapService.Unload()
	if current then
		current:Destroy()
		current = nil
	end
	currentConfig = nil
	for k, v in savedLighting do
		pcall(function()
			(Lighting :: any)[k] = v
		end)
	end
	ReplicatedStorage.GameState:SetAttribute("MapId", "")
end

function MapService.Current(): (Model?, any)
	return current, currentConfig
end

-- Tagged descendants of the active map only.
function MapService.Tagged(tag: string): { Instance }
	local out = {}
	if not current then
		return out
	end
	for _, inst in CollectionService:GetTagged(tag) do
		if inst:IsDescendantOf(current) then
			table.insert(out, inst)
		end
	end
	return out
end

function MapService.InBounds(pos: Vector3): boolean
	if not current then
		return false
	end
	local mn = current:GetAttribute("BoundsMin") :: Vector3
	local mx = current:GetAttribute("BoundsMax") :: Vector3
	return pos.X >= mn.X and pos.X <= mx.X and pos.Y >= mn.Y and pos.Y <= mx.Y and pos.Z >= mn.Z and pos.Z <= mx.Z
end

function MapService.ClampToBounds(pos: Vector3): Vector3
	if not current then
		return pos
	end
	local mn = current:GetAttribute("BoundsMin") :: Vector3
	local mx = current:GetAttribute("BoundsMax") :: Vector3
	return Vector3.new(math.clamp(pos.X, mn.X + 6, mx.X - 6), pos.Y, math.clamp(pos.Z, mn.Z + 6, mx.Z - 6))
end

function MapService.PlayerSpawns(): { BasePart }
	local list = MapService.Tagged(Constants.Tags.PlayerSpawn) :: { any }
	table.sort(list, function(a, b)
		return a.Name < b.Name
	end)
	return list
end

return MapService
