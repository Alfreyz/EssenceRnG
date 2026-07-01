--!strict
-- Tiered reveal cutscene (PRD §6.5). Common = instant blip, Uncommon/Rare/Epic = card,
-- Legendary+ = full takeover with a screen shake. No sound yet - wire a SoundId once audio
-- assets exist (Stage 5 polish).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local RarityLadder = require(ReplicatedStorage.Shared.RarityLadder)
local PlayerState = require(script.Parent.Parent.Controllers.PlayerState)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "Reveal"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 10
screenGui.Parent = playerGui

local LEGENDARY_ORDER = RarityLadder.Get("Legendary").order
local UNCOMMON_ORDER = RarityLadder.Get("Uncommon").order

local function presentationFor(rarityName: string): string
	local order = RarityLadder.Get(rarityName).order
	if order >= LEGENDARY_ORDER then
		return "takeover"
	elseif order >= UNCOMMON_ORDER then
		return "card"
	end
	return "blip"
end

local function showBlip(displayName: string, color: Color3)
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.7)
	label.Size = UDim2.fromScale(0.3, 0.06)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 18
	label.TextColor3 = color
	label.Text = displayName
	label.Parent = screenGui

	local tween = TweenService:Create(label, TweenInfo.new(0.6, Enum.EasingStyle.Quad), { TextTransparency = 1 })
	tween:Play()
	tween.Completed:Connect(function()
		label:Destroy()
	end)
end

local function showCard(displayName: string, rarityName: string, color: Color3)
	local card = Instance.new("Frame")
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.4)
	card.Size = UDim2.fromScale(0, 0)
	card.BackgroundColor3 = Color3.fromRGB(8, 8, 16)
	card.BorderSizePixel = 0
	card.Parent = screenGui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = card

	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 3
	stroke.Parent = card

	local nameLabel = Instance.new("TextLabel")
	nameLabel.BackgroundTransparency = 1
	nameLabel.Size = UDim2.fromScale(0.9, 0.4)
	nameLabel.Position = UDim2.fromScale(0.05, 0.15)
	nameLabel.Font = Enum.Font.GothamBlack
	nameLabel.TextSize = 22
	nameLabel.TextColor3 = Color3.new(1, 1, 1)
	nameLabel.Text = displayName
	nameLabel.Parent = card

	local rarityLabel = Instance.new("TextLabel")
	rarityLabel.BackgroundTransparency = 1
	rarityLabel.Size = UDim2.fromScale(0.9, 0.3)
	rarityLabel.Position = UDim2.fromScale(0.05, 0.55)
	rarityLabel.Font = Enum.Font.GothamBold
	rarityLabel.TextSize = 16
	rarityLabel.TextColor3 = color
	rarityLabel.Text = string.upper(rarityName)
	rarityLabel.Parent = card

	local openTween = TweenService:Create(card, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Size = UDim2.fromScale(0.24, 0.22),
	})
	openTween:Play()

	task.delay(1.6, function()
		local closeTween = TweenService:Create(card, TweenInfo.new(0.3, Enum.EasingStyle.Quad), {
			Size = UDim2.fromScale(0, 0),
		})
		closeTween:Play()
		closeTween.Completed:Connect(function()
			card:Destroy()
		end)
	end)
end

local function shakeCamera(duration: number, magnitude: number)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local startTime = os.clock()
	local bindingName = "EssenceRevealShake"
	-- Runs one step after Roblox's own camera controller so we add an offset on top of
	-- whatever it sets that frame, instead of fighting it.
	RunService:BindToRenderStep(bindingName, Enum.RenderPriority.Camera.Value + 1, function()
		local elapsed = os.clock() - startTime
		if elapsed >= duration then
			RunService:UnbindFromRenderStep(bindingName)
			return
		end
		local falloff = 1 - (elapsed / duration)
		local offset = Vector3.new(
			(math.random() - 0.5) * magnitude * falloff,
			(math.random() - 0.5) * magnitude * falloff,
			0
		)
		camera.CFrame += offset
	end)
end

local function showTakeover(displayName: string, rarityName: string, color: Color3)
	local overlay = Instance.new("Frame")
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundColor3 = Color3.new(0, 0, 0)
	overlay.BackgroundTransparency = 1
	overlay.ZIndex = 5
	overlay.Parent = screenGui

	local titleLabel = Instance.new("TextLabel")
	titleLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	titleLabel.Position = UDim2.fromScale(0.5, 0.45)
	titleLabel.Size = UDim2.fromScale(0.6, 0.15)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = Enum.Font.GothamBlack
	titleLabel.TextSize = 40
	titleLabel.TextColor3 = color
	titleLabel.TextTransparency = 1
	titleLabel.Text = displayName
	titleLabel.ZIndex = 6
	titleLabel.Parent = overlay

	local subLabel = Instance.new("TextLabel")
	subLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	subLabel.Position = UDim2.fromScale(0.5, 0.58)
	subLabel.Size = UDim2.fromScale(0.5, 0.08)
	subLabel.BackgroundTransparency = 1
	subLabel.Font = Enum.Font.GothamBold
	subLabel.TextSize = 20
	subLabel.TextColor3 = Color3.new(1, 1, 1)
	subLabel.TextTransparency = 1
	subLabel.Text = string.upper(rarityName)
	subLabel.ZIndex = 6
	subLabel.Parent = overlay

	TweenService:Create(overlay, TweenInfo.new(0.3), { BackgroundTransparency = 0.35 }):Play()
	TweenService:Create(titleLabel, TweenInfo.new(0.3), { TextTransparency = 0 }):Play()
	TweenService:Create(subLabel, TweenInfo.new(0.3), { TextTransparency = 0 }):Play()

	shakeCamera(0.5, 0.6)

	task.delay(3, function()
		local fadeOut = TweenService:Create(overlay, TweenInfo.new(0.5), { BackgroundTransparency = 1 })
		TweenService:Create(titleLabel, TweenInfo.new(0.5), { TextTransparency = 1 }):Play()
		TweenService:Create(subLabel, TweenInfo.new(0.5), { TextTransparency = 1 }):Play()
		fadeOut:Play()
		fadeOut.Completed:Connect(function()
			overlay:Destroy()
		end)
	end)
end

local function onRollResolved(result: PlayerState.RollResult)
	if not result.ok then
		return
	end
	local rarityName = result.rarity :: string
	local displayName = result.displayName :: string
	local color = RarityLadder.GetColor(rarityName)
	local presentation = presentationFor(rarityName)

	if presentation == "blip" then
		showBlip(displayName, color)
	elseif presentation == "card" then
		showCard(displayName, rarityName, color)
	else
		showTakeover(displayName, rarityName, color)
	end
end

PlayerState.RollResolved.Event:Connect(onRollResolved)
