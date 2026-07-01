--!strict
-- Owned essence types + counts (PRD §3.1), the equipped aura slot, and the dismantle ->
-- shard -> luck level economy (PRD §3.1, §5). RollService is the only writer that grants
-- essences; every other mutation to `profile.Data.index`/`.equipped`/`.shards`/`.luckLevel`
-- goes through the functions and remotes in this file.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local EssenceRegistry = require(ReplicatedStorage.Shared.EssenceRegistry)
local PlayerDataService = require(ServerScriptService.Services.PlayerDataService)
local RemoteGuard = require(ServerScriptService.Services.RemoteGuard)
local PlayerSync = require(ServerScriptService.Services.PlayerSync)

local Remotes = ReplicatedStorage.Remotes
local EquipEssence = Remotes.EquipEssence :: RemoteEvent
local DismantleEssence = Remotes.DismantleEssence :: RemoteEvent
local ToggleFavoriteRemote = Remotes.ToggleFavorite :: RemoteEvent
local RaiseLuckLevelRemote = Remotes.RaiseLuckLevel :: RemoteEvent

local InventoryService = {}

-- Rolling a type you already own increments `count` instead of creating a new row
-- (PRD §3.1). Equipping is a separate, deliberate action (see InventoryService.Equip) -
-- granting an essence no longer auto-equips it. `essenceId` can be a static EssenceDefs id
-- (RollService) or a fusion result already registered in `profile.Data.fusedDefs`
-- (FusionService, which writes it there before calling this) - EssenceRegistry resolves
-- either.
-- Returns (isNew, newCount).
function InventoryService.GrantEssence(player: Player, essenceId: string): (boolean, number)
	local profile = PlayerDataService.GetProfile(player)
	assert(profile ~= nil, `InventoryService: no active profile for {player.Name}`)

	local def = EssenceRegistry.Resolve(essenceId, profile.Data.fusedDefs)
	assert(def ~= nil, `InventoryService: unknown essence id "{essenceId}" for {player.Name}`)

	local index = profile.Data.index
	local entry = index[essenceId]
	local isNew = entry == nil

	if entry == nil then
		entry = { count = 1, firstSeen = os.time(), fav = false }
		index[essenceId] = entry
	else
		entry.count += 1
	end

	return isNew, entry.count
end

-- Equips `essenceId` as the player's worn aura. Fails if the player doesn't own it.
function InventoryService.Equip(player: Player, essenceId: string): boolean
	local profile = PlayerDataService.GetProfile(player)
	if profile == nil then
		return false
	end

	local entry = profile.Data.index[essenceId]
	if entry == nil or entry.count < 1 then
		return false
	end

	profile.Data.equipped = essenceId
	return true
end

-- Converts one spare copy into shards (PRD §3.1). Requires count > 1 so the Index entry -
-- and an equipped copy, since equipping never consumes count - always survives.
-- Returns (success, shardsGained).
function InventoryService.Dismantle(player: Player, essenceId: string): (boolean, number)
	local profile = PlayerDataService.GetProfile(player)
	if profile == nil then
		return false, 0
	end

	local entry = profile.Data.index[essenceId]
	if entry == nil or entry.count <= 1 then
		return false, 0
	end

	local def = EssenceRegistry.Resolve(essenceId, profile.Data.fusedDefs)
	if def == nil then
		return false, 0
	end
	entry.count -= 1
	profile.Data.shards += def.shardValue
	return true, def.shardValue
end

function InventoryService.ToggleFavorite(player: Player, essenceId: string): boolean
	local profile = PlayerDataService.GetProfile(player)
	if profile == nil then
		return false
	end

	local entry = profile.Data.index[essenceId]
	if entry == nil then
		return false
	end

	entry.fav = not entry.fav
	return true
end

-- Spends shards to raise Luck Level by 1, capped by the player's current ascension rank
-- (PRD §5). Ascension doesn't exist until Stage 3, so every player is rank 0 for now.
-- Returns success.
function InventoryService.RaiseLuckLevel(player: Player): boolean
	local profile = PlayerDataService.GetProfile(player)
	if profile == nil then
		return false
	end

	local data = profile.Data
	local cap = Config.LuckLevel.capForAscensionRank(data.ascensionRank)
	if data.luckLevel >= cap then
		return false
	end

	local cost = Config.LuckLevel.costFor(data.luckLevel)
	if data.shards < cost then
		return false
	end

	data.shards -= cost
	data.luckLevel += 1
	return true
end

local function pushSync(player: Player)
	local profile = PlayerDataService.GetProfile(player)
	if profile ~= nil then
		PlayerSync.Push(player, profile)
	end
end

local function validateEssenceIdArg(_player: Player, essenceId: any): boolean
	return RemoteGuard.IsSafeString(essenceId, 128)
end

RemoteGuard.Protect(EquipEssence, { maxTokens = 10, refillPerSecond = 2, validate = validateEssenceIdArg }, function(player: Player, essenceId: string)
	InventoryService.Equip(player, essenceId)
	pushSync(player)
end)

RemoteGuard.Protect(DismantleEssence, { maxTokens = 10, refillPerSecond = 2, validate = validateEssenceIdArg }, function(player: Player, essenceId: string)
	InventoryService.Dismantle(player, essenceId)
	pushSync(player)
end)

RemoteGuard.Protect(ToggleFavoriteRemote, { maxTokens = 10, refillPerSecond = 2, validate = validateEssenceIdArg }, function(player: Player, essenceId: string)
	InventoryService.ToggleFavorite(player, essenceId)
	pushSync(player)
end)

RemoteGuard.Protect(RaiseLuckLevelRemote, { maxTokens = 5, refillPerSecond = 1 }, function(player: Player)
	InventoryService.RaiseLuckLevel(player)
	pushSync(player)
end)

return InventoryService
