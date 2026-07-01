--!strict
-- Middleware every RemoteEvent goes through (PRD §10.3). Applies a per-player token-bucket
-- rate limit and an optional argument sanity check before the real handler ever runs.
-- Never wire a remote straight to gameplay logic - always go through RemoteGuard.Protect.

local Players = game:GetService("Players")

export type ProtectOptions = {
	maxTokens: number, -- burst allowance
	refillPerSecond: number, -- tokens regenerated per second
	validate: ((player: Player, ...any) -> boolean)?, -- return false to silently drop the call
}

local RemoteGuard = {}

type Bucket = { tokens: number, lastRefill: number }
local buckets: { [RemoteEvent]: { [Player]: Bucket } } = {}

local function takeToken(remote: RemoteEvent, player: Player, options: ProtectOptions): boolean
	local remoteBuckets = buckets[remote]
	if remoteBuckets == nil then
		remoteBuckets = {}
		buckets[remote] = remoteBuckets
	end

	local now = os.clock()
	local bucket = remoteBuckets[player]
	if bucket == nil then
		bucket = { tokens = options.maxTokens, lastRefill = now }
		remoteBuckets[player] = bucket
	end

	local elapsed = now - bucket.lastRefill
	bucket.tokens = math.min(options.maxTokens, bucket.tokens + elapsed * options.refillPerSecond)
	bucket.lastRefill = now

	if bucket.tokens < 1 then
		return false
	end

	bucket.tokens -= 1
	return true
end

-- Sanity predicates for use inside a `validate` callback - reject NaN/inf/oversized input.
function RemoteGuard.IsFiniteNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

function RemoteGuard.IsSafeString(value: any, maxLength: number): boolean
	return type(value) == "string" and #value <= maxLength
end

-- Wraps `handler` so it only runs once the calling player clears the rate limit and
-- (optionally) argument validation. Calls that fail either check are dropped silently.
function RemoteGuard.Protect(remote: RemoteEvent, options: ProtectOptions, handler: (player: Player, ...any) -> ())
	remote.OnServerEvent:Connect(function(player: Player, ...)
		if not takeToken(remote, player, options) then
			return
		end
		if options.validate ~= nil and not options.validate(player, ...) then
			return
		end
		handler(player, ...)
	end)
end

Players.PlayerRemoving:Connect(function(player: Player)
	for _, remoteBuckets in buckets do
		remoteBuckets[player] = nil
	end
end)

return RemoteGuard
