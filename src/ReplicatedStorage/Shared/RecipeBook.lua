--!strict
-- Curated named fusions (PRD §7.5): "a curated RecipeBook overrides special pairs into
-- named essences." A recipe only overrides identity (id/displayName) and optionally aura
-- color - rarity/luck/tags/fusionDepth/shardValue are still computed by FusionService's
-- Fuse() rule the same way an uncurated hybrid would be, EXCEPT where `rarityOverride` is
-- explicitly set, which is reserved for special "breakthrough" discoveries.

local RecipeBook = {}

export type Recipe = {
	id: string,
	displayName: string,
	auraColor: Color3?,
	-- Escalates the result beyond rarityFloor(a, b) - used sparingly, e.g. to make a
	-- specific curated combo of two Epics reachable at Mythic so the firstMythic
	-- ascension milestone (Config.Ascension.ranks) has an actual path to it pre-Stage-4.
	rarityOverride: string?,
}

-- Sorted, joined with "+" so fusing in either order (Fuse(a, b) or Fuse(b, a)) hits the
-- same recipe. Exported so FusionService uses the exact same key scheme for hybrid ids.
function RecipeBook.PairKey(idA: string, idB: string): string
	if idA < idB then
		return idA .. "+" .. idB
	end
	return idB .. "+" .. idA
end

local RECIPES: { [string]: Recipe } = {}

local function register(idA: string, idB: string, recipe: Recipe)
	RECIPES[RecipeBook.PairKey(idA, idB)] = recipe
end

-- water + fire = Steamveil (PRD §7.5's own example, verbatim).
register("dew_drop", "ember_mote", { id = "steamveil", displayName = "Steamveil" })
register("pebble_wisp", "ember_mote", { id = "magma_shard", displayName = "Magma Shard" })
register("storm_fleck", "dew_drop", { id = "mist_wraith", displayName = "Mist Wraith" })
register("frost_shard", "solar_flare", { id = "thermal_fracture", displayName = "Thermal Fracture" })
register("verdant_sprout", "tide_wisp", { id = "bloomtide", displayName = "Bloomtide" })

-- Breakthrough recipe: two Epics fused into a curated Mythic. Named/curated results are
-- allowed to escalate past rarityFloor (PRD §1: "fuse what you find to discover the
-- impossible") - this is the one recipe that does, giving the firstMythic Ascension
-- milestone a real path without requiring a pre-authored Mythic base essence.
register("solar_flare", "void_bloom", {
	id = "eclipse_heart",
	displayName = "Eclipse Heart",
	rarityOverride = "Mythic",
})

-- Only ever consulted by FusionService at fuse-time (to decide the result's id/displayName/
-- rarity). The materialized result - named or not - is stored in the player's own
-- `fusedDefs` afterward, so nothing needs to re-derive a named result from its id alone.
function RecipeBook.Lookup(idA: string, idB: string): Recipe?
	return RECIPES[RecipeBook.PairKey(idA, idB)]
end

return RecipeBook
