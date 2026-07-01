--!strict
-- Server-authoritative weighted channel (PRD §5, §10.3, §4). The client only ever fires
-- Remotes.ChannelRequest with no arguments; every roll, cooldown check, luck calc, and
-- pity adjustment happens here. ChannelResult carries the roll-specific flavor payload
-- (for the Reveal popup + recent feed); PlayerSync.Push carries the state update.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Players = game:GetService("Players")

local RarityLadder = require(ReplicatedStorage.Shared.RarityLadder)
local EssenceDefs = require(ReplicatedStorage.Shared.EssenceDefs)
local Config = require(ReplicatedStorage.Shared.Config)

local PlayerDataService = require(ServerScriptService.Services.PlayerDataService)
local InventoryService = require(ServerScriptService.Services.InventoryService)
local RemoteGuard = require(ServerScriptService.Services.RemoteGuard)
local PlayerSync = require(ServerScriptService.Services.PlayerSync)

local Remotes = ReplicatedStorage.Remotes
local ChannelRequest = Remotes.ChannelRequest :: RemoteEvent
local ChannelResult = Remotes.ChannelResult :: RemoteEvent

local RollService = {}

-- In-memory only - cooldown is short-lived and doesn't need to survive a rejoin.
local lastRollAt: { [Player]: number } = {}

-- Relative-weight random pick: bigger `weight` wins more often. Weights don't need to sum
-- to 1 - this just does a standard cumulative-weight draw.
local function weightedPick(items: { any }, weightOf: (any) -> number): any
	local totalWeight = 0
	for _, item in items do
		totalWeight += weightOf(item)
	end
	if totalWeight <= 0 then
		return nil
	end
	local roll = math.random() * totalWeight
	local cumulative = 0
	for _, item in items do
		cumulative += weightOf(item)
		if roll <= cumulative then
			return item
		end
	end
	return items[#items]
end

-- Odds denominator shrinks as luck rises (Config.LuckCurve); weight is its inverse so a
-- smaller effective denominator (rarer-friendly) means a bigger slice of the roll.
local function tierWeight(tier: RarityLadder.RarityTier, effectiveLuck: number): number
	local effectiveOdds = tier.baseOdds / (1 + effectiveLuck / Config.LuckCurve.luckDivisor)
	effectiveOdds = math.max(effectiveOdds, 1)
	return 1 / effectiveOdds
end

local function pickRarity(effectiveLuck: number, forceUncommonPlus: boolean): RarityLadder.RarityTier?
	local candidates: { RarityLadder.RarityTier } = {}
	for _, tier in RarityLadder.Tiers do
		local isCommon = tier.name == "Common"
		local hasEssences = EssenceDefs.ByRarity[tier.name] ~= nil
		if hasEssences and not (forceUncommonPlus and isCommon) then
			table.insert(candidates, tier)
		end
	end
	return weightedPick(candidates, function(tier)
		return tierWeight(tier, effectiveLuck)
	end)
end

local function pickEssence(tierName: string): EssenceDefs.EssenceDef?
	local pool = EssenceDefs.ByRarity[tierName]
	if pool == nil then
		return nil
	end
	return weightedPick(pool, function(def)
		return 1 / def.baseOdds
	end)
end

local function isRareOrAbove(rarityName: string): boolean
	return RarityLadder.Get(rarityName).order >= RarityLadder.Get("Rare").order
end

local function rejectRoll(player: Player, reason: string, cooldownRemaining: number?)
	ChannelResult:FireClient(player, {
		ok = false,
		reason = reason,
		cooldownRemaining = cooldownRemaining,
	})
end

-- Rolls once for `player`, exactly as if they'd fired ChannelRequest themselves - same
-- cooldown/pity/luck rules apply. Public so MonetizationService's Auto-Roll scheduler can
-- call it directly without going through a remote (PRD §2: AFK play uses this same path,
-- it isn't a separate ruleset).
function RollService.PerformRoll(player: Player)
	local profile = PlayerDataService.GetProfile(player)
	if profile == nil or not profile:IsActive() then
		rejectRoll(player, "not_loaded")
		return
	end

	local now = os.clock()
	local last = lastRollAt[player]
	local cooldown = Config.Channel.cooldownSeconds
	if last ~= nil and now - last < cooldown then
		rejectRoll(player, "cooldown", cooldown - (now - last))
		return
	end
	lastRollAt[player] = now

	local data = profile.Data
	local breakdown = PlayerSync.ComputeLuckBreakdown(data)

	local rollIndex = data.totalRolls + 1
	local effectiveLuck = breakdown.total
	if rollIndex % Config.Pity.luckDoubleCadence == 0 then
		effectiveLuck = effectiveLuck * Config.Pity.luckDoubleMultiplier
	end
	-- 2x Luck gamepass (PRD §5's one sanctioned multiplier exception, §9). Read straight
	-- off the cached, MonetizationService-validated flag - RollService never calls
	-- MarketplaceService itself, and never requires MonetizationService (that would create
	-- a require cycle, since MonetizationService's Auto-Roll scheduler calls back into
	-- RollService.PerformRoll).
	if data.gamepasses.DoubleLuck then
		effectiveLuck = effectiveLuck * Config.Monetization.doubleLuckMultiplier
	end

	-- Soft pity (§4): once we've gone too long without a Rare+, floor this roll (and every
	-- roll after it) at Uncommon+ until a Rare+ finally lands and resets the counter.
	local forceUncommonPlus = data.rollsSinceRare >= Config.Pity.guaranteedUncommonPlusEvery

	local tier = pickRarity(effectiveLuck, forceUncommonPlus)
	if tier == nil then
		-- No essences defined for any eligible tier - never let a bad roll wedge the
		-- player's cooldown forever.
		lastRollAt[player] = nil
		rejectRoll(player, "no_essences_available")
		return
	end

	local def = pickEssence(tier.name)
	assert(def ~= nil, `RollService: rarity tier "{tier.name}" chosen with no essence in its pool`)

	data.totalRolls = rollIndex
	if isRareOrAbove(def.rarity) then
		data.rollsSinceRare = 0
	else
		data.rollsSinceRare += 1
	end

	local isNew, count = InventoryService.GrantEssence(player, def.id)

	ChannelResult:FireClient(player, {
		ok = true,
		essenceId = def.id,
		displayName = def.displayName,
		rarity = def.rarity,
		isNew = isNew,
		count = count,
	})
	PlayerSync.Push(player, profile)
end

RemoteGuard.Protect(ChannelRequest, { maxTokens = 5, refillPerSecond = 1 }, RollService.PerformRoll)

Players.PlayerRemoving:Connect(function(player: Player)
	lastRollAt[player] = nil
end)

return RollService
