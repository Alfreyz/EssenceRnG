--!strict
-- Builds the worn aura effect for the player's currently equipped essence, driven entirely
-- by EssenceDefs[id].aura (PRD §3: ParticleEmitter/PointLight only, no mesh).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EssenceRegistry = require(ReplicatedStorage.Shared.EssenceRegistry)
local PlayerState = require(script.Parent.PlayerState)

local AURA_ATTACHMENT_NAME = "EssenceAuraAttachment"
-- PointLight only emits when parented directly to a BasePart, not to an Attachment
-- (unlike ParticleEmitter/Beam, which are fine under one) - kept as a separate sibling.
local AURA_LIGHT_NAME = "EssenceAuraLight"

local player = Players.LocalPlayer
local currentEssenceId: string? = PlayerState.Current.equippedEssenceId

local function clearAura(character: Model)
	local rootPart = character:FindFirstChild("HumanoidRootPart")
	if rootPart == nil then
		return
	end
	local existingAttachment = rootPart:FindFirstChild(AURA_ATTACHMENT_NAME)
	if existingAttachment ~= nil then
		existingAttachment:Destroy()
	end
	local existingLight = rootPart:FindFirstChild(AURA_LIGHT_NAME)
	if existingLight ~= nil then
		existingLight:Destroy()
	end
end

local function buildAura(character: Model, essenceId: string?)
	clearAura(character)
	if essenceId == nil then
		return
	end

	local def = EssenceRegistry.Resolve(essenceId, PlayerState.Current.fusedDefs)
	if def == nil then
		return
	end

	local rootPart = character:FindFirstChild("HumanoidRootPart")
	if rootPart == nil or not rootPart:IsA("BasePart") then
		return
	end

	local attachment = Instance.new("Attachment")
	attachment.Name = AURA_ATTACHMENT_NAME
	attachment.Parent = rootPart

	local light = Instance.new("PointLight")
	light.Name = AURA_LIGHT_NAME
	light.Color = def.aura.coreColor
	light.Range = 8
	light.Brightness = 2
	light.Parent = rootPart

	for _, recipe in def.aura.emitters do
		local emitter = Instance.new("ParticleEmitter")
		emitter.Color = ColorSequence.new(def.aura.coreColor)
		emitter.Rate = recipe.rate
		emitter.Lifetime = NumberRange.new(0.6, 1.4)
		emitter.Speed = NumberRange.new(1, 3)
		emitter.Size = NumberSequence.new(0.4)
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.2),
			NumberSequenceKeypoint.new(1, 1),
		})
		emitter.LightEmission = 0.6
		emitter.Parent = attachment
	end
end

local function onCharacterAdded(character: Model)
	buildAura(character, currentEssenceId)
end

local function onStateChanged(state: PlayerState.State)
	if state.equippedEssenceId == currentEssenceId then
		return
	end
	currentEssenceId = state.equippedEssenceId
	local character = player.Character
	if character ~= nil then
		buildAura(character, currentEssenceId)
	end
end

PlayerState.Changed.Event:Connect(onStateChanged)

if player.Character ~= nil then
	onCharacterAdded(player.Character)
end
player.CharacterAdded:Connect(onCharacterAdded)
