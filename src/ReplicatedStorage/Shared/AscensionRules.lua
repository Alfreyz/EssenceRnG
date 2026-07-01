--!strict
-- Pure milestone-check logic for Ascension (PRD §8), shared so both PlayerSync (progress
-- display) and AscensionService (server-side grant validation) use the exact same rule -
-- a display that disagrees with what the server will actually validate is worse than no
-- display at all. Depends only on other Shared modules, never on a service, so both sides
-- of the dependency chain can require it without a cycle.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RarityLadder = require(ReplicatedStorage.Shared.RarityLadder)
local EssenceDefs = require(ReplicatedStorage.Shared.EssenceDefs)
local EssenceRegistry = require(ReplicatedStorage.Shared.EssenceRegistry)
local Config = require(ReplicatedStorage.Shared.Config)

local AscensionRules = {}

export type IndexEntry = { count: number, firstSeen: number, fav: boolean }
export type FusedDefs = { [string]: EssenceDefs.EssenceDef }

export type MilestoneProgress = {
	rank: number,
	milestoneType: string,
	milestoneValue: number,
	luckBonus: number,
	progress: number, -- 0..1
	met: boolean,
}

-- Count of owned essences at Mythic rarity or above, including fusion results.
local function countMythicPlus(index: { [string]: IndexEntry }, fusedDefs: FusedDefs): number
	local mythicOrder = RarityLadder.Get("Mythic").order
	local count = 0
	for essenceId in index do
		local def = EssenceRegistry.Resolve(essenceId, fusedDefs)
		if def ~= nil and RarityLadder.Get(def.rarity).order >= mythicOrder then
			count += 1
		end
	end
	return count
end

-- Discovered fraction of the STATIC catalog only (base EssenceDefs). Fusion results are
-- excluded from both sides of the ratio since the hybrid space is open-ended by design
-- (PRD §7.5) - an unbounded denominator would make "60% discovered" meaningless.
local function staticDiscoveredFraction(index: { [string]: IndexEntry }): number
	local total = #EssenceDefs.All
	if total == 0 then
		return 0
	end
	local discovered = 0
	for essenceId in index do
		if EssenceDefs.ById[essenceId] ~= nil then
			discovered += 1
		end
	end
	return discovered / total
end

-- Progress (0..1) toward `rankDef`'s milestone, given the player's current index.
local function progressFor(rankDef: { milestoneType: string, milestoneValue: number }, index, fusedDefs): number
	if rankDef.milestoneType == "firstMythic" then
		return math.min(1, countMythicPlus(index, fusedDefs) / rankDef.milestoneValue)
	end
	-- "indexPercent"
	return math.min(1, staticDiscoveredFraction(index) / rankDef.milestoneValue)
end

-- The next rank the player hasn't reached yet, or nil if every configured rank is done.
function AscensionRules.NextRankDef(ascensionRank: number)
	return Config.Ascension.ranks[ascensionRank + 1]
end

function AscensionRules.ComputeProgress(
	ascensionRank: number,
	index: { [string]: IndexEntry },
	fusedDefs: FusedDefs
): MilestoneProgress?
	local nextRank = AscensionRules.NextRankDef(ascensionRank)
	if nextRank == nil then
		return nil
	end
	local progress = progressFor(nextRank, index, fusedDefs)
	return {
		rank = nextRank.rank,
		milestoneType = nextRank.milestoneType,
		milestoneValue = nextRank.milestoneValue,
		luckBonus = nextRank.luckBonus,
		progress = progress,
		met = progress >= 1,
	}
end

return AscensionRules
