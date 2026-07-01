--!strict
-- Boots server services in the PRD §10.1 dependency order:
-- PlayerDataService -> InventoryService -> RollService -> FusionService ->
-- AscensionService -> MonetizationService. PlayerSync sits between PlayerDataService and
-- InventoryService since InventoryService/RollService/FusionService/AscensionService/
-- MonetizationService all push state through it. Every service is a ModuleScript, so
-- nothing runs until something requires it - this is that something.

local ServerScriptService = game:GetService("ServerScriptService")
local Services = ServerScriptService.Services

require(Services.PlayerDataService)
require(Services.RemoteGuard)
require(Services.PlayerSync)
require(Services.InventoryService)
require(Services.RollService)
require(Services.FusionService)
require(Services.AscensionService)
require(Services.MonetizationService)
