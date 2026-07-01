--!strict
-- Unified essence-def lookup across the static catalog (EssenceDefs) and a per-player set
-- of fusion results (PlayerData.fusedDefs server-side / PlayerState.Current.fusedDefs
-- client-side). Every fusion result - named or unnamed hybrid - is fully materialized into
-- `fusedDefs` at fuse time (see FusionService), so resolution never needs to know whether
-- an id came from a curated RecipeBook entry or a generated hybrid.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EssenceDefs = require(ReplicatedStorage.Shared.EssenceDefs)

local EssenceRegistry = {}

function EssenceRegistry.Resolve(id: string, fusedDefs: { [string]: EssenceDefs.EssenceDef }?): EssenceDefs.EssenceDef?
	local staticDef = EssenceDefs.ById[id]
	if staticDef ~= nil then
		return staticDef
	end
	if fusedDefs ~= nil then
		return fusedDefs[id]
	end
	return nil
end

return EssenceRegistry
