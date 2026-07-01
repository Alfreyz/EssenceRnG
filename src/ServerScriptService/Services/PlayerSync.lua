--!strict
-- Single place that computes the replicated player-state snapshot and pushes it to the
-- client (PRD §5, §10.3: client only displays). Every service that changes shards,
-- luckLevel, equipped, the index, fusedDefs, gamepasses, or rolls calls PlayerSync.Push
-- instead of firing Remotes.PlayerDataSync itself, so the wire format only exists in one
-- place.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local EssenceRegistry = require(ReplicatedStorage.Shared.EssenceRegistry)
local AscensionRules = require(ReplicatedStorage.Shared.AscensionRules)
local PlayerDataService = require(ServerScriptService.Services.PlayerDataService)
local RemoteGuard = require(ServerScriptService.Services.RemoteGuard)

local Remotes = ReplicatedStorage.Remotes
local PlayerDataSync = Remotes.PlayerDataSync :: RemoteEvent
local RequestSync = Remotes.RequestSync :: RemoteEvent

local PlayerSync = {}

export type LuckBreakdown = {
	essenceLuck: number,
	luckLevel: number,
	ascensionBonus: number,
	total: number,
}

local function ascensionBonusFor(ascensionRank: number): number
	local bonus = 0
	for _, rankDef in Config.Ascension.ranks do
		if rankDef.rank <= ascensionRank then
			bonus += rankDef.luckBonus
		end
	end
	return bonus
end

-- totalLuck = essenceLuck + luckLevel + ascensionBonus (PRD §5 - additive on purpose).
function PlayerSync.ComputeLuckBreakdown(data: PlayerDataService.PlayerData): LuckBreakdown
	local essenceLuck = 0
	if data.equipped ~= nil then
		local def = EssenceRegistry.Resolve(data.equipped, data.fusedDefs)
		if def ~= nil then
			essenceLuck = def.trait.luck
		end
	end
	local ascensionBonus = ascensionBonusFor(data.ascensionRank)
	return {
		essenceLuck = essenceLuck,
		luckLevel = data.luckLevel,
		ascensionBonus = ascensionBonus,
		total = essenceLuck + data.luckLevel + ascensionBonus,
	}
end

function PlayerSync.Push(player: Player, profile: PlayerDataService.PlayerProfile)
	local data = profile.Data
	PlayerDataSync:FireClient(player, {
		shards = data.shards,
		luckLevel = data.luckLevel,
		luckLevelCap = Config.LuckLevel.capForAscensionRank(data.ascensionRank),
		ascensionRank = data.ascensionRank,
		equippedEssenceId = data.equipped,
		totalRolls = data.totalRolls,
		luck = PlayerSync.ComputeLuckBreakdown(data),
		index = data.index,
		fusedDefs = data.fusedDefs,
		gamepasses = data.gamepasses,
		nextAscension = AscensionRules.ComputeProgress(data.ascensionRank, data.index, data.fusedDefs),
	})
end

-- The client asks for a fresh snapshot explicitly (on script start) instead of the server
-- pushing one off the ProfileLoaded event. WaitForProfile yields until the profile is
-- actually ready, so there's no race with load timing regardless of when this fires.
RemoteGuard.Protect(RequestSync, { maxTokens = 3, refillPerSecond = 0.5 }, function(player: Player)
	local profile = PlayerDataService.WaitForProfile(player)
	if profile ~= nil then
		PlayerSync.Push(player, profile)
	end
end)

return PlayerSync
