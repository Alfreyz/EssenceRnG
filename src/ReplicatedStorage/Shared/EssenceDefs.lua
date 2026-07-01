--!strict
-- Server-side source of truth for essence types (PRD §3.2). Read-only data; RollService,
-- InventoryService, and FusionService all key off `id`. Add new essences by appending —
-- never reuse or renumber an `id` once it has shipped (it's the DataStore key).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RarityLadder = require(ReplicatedStorage.Shared.RarityLadder)
local Config = require(ReplicatedStorage.Shared.Config)

export type EmitterRecipe = {
	preset: string, -- name an AuraController preset knows how to build (Stage 1+)
	rate: number,
}

export type EssenceAura = {
	coreColor: Color3,
	emitters: { EmitterRecipe },
}

export type EssenceDef = {
	id: string,
	displayName: string,
	rarity: string, -- indexes into RarityLadder
	baseOdds: number, -- 1 in N at base luck (seeded from the rarity tier; RollService owns final weighting)
	trait: { luck: number },
	tags: { string }, -- for fusion tag-merge
	fusionDepth: number, -- base essences are always 0
	shardValue: number, -- dismantle yield
	aura: EssenceAura,
}

local EssenceDefs = {}

-- Raw defs. `aura.coreColor` is filled in below from RarityLadder so rarity color is
-- never hard-coded twice (PRD §4).
local RAW: { EssenceDef } = {
	-- Common
	{
		id = "ember_mote",
		displayName = "Ember Mote",
		rarity = "Common",
		baseOdds = 2,
		trait = { luck = 1 },
		tags = { "fire" },
		fusionDepth = 0,
		shardValue = 0, -- seeded from Config.ShardYieldByRarity below
		aura = { coreColor = Color3.new(), emitters = { { preset = "spark", rate = 8 } } },
	},
	{
		id = "dew_drop",
		displayName = "Dew Drop",
		rarity = "Common",
		baseOdds = 2,
		trait = { luck = 1 },
		tags = { "water" },
		fusionDepth = 0,
		shardValue = 0, -- seeded from Config.ShardYieldByRarity below
		aura = { coreColor = Color3.new(), emitters = { { preset = "droplet", rate = 8 } } },
	},
	{
		id = "pebble_wisp",
		displayName = "Pebble Wisp",
		rarity = "Common",
		baseOdds = 2,
		trait = { luck = 1 },
		tags = { "earth" },
		fusionDepth = 0,
		shardValue = 0, -- seeded from Config.ShardYieldByRarity below
		aura = { coreColor = Color3.new(), emitters = { { preset = "dust", rate = 8 } } },
	},

	-- Uncommon
	{
		id = "verdant_sprout",
		displayName = "Verdant Sprout",
		rarity = "Uncommon",
		baseOdds = 8,
		trait = { luck = 5 },
		tags = { "nature" },
		fusionDepth = 0,
		shardValue = 0, -- seeded from Config.ShardYieldByRarity below
		aura = { coreColor = Color3.new(), emitters = { { preset = "leaf", rate = 12 } } },
	},
	{
		id = "storm_fleck",
		displayName = "Storm Fleck",
		rarity = "Uncommon",
		baseOdds = 8,
		trait = { luck = 5 },
		tags = { "air" },
		fusionDepth = 0,
		shardValue = 0, -- seeded from Config.ShardYieldByRarity below
		aura = { coreColor = Color3.new(), emitters = { { preset = "static", rate = 12 } } },
	},
	{
		id = "sand_glimmer",
		displayName = "Sand Glimmer",
		rarity = "Uncommon",
		baseOdds = 8,
		trait = { luck = 5 },
		tags = { "earth" },
		fusionDepth = 0,
		shardValue = 0, -- seeded from Config.ShardYieldByRarity below
		aura = { coreColor = Color3.new(), emitters = { { preset = "shimmer", rate = 12 } } },
	},

	-- Rare
	{
		id = "tide_wisp",
		displayName = "Tide Wisp",
		rarity = "Rare",
		baseOdds = 50,
		trait = { luck = 25 },
		tags = { "water" },
		fusionDepth = 0,
		shardValue = 0, -- seeded from Config.ShardYieldByRarity below
		aura = { coreColor = Color3.new(), emitters = { { preset = "wave", rate = 18 } } },
	},
	{
		id = "frost_shard",
		displayName = "Frost Shard",
		rarity = "Rare",
		baseOdds = 50,
		trait = { luck = 25 },
		tags = { "ice" },
		fusionDepth = 0,
		shardValue = 0, -- seeded from Config.ShardYieldByRarity below
		aura = { coreColor = Color3.new(), emitters = { { preset = "crystal", rate = 18 } } },
	},

	-- Epic
	{
		id = "void_bloom",
		displayName = "Void Bloom",
		rarity = "Epic",
		baseOdds = 500,
		trait = { luck = 120 },
		tags = { "void" },
		fusionDepth = 0,
		shardValue = 0, -- seeded from Config.ShardYieldByRarity below
		aura = { coreColor = Color3.new(), emitters = { { preset = "voidswirl", rate = 24 } } },
	},
	{
		id = "solar_flare",
		displayName = "Solar Flare",
		rarity = "Epic",
		baseOdds = 500,
		trait = { luck = 120 },
		tags = { "fire" },
		fusionDepth = 0,
		shardValue = 0, -- seeded from Config.ShardYieldByRarity below
		aura = { coreColor = Color3.new(), emitters = { { preset = "flare", rate = 24 } } },
	},

	-- Legendary
	{
		id = "starforged_core",
		displayName = "Starforged Core",
		rarity = "Legendary",
		baseOdds = 5000,
		trait = { luck = 600 },
		tags = { "cosmic" },
		fusionDepth = 0,
		shardValue = 0, -- seeded from Config.ShardYieldByRarity below
		aura = { coreColor = Color3.new(), emitters = { { preset = "starcore", rate = 32 } } },
	},
	{
		id = "aurora_veil",
		displayName = "Aurora Veil",
		rarity = "Legendary",
		baseOdds = 5000,
		trait = { luck = 600 },
		tags = { "light" },
		fusionDepth = 0,
		shardValue = 0, -- seeded from Config.ShardYieldByRarity below
		aura = { coreColor = Color3.new(), emitters = { { preset = "aurora", rate = 32 } } },
	},
}

for _, def in RAW do
	def.aura.coreColor = RarityLadder.GetColor(def.rarity)
	def.shardValue = Config.ShardYieldByRarity[def.rarity]
end

local BY_ID: { [string]: EssenceDef } = {}
for _, def in RAW do
	assert(BY_ID[def.id] == nil, `EssenceDefs: duplicate id "{def.id}"`)
	BY_ID[def.id] = def
end

local BY_RARITY: { [string]: { EssenceDef } } = {}
for _, def in RAW do
	local bucket = BY_RARITY[def.rarity]
	if bucket == nil then
		bucket = {}
		BY_RARITY[def.rarity] = bucket
	end
	table.insert(bucket, def)
end

-- Ordered list, declaration order preserved. Do not mutate.
EssenceDefs.All = RAW
EssenceDefs.ById = BY_ID
-- Grouped for weighted-tier rolling (RollService) - nil for any rarity with no defs yet.
EssenceDefs.ByRarity = BY_RARITY

function EssenceDefs.Get(id: string): EssenceDef
	local def = BY_ID[id]
	assert(def ~= nil, `EssenceDefs: unknown essence id "{id}"`)
	return def
end

return EssenceDefs
