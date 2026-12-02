--!nonstrict
-- Client-side cache of server state (read-only mirrors) + request helper.
-- Nothing here is authoritative: the server validates every request.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local ClientState = {}

ClientState.Player = Players.LocalPlayer
ClientState.GameState = ReplicatedStorage:WaitForChild("GameState") :: Configuration
ClientState.Profile = { Loaded = false } :: any
ClientState.Inventory = {} :: { any }
ClientState.ProfileChanged = Signal.new()
ClientState.InventoryChanged = Signal.new()
ClientState.Store = nil :: any

function ClientState.Remote(name: string): any
	return Remotes:WaitForChild(name)
end

-- Invoke the server router; always returns a table ({ ok = false, err = ... } on failure).
function ClientState.Request(action: string, args: any?): any
	local ok, result = pcall(function()
		return (Remotes:WaitForChild("Request") :: RemoteFunction):InvokeServer(action, args)
	end)
	if not ok or type(result) ~= "table" then
		return { ok = false, err = "Connection problem" }
	end
	return result
end

function ClientState.Fire(remoteName: string, ...: any)
	(Remotes:WaitForChild(remoteName) :: RemoteEvent):FireServer(...)
end

function ClientState.RoundState(): string
	return ClientState.GameState:GetAttribute("RoundState") or "WaitingForPlayers"
end

function ClientState.IsActiveRound(): boolean
	local st = ClientState.RoundState()
	return st == "MonsterSleeping" or st == "MonsterAlert" or st == "MonsterAwake" or st == "FinalEscape"
end

function ClientState.IsPlaying(): boolean
	local p = ClientState.Player
	return p:GetAttribute("Participant") == true and p:GetAttribute("Eliminated") ~= true
end

function ClientState.Start()
	ClientState.Remote("ProfileUpdated").OnClientEvent:Connect(function(snapshot)
		if type(snapshot) == "table" then
			ClientState.Profile = snapshot
			ClientState.ProfileChanged:Fire(snapshot)
		end
	end)
	ClientState.Remote("InventoryUpdated").OnClientEvent:Connect(function(items)
		if type(items) == "table" then
			ClientState.Inventory = items
			ClientState.InventoryChanged:Fire(items)
		end
	end)
	task.spawn(function()
		local snap = ClientState.Request("GetProfile")
		if snap and snap.Loaded ~= nil and not ClientState.Profile.Loaded then
			ClientState.Profile = snap
			ClientState.ProfileChanged:Fire(snap)
		end
	end)
end

return ClientState
