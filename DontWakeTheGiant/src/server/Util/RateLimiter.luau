--!strict
-- Token-bucket rate limiter keyed by player. Used on every client->server remote.

local Players = game:GetService("Players")

local RateLimiter = {}
RateLimiter.__index = RateLimiter

type Bucket = { tokens: number, last: number, warned: number }

function RateLimiter.new(rate: number, burst: number)
	local self = setmetatable({
		rate = rate,
		burst = burst,
		buckets = {} :: { [Player]: Bucket },
	}, RateLimiter)
	Players.PlayerRemoving:Connect(function(p)
		self.buckets[p] = nil
	end)
	return self
end

-- Returns true if the request is allowed.
function RateLimiter:Check(player: Player): boolean
	local now = os.clock()
	local b = self.buckets[player]
	if not b then
		b = { tokens = self.burst, last = now, warned = 0 }
		self.buckets[player] = b
	end
	b.tokens = math.min(self.burst, b.tokens + (now - b.last) * self.rate)
	b.last = now
	if b.tokens >= 1 then
		b.tokens -= 1
		return true
	end
	return false
end

return RateLimiter
