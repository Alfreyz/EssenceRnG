--!strict
-- Gamepass validation + perks (PRD §9). Every purchase is verified server-side via
-- MarketplaceService:UserOwnsGamePassAsync - the client only ever prompts the purchase UI
-- (MarketplaceService:PromptGamePassPurchase is client-only, so that call lives in the
-- HUD, not here) and displays whatever the server already confirmed.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local PlayerDataService = require(ServerScriptService.Services.PlayerDataService)
local RemoteGuard = require(ServerScriptService.Services.RemoteGuard)
local PlayerSync = require(ServerScriptService.Services.PlayerSync)
local RollService = require(ServerScriptService.Services.RollService)

local Remotes = ReplicatedStorage.Remotes
local SetAutoRoll = Remotes.SetAutoRoll :: RemoteEvent

local MonetizationService = {}

-- Session-only: whether a player has flipped Auto-Roll on (PRD §6.1 [R] toggle). Owning
-- the gamepass gates the ABILITY to enable it; the toggle itself doesn't need to persist -
-- every session starts idle until the player opts in again.
local autoRollEnabled: { [Player]: boolean } = {}

local function ownsGamePass(userId: number, passName: string): boolean
	local id = Config.Monetization.gamePassIds[passName]
	if id == nil or id <= 0 then
		return false
	end
	local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, userId, id)
	return ok and owns == true
end

local function refreshGamepasses(player: Player)
	local profile = PlayerDataService.GetProfile(player)
	if profile == nil then
		return
	end
	local data = profile.Data
	for passName in Config.Monetization.gamePassIds do
		data.gamepasses[passName] = ownsGamePass(player.UserId, passName)
	end
	PlayerSync.Push(player, profile)
end

PlayerDataService.ProfileLoaded.Event:Connect(function(player: Player)
	task.spawn(refreshGamepasses, player)
end)

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, _gamePassId: number, wasPurchased: boolean)
	if wasPurchased then
		-- Never trust `wasPurchased` alone - re-verify with a real ownership check before
		-- treating anything as granted.
		refreshGamepasses(player)
	end
end)

function MonetizationService.OwnsGamePass(player: Player, passName: string): boolean
	local profile = PlayerDataService.GetProfile(player)
	if profile == nil then
		return false
	end
	return profile.Data.gamepasses[passName] == true
end

-- Studio-only test helper: never wired to a remote, so exploiters/clients can never reach
-- it. Lets the owner verify gamepass-gated behavior end-to-end from the command bar
-- without spending real Robux while iterating. Usage: switch the Play-mode Command Bar to
-- "Server", then:
--   local M = require(game.ServerScriptService.Services.MonetizationService)
--   M.DebugGrantForTesting(game.Players.SomePlayer, "AutoRoll")
function MonetizationService.DebugGrantForTesting(player: Player, passName: string)
	local profile = PlayerDataService.GetProfile(player)
	if profile == nil then
		return
	end
	profile.Data.gamepasses[passName] = true
	PlayerSync.Push(player, profile)
end

RemoteGuard.Protect(SetAutoRoll, {
	maxTokens = 5,
	refillPerSecond = 1,
	validate = function(_player: Player, enabled: any): boolean
		return type(enabled) == "boolean"
	end,
}, function(player: Player, enabled: boolean)
	autoRollEnabled[player] = enabled and MonetizationService.OwnsGamePass(player, "AutoRoll")
end)

local AUTO_ROLL_TICK_SECONDS = 1

task.spawn(function()
	while true do
		task.wait(AUTO_ROLL_TICK_SECONDS)
		for _, player in Players:GetPlayers() do
			if autoRollEnabled[player] and MonetizationService.OwnsGamePass(player, "AutoRoll") then
				RollService.PerformRoll(player)
			end
		end
	end
end)

Players.PlayerRemoving:Connect(function(player: Player)
	autoRollEnabled[player] = nil
end)

return MonetizationService
