--!strict
-- Every balance dial in the game (PRD §13). Nothing here is final — these are labeled
-- starting values to build against; retune with real data once Stage 1+ is playable.
-- RarityLadder owns colors + base odds; this module owns everything else that's tunable.

local Config = {}

-- === Channel (Stage 1: RollService) ===
Config.Channel = {
	-- Seconds between channels for a player with no Quick Channel gamepass.
	cooldownSeconds = 3,
}

-- === Luck -> odds weighting curve (Stage 1: RollService) ===
-- RollService turns `totalLuck` (PRD §5) into a shift on the base per-rarity odds using
-- these params. Exact curve shape is intentionally left to RollService; these are the
-- tunable inputs so the formula never hard-codes a magic number.
Config.LuckCurve = {
	-- Odds denominator shrinks as totalLuck rises: effectiveOdds = baseOdds / (1 + totalLuck / luckDivisor).
	-- Smaller divisor = luck matters more per point.
	luckDivisor = 100,
}

-- === Pity (PRD §4 — required, not optional) ===
Config.Pity = {
	-- Guarantee an Uncommon-or-above at least once every N rolls.
	guaranteedUncommonPlusEvery = 50,
	-- Every Nth roll gets a temporary luck multiplier applied before weighting.
	luckDoubleCadence = 10,
	luckDoubleMultiplier = 2,
}

-- === Dismantle shard yield per rarity (PRD §13) ===
-- Canonical per-rarity yield. EssenceDefs seeds each essence's `shardValue` from this table
-- so a yield never needs to be typed twice.
Config.ShardYieldByRarity = {
	Common = 1,
	Uncommon = 3,
	Rare = 10,
	Epic = 40,
	Legendary = 150,
	Mythic = 600,
	Transcendent = 2500,
}

-- === Luck Level (PRD §5) ===
local LUCK_LEVEL_BASE_COST = 10
local LUCK_LEVEL_COST_GROWTH = 1.15 -- cost(level) = baseCost * costGrowth^level, rounded up

Config.LuckLevel = {
	baseCost = LUCK_LEVEL_BASE_COST,
	costGrowth = LUCK_LEVEL_COST_GROWTH,

	-- Shard cost to raise Luck Level from `level` to `level + 1`. Single-sourced here so
	-- the server (spend validation) and client (button label) never compute it twice.
	costFor = function(level: number): number
		return math.ceil(LUCK_LEVEL_BASE_COST * LUCK_LEVEL_COST_GROWTH ^ level)
	end,

	-- Luck Level cap for a given ascensionRank. RANK NUMBERING (settled): `ascensionRank`
	-- is 0-indexed and never resets - 0 means "never ascended" and is a real, displayed
	-- state ("Rank 0"), not a placeholder for PRD §5's "R1". Completing the Nth milestone in
	-- Config.Ascension.ranks sets ascensionRank = N. This gives caps of 10/20/30/... for
	-- ascensionRank 0/1/2/..., matching the cap PROGRESSION PRD §5 describes - it's keyed to
	-- "ascensions completed" rather than literally reusing the R1/R2/R3 labels from the
	-- PRD's illustrative example. Chosen over shifting to 1-indexed because Stage 2 already
	-- shipped and was verified with a cap of 10 at the pre-ascension baseline.
	capForAscensionRank = function(ascensionRank: number): number
		return (ascensionRank + 1) * 10
	end,
}

-- === Fusion (PRD §7 — single constants, raise later only if balance holds) ===
Config.Fusion = {
	-- Base essence = depth 0. depth 2 result can no longer be used as a fusion input.
	maxFusionDepth = 2,
	-- Hard cap on a fused essence's trait.luck (sum of parents, capped). Mandatory —
	-- without this fusion trivializes the luck model.
	luckFuseCap = 5000,
}

-- === Ascension (PRD §8) ===
-- Milestone-gated ranks. AscensionService (Stage 3) validates `milestoneType` +
-- `milestoneValue` server-side before granting `luckBonus` and raising the Luck Level cap
-- (see Config.LuckLevel.capForAscensionRank).
Config.Ascension = {
	ranks = {
		{ rank = 1, milestoneType = "firstMythic", milestoneValue = 1, luckBonus = 50 },
		{ rank = 2, milestoneType = "indexPercent", milestoneValue = 0.4, luckBonus = 100 },
		{ rank = 3, milestoneType = "indexPercent", milestoneValue = 0.6, luckBonus = 200 },
	},
}

-- === Monetization (PRD §9 — server-validated via MarketplaceService) ===
-- Gamepass IDs are 0 until the owner creates them in Studio's Monetization tab and pastes
-- the real ids in here. MonetizationService treats id <= 0 as "not configured" and always
-- resolves ownership to false for it, rather than calling MarketplaceService with a bogus id.
Config.Monetization = {
	gamePassIds = {
		AutoRoll = 0,
		DoubleLuck = 0,
	},
	-- The one sanctioned exception to "additive only" (PRD §5): a flat multiplier applied
	-- to effective luck at roll time for 2x Luck owners, on top of the additive total.
	doubleLuckMultiplier = 2,
}

return Config
