--!strict
-- Boots server services in the PRD §10.1 dependency order:
-- PlayerDataService -> InventoryService -> RollService (-> FusionService -> AscensionService
-- -> MonetizationService as later stages add them). PlayerSync sits between
-- PlayerDataService and InventoryService since both InventoryService and RollService push
-- state through it. Every service is a ModuleScript, so nothing runs until something
-- requires it - this is that something.

local ServerScriptService = game:GetService("ServerScriptService")
local Services = ServerScriptService.Services

require(Services.PlayerDataService)
require(Services.RemoteGuard)
require(Services.PlayerSync)
require(Services.InventoryService)
require(Services.RollService)
