--!nonstrict
-- Development commands. Allowed ONLY in Studio or for UserIds listed in GameConfig.Admin.UserIds.
-- Usable via chat (";wake", ";alert 80", ...) or the AdminCommand remote (client dev panel).
-- Profile-changing commands (coins/xp/reset) are refused outside Studio unless the
-- session is using mock data, so live player data can't be modified accidentally.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local CosmeticConfig = require(ReplicatedStorage.Shared.Config.CosmeticConfig)
local LootConfig = require(ReplicatedStorage.Shared.Config.LootConfig)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Net = require(script.Parent.Parent.Util.Net)

local AdminService = {}
local S: any

function AdminService.Init(services)
	S = services
end

function AdminService.IsAdmin(player: Player): boolean
	if RunService:IsStudio() then
		return true
	end
	return table.find(GameConfig.Admin.UserIds, player.UserId) ~= nil
end

local function profileEditsAllowed(player: Player): boolean
	return RunService:IsStudio() or S.PlayerDataService.IsMock(player)
end

local commands: { [string]: (Player, { string }) -> string } = {
	start = function()
		S.RoundService.ForceStart()
		return "Starting round"
	end,
	["end"] = function()
		S.RoundService.ForceEnd()
		return "Ending round"
	end,
	wake = function()
		S.MonsterService.AdminWake()
		return "Monster woken"
	end,
	sleep = function()
		S.MonsterService.AdminReset()
		return "Monster sent to bed"
	end,
	alert = function(_, args)
		local v = tonumber(args[1]) or 0
		S.AlertnessService.Set(v)
		return "Alertness = " .. v
	end,
	event = function(_, args)
		S.RandomEventService.Trigger(args[1] or "Sneeze")
		return "Event " .. (args[1] or "Sneeze")
	end,
	spawnloot = function(player, args)
		local item = LootConfig.GetItem(args[1] or "GoldenTooth")
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not item or not root or not S.MapService.Current() then
			return "Usage: spawnloot <ItemId> (during a round)"
		end
		S.LootService.SpawnItem(item, root.CFrame * CFrame.new(0, 0, -6))
		return "Spawned " .. item.Id
	end,
	coins = function(player, args)
		if not profileEditsAllowed(player) then
			return "Refused: live data"
		end
		S.ProgressionService.AddCoins(player, tonumber(args[1]) or 1000, "Admin")
		return "Coins granted"
	end,
	xp = function(player, args)
		if not profileEditsAllowed(player) then
			return "Refused: live data"
		end
		S.ProgressionService.AddXP(player, tonumber(args[1]) or 500)
		return "XP granted"
	end,
	cosmetics = function(player)
		if not profileEditsAllowed(player) then
			return "Refused: live data"
		end
		for _, c in CosmeticConfig.Items do
			S.CosmeticService.Grant(player, c.Id)
		end
		S.ProgressionService.Sync(player)
		return "All cosmetics granted"
	end,
	upgrades = function(player)
		if not profileEditsAllowed(player) then
			return "Refused: live data"
		end
		S.PlayerDataService.Update(player, function(d)
			d.Upgrades = { Backpack = 7, Stealth = 5, Stamina = 5 }
		end)
		S.InventoryService.RefreshCapacity(player)
		S.MovementService.RefreshStats(player)
		S.ProgressionService.Sync(player)
		return "Upgrades maxed"
	end,
	resetprofile = function(player)
		if not profileEditsAllowed(player) then
			return "Refused: live data"
		end
		S.PlayerDataService.ResetProfile(player)
		return "Profile reset"
	end,
}

local function run(player: Player, text: string)
	if not AdminService.IsAdmin(player) then
		Net.LogSuspicious(player, "admin command without permission")
		return
	end
	local parts = string.split(text, " ")
	local name = string.lower(table.remove(parts, 1) or "")
	local fn = commands[name]
	if not fn then
		local names = {}
		for k in commands do
			table.insert(names, k)
		end
		table.sort(names)
		Net.Notify(player, "Commands: " .. table.concat(names, ", "), "info")
		return
	end
	local ok, result = pcall(fn, player, parts)
	Net.Notify(player, "[Dev] " .. (ok and result or ("error: " .. tostring(result))), "info")
end

function AdminService.Start()
	local function hook(player: Player)
		player:SetAttribute(Constants.Attr.Admin, AdminService.IsAdmin(player))
		player.Chatted:Connect(function(msg)
			if string.sub(msg, 1, #GameConfig.Admin.ChatPrefix) == GameConfig.Admin.ChatPrefix then
				run(player, string.sub(msg, #GameConfig.Admin.ChatPrefix + 1))
			end
		end)
	end
	Players.PlayerAdded:Connect(hook)
	for _, p in Players:GetPlayers() do
		hook(p)
	end
	Net.On("AdminCommand", function(player, text)
		if typeof(text) == "string" and #text <= 100 then
			run(player, text)
		end
	end)
end

return AdminService
