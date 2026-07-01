--!strict
-- Fusion Station (PRD §7) — the biggest balance risk per the PRD, so every rule is
-- server-validated; the client only ever sends two essence ids it claims to own.
-- Two inputs -> one output, depth-capped at 2, curated RecipeBook overrides for named
-- results, tag-merge + capped luck sum otherwise.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local RarityLadder = require(ReplicatedStorage.Shared.RarityLadder)
local EssenceDefs = require(ReplicatedStorage.Shared.EssenceDefs)
local RecipeBook = require(ReplicatedStorage.Shared.RecipeBook)
local EssenceRegistry = require(ReplicatedStorage.Shared.EssenceRegistry)
local Config = require(ReplicatedStorage.Shared.Config)

local PlayerDataService = require(ServerScriptService.Services.PlayerDataService)
local InventoryService = require(ServerScriptService.Services.InventoryService)
local RemoteGuard = require(ServerScriptService.Services.RemoteGuard)
local PlayerSync = require(ServerScriptService.Services.PlayerSync)

local Remotes = ReplicatedStorage.Remotes
local FuseRequest = Remotes.FuseRequest :: RemoteEvent
local FusionResult = Remotes.FusionResult :: RemoteEvent
local ServerAnnouncement = Remotes.ServerAnnouncement :: RemoteEvent

local FusionService = {}

local function mergeTags(tagsA: { string }, tagsB: { string }): { string }
	local seen: { [string]: boolean } = {}
	local merged: { string } = {}
	for _, tag in tagsA do
		if not seen[tag] then
			seen[tag] = true
			table.insert(merged, tag)
		end
	end
	for _, tag in tagsB do
		if not seen[tag] then
			seen[tag] = true
			table.insert(merged, tag)
		end
	end
	return merged
end

-- The Fuse() rule from PRD §7, extended with id/displayName/aura so the result is a
-- complete, renderable EssenceDef and not just the stat fields the pseudocode shows.
-- `rarity = rarityFloor(a, b)` unless a curated recipe explicitly overrides it.
local function computeResult(a: EssenceDefs.EssenceDef, b: EssenceDefs.EssenceDef): EssenceDefs.EssenceDef
	local recipe = RecipeBook.Lookup(a.id, b.id)
	local rarity = (recipe and recipe.rarityOverride) or RarityLadder.Higher(a.rarity, b.rarity)
	local luck = math.min(Config.Fusion.luckFuseCap, a.trait.luck + b.trait.luck)
	local depth = math.max(a.fusionDepth, b.fusionDepth) + 1
	local tags = mergeTags(a.tags, b.tags)

	local id: string
	local displayName: string
	local coreColor: Color3
	if recipe ~= nil then
		id = recipe.id
		displayName = recipe.displayName
		coreColor = recipe.auraColor or RarityLadder.GetColor(rarity)
	else
		id = "hybrid:" .. RecipeBook.PairKey(a.id, b.id)
		displayName = `{a.displayName} × {b.displayName}`
		coreColor = RarityLadder.GetColor(rarity)
	end

	return {
		id = id,
		displayName = displayName,
		rarity = rarity,
		baseOdds = RarityLadder.GetBaseOdds(rarity), -- unused (fusion results are never rolled), kept for schema completeness
		trait = { luck = luck },
		tags = tags,
		fusionDepth = depth,
		shardValue = Config.ShardYieldByRarity[rarity],
		aura = {
			coreColor = coreColor,
			emitters = { a.aura.emitters[1] or b.aura.emitters[1] },
		},
	}
end

local function reject(player: Player, reason: string)
	FusionResult:FireClient(player, { ok = false, reason = reason })
end

local function handleFuseRequest(player: Player, idA: string, idB: string)
	local profile = PlayerDataService.GetProfile(player)
	if profile == nil then
		reject(player, "not_loaded")
		return
	end

	local data = profile.Data
	local defA = EssenceRegistry.Resolve(idA, data.fusedDefs)
	local defB = EssenceRegistry.Resolve(idB, data.fusedDefs)
	if defA == nil or defB == nil then
		reject(player, "unknown_essence")
		return
	end

	-- Depth cap (PRD §7.2): a depth-2 result can never be used as an input again.
	if defA.fusionDepth >= Config.Fusion.maxFusionDepth or defB.fusionDepth >= Config.Fusion.maxFusionDepth then
		reject(player, "depth_cap")
		return
	end

	-- Consumption rule (PRD §7.3): count >= 2 per distinct input so a spare always
	-- survives (this also protects the equipped copy - equipping never reserves a unit
	-- of count, so it's covered by the same invariant already enforced by Dismantle).
	-- Fusing a type with itself needs count >= 3 (two consumed, one left).
	local entryA = data.index[idA]
	if entryA == nil then
		reject(player, "insufficient_copies")
		return
	end

	if idA == idB then
		if entryA.count < 3 then
			reject(player, "insufficient_copies")
			return
		end
		entryA.count -= 2
	else
		local entryB = data.index[idB]
		if entryB == nil or entryA.count < 2 or entryB.count < 2 then
			reject(player, "insufficient_copies")
			return
		end
		entryA.count -= 1
		entryB.count -= 1
	end

	local result = computeResult(defA, defB)
	data.fusedDefs[result.id] = result

	local isNew, count = InventoryService.GrantEssence(player, result.id)

	local recipe = RecipeBook.Lookup(defA.id, defB.id)
	if recipe ~= nil and isNew then
		-- Named discovery -> achievement, and a server-wide announce if it's rare enough
		-- (PRD §7.6).
		data.achievements["fuse_" .. result.id] = true
		if RarityLadder.Get(result.rarity).order >= RarityLadder.Get("Epic").order then
			ServerAnnouncement:FireAllClients({
				kind = "fusion",
				playerName = player.Name,
				displayName = result.displayName,
				rarity = result.rarity,
			})
		end
	end

	FusionResult:FireClient(player, {
		ok = true,
		resultId = result.id,
		displayName = result.displayName,
		rarity = result.rarity,
		isNew = isNew,
		count = count,
	})
	PlayerSync.Push(player, profile)
end

RemoteGuard.Protect(FuseRequest, {
	maxTokens = 5,
	refillPerSecond = 1,
	validate = function(_player: Player, idA: any, idB: any): boolean
		return RemoteGuard.IsSafeString(idA, 128) and RemoteGuard.IsSafeString(idB, 128)
	end,
}, handleFuseRequest)

return FusionService
