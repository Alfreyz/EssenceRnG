--!strict
-- Single source of truth for rarity tiers: color (UI + particles) and base odds (RollService).
-- Open-ended by design (PRD §4) — add a new tier here and everything downstream picks it up.

export type RarityTier = {
	name: string,
	order: number, -- 1 = most common, increases with rarity
	color: Color3,
	animated: boolean, -- true = tier should cycle/rainbow instead of using a flat color
	baseOdds: number, -- denominator: "1 in baseOdds" at zero total luck
}

local RarityLadder = {}

-- Ordered Common -> Transcendent. Index in this array doubles as roll-table order;
-- keep ascending by rarity when appending new tiers.
local TIERS: { RarityTier } = {
	{ name = "Common", order = 1, color = Color3.fromHex("#9aa3b2"), animated = false, baseOdds = 2 },
	{ name = "Uncommon", order = 2, color = Color3.fromHex("#3ddc84"), animated = false, baseOdds = 8 },
	{ name = "Rare", order = 3, color = Color3.fromHex("#3da5ff"), animated = false, baseOdds = 50 },
	{ name = "Epic", order = 4, color = Color3.fromHex("#b15cff"), animated = false, baseOdds = 500 },
	{ name = "Legendary", order = 5, color = Color3.fromHex("#ffb83d"), animated = false, baseOdds = 5000 },
	{ name = "Mythic", order = 6, color = Color3.fromHex("#ff4d6d"), animated = false, baseOdds = 100000 },
	{ name = "Transcendent", order = 7, color = Color3.fromHex("#37e0e8"), animated = true, baseOdds = 1000000 },
}

local BY_NAME: { [string]: RarityTier } = {}
for _, tier in TIERS do
	BY_NAME[tier.name] = tier
end

-- Ordered list, Common first. Do not mutate.
RarityLadder.Tiers = TIERS

function RarityLadder.Get(name: string): RarityTier
	local tier = BY_NAME[name]
	assert(tier ~= nil, `RarityLadder: unknown rarity "{name}"`)
	return tier
end

function RarityLadder.GetColor(name: string): Color3
	return RarityLadder.Get(name).color
end

function RarityLadder.GetBaseOdds(name: string): number
	return RarityLadder.Get(name).baseOdds
end

-- Returns the higher-rarity of the two tier names (used by FusionService's rarityFloor rule, §7).
function RarityLadder.Higher(nameA: string, nameB: string): string
	local a, b = RarityLadder.Get(nameA), RarityLadder.Get(nameB)
	return if a.order >= b.order then a.name else b.name
end

return RarityLadder
