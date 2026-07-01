--!strict
-- Central client-side cache of server-authoritative player state (PRD §10.3: the client
-- only displays). HUD, Reveal, AuraController, Index, Fusion, and Ascension all read from
-- here instead of each wiring up their own remote listeners.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = ReplicatedStorage.Remotes
local ChannelRequest = Remotes.ChannelRequest :: RemoteEvent
local ChannelResult = Remotes.ChannelResult :: RemoteEvent
local PlayerDataSync = Remotes.PlayerDataSync :: RemoteEvent
local RequestSync = Remotes.RequestSync :: RemoteEvent
local EquipEssenceRemote = Remotes.EquipEssence :: RemoteEvent
local DismantleEssenceRemote = Remotes.DismantleEssence :: RemoteEvent
local ToggleFavoriteRemote = Remotes.ToggleFavorite :: RemoteEvent
local RaiseLuckLevelRemote = Remotes.RaiseLuckLevel :: RemoteEvent
local FuseRequestRemote = Remotes.FuseRequest :: RemoteEvent
local FusionResult = Remotes.FusionResult :: RemoteEvent
local ServerAnnouncement = Remotes.ServerAnnouncement :: RemoteEvent
local AscendRequestRemote = Remotes.AscendRequest :: RemoteEvent
local SetAutoRollRemote = Remotes.SetAutoRoll :: RemoteEvent

local Config = require(ReplicatedStorage.Shared.Config)
local EssenceDefs = require(ReplicatedStorage.Shared.EssenceDefs)

export type LuckBreakdown = {
	essenceLuck: number,
	luckLevel: number,
	ascensionBonus: number,
	total: number,
}

export type IndexEntry = {
	count: number,
	firstSeen: number,
	fav: boolean,
}

export type RollResult = {
	ok: boolean,
	reason: string?,
	cooldownRemaining: number?,
	essenceId: string?,
	displayName: string?,
	rarity: string?,
	isNew: boolean?,
	count: number?,
}

export type FusionResultPayload = {
	ok: boolean,
	reason: string?,
	resultId: string?,
	displayName: string?,
	rarity: string?,
	isNew: boolean?,
	count: number?,
}

export type AnnouncementPayload = {
	kind: string,
	playerName: string,
	displayName: string,
	rarity: string,
}

export type AscensionProgress = {
	rank: number,
	milestoneType: string,
	milestoneValue: number,
	luckBonus: number,
	progress: number,
	met: boolean,
}

export type State = {
	shards: number,
	luckLevel: number,
	luckLevelCap: number,
	ascensionRank: number,
	equippedEssenceId: string?,
	totalRolls: number,
	luck: LuckBreakdown,
	index: { [string]: IndexEntry },
	fusedDefs: { [string]: EssenceDefs.EssenceDef },
	gamepasses: { [string]: boolean },
	nextAscension: AscensionProgress?,
}

local PlayerState = {}

PlayerState.Current = {
	shards = 0,
	luckLevel = 0,
	luckLevelCap = Config.LuckLevel.capForAscensionRank(0),
	ascensionRank = 0,
	equippedEssenceId = nil,
	totalRolls = 0,
	luck = { essenceLuck = 0, luckLevel = 0, ascensionBonus = 0, total = 0 },
	index = {},
	fusedDefs = {},
	gamepasses = {},
	nextAscension = nil,
} :: State

-- Essence ids obtained for the first time this session and not yet viewed in the Index.
-- Drives the Index grid's "NEW" badge (PRD §6.2).
PlayerState.NewlyDiscovered = {} :: { [string]: boolean }

-- Fires with the full State whenever persistent player data changes.
PlayerState.Changed = Instance.new("BindableEvent")
-- Fires with the RollResult of every channel attempt, success or not.
PlayerState.RollResolved = Instance.new("BindableEvent")
-- Fires with the FusionResultPayload of every fuse attempt, success or not.
PlayerState.FusionResolved = Instance.new("BindableEvent")
-- Fires with an AnnouncementPayload for server-wide rare discoveries (PRD §6.5, §7.6).
PlayerState.Announced = Instance.new("BindableEvent")
-- Fires with a screen name (e.g. "Index") whenever a full-screen panel opens, so the other
-- center-screen panels (Index/Fusion/Ascension) can close themselves instead of stacking.
PlayerState.ScreenOpened = Instance.new("BindableEvent")

function PlayerState.OpenScreen(screenName: string)
	PlayerState.ScreenOpened:Fire(screenName)
end

PlayerDataSync.OnClientEvent:Connect(function(payload: State)
	local state = PlayerState.Current
	state.shards = payload.shards
	state.luckLevel = payload.luckLevel
	state.luckLevelCap = payload.luckLevelCap
	state.ascensionRank = payload.ascensionRank
	state.equippedEssenceId = payload.equippedEssenceId
	state.totalRolls = payload.totalRolls
	state.luck = payload.luck
	state.index = payload.index
	state.fusedDefs = payload.fusedDefs
	state.gamepasses = payload.gamepasses
	state.nextAscension = payload.nextAscension
	PlayerState.Changed:Fire(state)
end)

ChannelResult.OnClientEvent:Connect(function(payload: RollResult)
	if payload.ok and payload.isNew and payload.essenceId ~= nil then
		PlayerState.NewlyDiscovered[payload.essenceId] = true
	end
	PlayerState.RollResolved:Fire(payload)
end)

FusionResult.OnClientEvent:Connect(function(payload: FusionResultPayload)
	if payload.ok and payload.isNew and payload.resultId ~= nil then
		PlayerState.NewlyDiscovered[payload.resultId] = true
	end
	PlayerState.FusionResolved:Fire(payload)
end)

ServerAnnouncement.OnClientEvent:Connect(function(payload: AnnouncementPayload)
	PlayerState.Announced:Fire(payload)
end)

function PlayerState.ClearNewlyDiscovered()
	table.clear(PlayerState.NewlyDiscovered)
end

function PlayerState.RequestChannel()
	ChannelRequest:FireServer()
end

function PlayerState.EquipEssence(essenceId: string)
	EquipEssenceRemote:FireServer(essenceId)
end

function PlayerState.DismantleEssence(essenceId: string)
	DismantleEssenceRemote:FireServer(essenceId)
end

function PlayerState.ToggleFavorite(essenceId: string)
	ToggleFavoriteRemote:FireServer(essenceId)
end

function PlayerState.RaiseLuckLevel()
	RaiseLuckLevelRemote:FireServer()
end

function PlayerState.FuseRequest(idA: string, idB: string)
	FuseRequestRemote:FireServer(idA, idB)
end

function PlayerState.AscendRequest()
	AscendRequestRemote:FireServer()
end

function PlayerState.SetAutoRoll(enabled: boolean)
	SetAutoRollRemote:FireServer(enabled)
end

-- Pull-based initial sync (server answers via PlayerDataService.WaitForProfile) instead of
-- depending on the timing of a server-pushed load event.
RequestSync:FireServer()

return PlayerState
