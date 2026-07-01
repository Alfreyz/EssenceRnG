--!strict
-- ProfileService wrapper (PRD §10.2, §10.4). Owns load/save/session-lock for every player.
-- Every other server service reads/writes gameplay state through the `PlayerData` returned
-- here — nothing else should touch DataStores directly.

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ProfileService = require(ServerScriptService.ServerPackages.ProfileService)
local EssenceDefs = require(ReplicatedStorage.Shared.EssenceDefs)

export type IndexEntry = {
	count: number,
	firstSeen: number,
	fav: boolean,
}

export type PlayerData = {
	version: number,
	index: { [string]: IndexEntry },
	equipped: string?, -- essenceId
	luckLevel: number,
	shards: number,
	ascensionRank: number,
	rollsSinceRare: number, -- pity counter, server-only, never replicate raw
	totalRolls: number,
	achievements: { [string]: boolean }, -- set of achievementId -> true
	gamepasses: { [string]: boolean }, -- cached, re-validated on join
	-- Full def data for this player's own unnamed hybrid fusion results (PRD §7.5) -
	-- generated once at fusion time and stored here since the combo is otherwise
	-- unrecoverable from just an id. Named RecipeBook results don't need an entry here;
	-- they resolve from the shared RecipeBook module instead (see EssenceRegistry).
	fusedDefs: { [string]: EssenceDefs.EssenceDef },
}

export type PlayerProfile = ProfileService.Profile<PlayerData, nil, nil>

local PlayerDataService = {}

-- PRD §10.4 (+ fusedDefs added in Stage 3, §7.5). Bump `version` + add migration logic in
-- :Reconcile() callers if the shape ever changes in a way Reconcile alone can't handle
-- (e.g. renamed/retyped fields).
local ProfileTemplate: PlayerData = {
	version = 1,
	index = {},
	equipped = nil,
	luckLevel = 0,
	shards = 0,
	ascensionRank = 0,
	rollsSinceRare = 0,
	totalRolls = 0,
	achievements = {},
	gamepasses = {},
	fusedDefs = {},
}

-- Suffixed so a future breaking schema change can be shipped as a clean cutover
-- (PlayerData_v2) instead of fighting Reconcile semantics.
local PROFILE_STORE_NAME = "PlayerData_v1"

local ProfileStore = ProfileService.GetProfileStore(PROFILE_STORE_NAME, ProfileTemplate)

local Profiles: { [Player]: PlayerProfile } = {}

-- Fires (player: Player, profile: PlayerProfile) once a player's profile has loaded and is
-- safe to read/write. Stage 1+ services should connect here instead of polling.
PlayerDataService.ProfileLoaded = Instance.new("BindableEvent")

function PlayerDataService.GetProfile(player: Player): PlayerProfile?
	return Profiles[player]
end

-- Yields until `player`'s profile has loaded, or returns nil if the player leaves first.
function PlayerDataService.WaitForProfile(player: Player): PlayerProfile?
	while Profiles[player] == nil and player.Parent == Players do
		task.wait()
	end
	return Profiles[player]
end

local function onPlayerAdded(player: Player)
	local profile = ProfileStore:LoadProfileAsync("Player_" .. player.UserId)

	if profile == nil then
		-- Most likely session-locked by another server (e.g. rapid rejoin) or a DataStore
		-- outage. Never let the player play on an unsaved/blank profile.
		player:Kick("Failed to load your data. Please rejoin.")
		return
	end

	profile:AddUserId(player.UserId) -- GDPR compliance
	profile:Reconcile() -- fill in any template fields missing from older saves

	profile:ListenToRelease(function()
		Profiles[player] = nil
		-- The profile can be released remotely (e.g. loaded by another server) at any time,
		-- not just when this player leaves - ProfileService docs require handling this.
		if player.Parent == Players then
			player:Kick("Your data was loaded on another server. Please rejoin.")
		end
	end)

	if player.Parent ~= Players then
		-- Player left mid-load; release immediately so the session lock doesn't linger.
		profile:Release()
		return
	end

	Profiles[player] = profile
	PlayerDataService.ProfileLoaded:Fire(player, profile)
end

Players.PlayerAdded:Connect(onPlayerAdded)

-- Deferred so Bootstrap.server.lua finishes requiring every service (and wiring up
-- PlayerDataService.ProfileLoaded listeners) before this can fire for anyone already in
-- the server - otherwise a same-frame mock-store resolve in Studio could fire ProfileLoaded
-- before a later-required service ever connects to it.
task.defer(function()
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end)

Players.PlayerRemoving:Connect(function(player: Player)
	local profile = Profiles[player]
	if profile ~= nil then
		profile:Release()
	end
end)

-- Safety net for server shutdown paths where PlayerRemoving doesn't fire for every player.
-- ProfileService itself defers BindToClose completion until in-flight saves finish; this
-- just makes sure every still-active profile actually starts releasing.
game:BindToClose(function()
	for _player, profile in Profiles do
		if profile:IsActive() then
			profile:Release()
		end
	end
	while next(Profiles) ~= nil do
		task.wait()
	end
end)

return PlayerDataService
