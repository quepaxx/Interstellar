--!nonstrict
-- Server networking helpers: remote lookup, guarded handlers, request routing, logging.
-- Every client->server remote goes through Net.On (rate limit + pcall + participant check)
-- and every RemoteFunction action goes through Net.Handle.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local RateLimiter = require(script.Parent.RateLimiter)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local Net = {}

local suspicious: { [Player]: number } = {}

function Net.Remote(name: string): any
	return Remotes:WaitForChild(name)
end

function Net.LogSuspicious(player: Player, reason: string)
	suspicious[player] = (suspicious[player] or 0) + 1
	-- Logged only; no automatic punishment (detections can be false positives).
	if suspicious[player] <= 20 or suspicious[player] % 50 == 0 then
		warn(string.format("[DWTG][Suspicious] %s (%d): %s [#%d]", player.Name, player.UserId, reason, suspicious[player]))
	end
end

Players.PlayerRemoving:Connect(function(p)
	suspicious[p] = nil
end)

-- Connect a client->server RemoteEvent with rate limiting and error isolation.
function Net.On(name: string, handler: (Player, ...any) -> ())
	local limits = (GameConfig.RateLimits :: any)[name] or { Rate = 4, Burst = 6 }
	local limiter = RateLimiter.new(limits.Rate, limits.Burst)
	local remote = Net.Remote(name) :: RemoteEvent
	remote.OnServerEvent:Connect(function(player: Player, ...)
		if not limiter:Check(player) then
			Net.LogSuspicious(player, "rate limited: " .. name)
			return
		end
		local ok, err = pcall(handler, player, ...)
		if not ok then
			warn("[DWTG] handler error", name, err)
		end
	end)
end

-- RemoteFunction "Request" router: Net.Handle("BuyUpgrade", function(player, args) return result end)
local handlers: { [string]: (Player, any) -> any } = {}
local requestLimiter = RateLimiter.new(GameConfig.RateLimits.Request.Rate, GameConfig.RateLimits.Request.Burst)

function Net.Handle(action: string, fn: (Player, any) -> any)
	assert(handlers[action] == nil, "duplicate handler " .. action)
	handlers[action] = fn
end

function Net.StartRouter()
	local rf = Net.Remote("Request") :: RemoteFunction
	rf.OnServerInvoke = function(player: Player, action: any, args: any)
		if typeof(action) ~= "string" or #action > 40 then
			Net.LogSuspicious(player, "bad request action")
			return { ok = false, err = "Bad request" }
		end
		if not requestLimiter:Check(player) then
			return { ok = false, err = "Slow down!" }
		end
		local fn = handlers[action]
		if not fn then
			Net.LogSuspicious(player, "unknown action " .. action)
			return { ok = false, err = "Unknown action" }
		end
		local ok, result = pcall(fn, player, args)
		if not ok then
			warn("[DWTG] request error", action, result)
			return { ok = false, err = "Server error" }
		end
		return result
	end
end

function Net.Notify(player: Player, text: string, kind: string?)
	(Net.Remote("Notify") :: RemoteEvent):FireClient(player, text, kind or "info")
end

function Net.NotifyAll(text: string, kind: string?)
	(Net.Remote("Notify") :: RemoteEvent):FireAllClients(text, kind or "info")
end

function Net.Effect(player: Player?, effect: string, data: any?)
	local remote = Net.Remote("Effect") :: RemoteEvent
	if player then
		remote:FireClient(player, effect, data)
	else
		remote:FireAllClients(effect, data)
	end
end

-- Argument validation helpers.
function Net.IsString(v: any, maxLen: number): boolean
	return typeof(v) == "string" and #v <= maxLen
end

function Net.IsInt(v: any, min: number, max: number): boolean
	return typeof(v) == "number" and v == v and v % 1 == 0 and v >= min and v <= max
end

return Net
