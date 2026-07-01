--!strict
-- Ascension (PRD §8). Nothing resets - pure forward climb. Each rank is gated by a
-- collection milestone (Config.Ascension.ranks, checked via the shared AscensionRules so
-- the client's progress display can never disagree with what the server actually grants),
-- and grants a permanent additive luck bonus (folded into PlayerSync.ComputeLuckBreakdown
-- automatically - see ascensionBonusFor there) plus a higher Luck Level cap
-- (Config.LuckLevel.capForAscensionRank).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local AscensionRules = require(ReplicatedStorage.Shared.AscensionRules)

local PlayerDataService = require(ServerScriptService.Services.PlayerDataService)
local RemoteGuard = require(ServerScriptService.Services.RemoteGuard)
local PlayerSync = require(ServerScriptService.Services.PlayerSync)

local Remotes = ReplicatedStorage.Remotes
local AscendRequest = Remotes.AscendRequest :: RemoteEvent

local AscensionService = {}

-- Validates the next rank's milestone server-side and, if met, raises ascensionRank by 1.
-- Returns success. Safe to call speculatively (e.g. from a client button click) - a failed
-- check just does nothing.
function AscensionService.TryAscend(player: Player): boolean
	local profile = PlayerDataService.GetProfile(player)
	if profile == nil then
		return false
	end

	local data = profile.Data
	local progress = AscensionRules.ComputeProgress(data.ascensionRank, data.index, data.fusedDefs)
	if progress == nil or not progress.met then
		return false
	end

	data.ascensionRank += 1
	return true
end

RemoteGuard.Protect(AscendRequest, { maxTokens = 3, refillPerSecond = 0.5 }, function(player: Player)
	AscensionService.TryAscend(player)
	local profile = PlayerDataService.GetProfile(player)
	if profile ~= nil then
		PlayerSync.Push(player, profile)
	end
end)

return AscensionService
