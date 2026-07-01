--!strict
-- HUD (PRD §6.1) : channel button + cooldown/pity readout, luck breakdown + Luck Level
-- spend control, shard counter, and the recent-channels feed. Index/Fusion/Ascend/Shop/
-- Trade nav lands with their screens in later stages (Index toggle lives in Index.client).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local RarityLadder = require(ReplicatedStorage.Shared.RarityLadder)
local Config = require(ReplicatedStorage.Shared.Config)
local PlayerState = require(script.Parent.Parent.Controllers.PlayerState)
local UIKit = require(script.Parent.UIKit)

local Colors = UIKit.Colors

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local RECENT_FEED_MAX_ENTRIES = 8

----- Build GUI -----

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "HUD"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.Parent = playerGui

-- Top-left: total luck + additive breakdown + Luck Level spend row
-- (PRD §1 - "this honesty is an identity choice").
local luckPanel = UIKit.MakePanel(screenGui)
luckPanel.Size = UDim2.fromScale(0.24, 0.16)
luckPanel.Position = UDim2.fromScale(0.02, 0.03)

local luckList = Instance.new("UIListLayout")
luckList.SortOrder = Enum.SortOrder.LayoutOrder
luckList.Padding = UDim.new(0, 2)
luckList.Parent = luckPanel

local luckPadding = Instance.new("UIPadding")
luckPadding.PaddingLeft = UDim.new(0, 10)
luckPadding.PaddingRight = UDim.new(0, 10)
luckPadding.PaddingTop = UDim.new(0, 6)
luckPadding.Parent = luckPanel

local totalLuckLabel = UIKit.MakeLabel(luckPanel, 1, Colors.cyan, 20)
local luckBreakdownLabel = UIKit.MakeLabel(luckPanel, 2, Colors.textDim, 13)
luckBreakdownLabel.TextWrapped = true
luckBreakdownLabel.Size = UDim2.new(1, -10, 0, 32)

local luckLevelRow = Instance.new("Frame")
luckLevelRow.BackgroundTransparency = 1
luckLevelRow.Size = UDim2.new(1, -10, 0, 26)
luckLevelRow.LayoutOrder = 3
luckLevelRow.Parent = luckPanel

local luckLevelLabel = Instance.new("TextLabel")
luckLevelLabel.BackgroundTransparency = 1
luckLevelLabel.Size = UDim2.new(1, -68, 1, 0)
luckLevelLabel.Font = Enum.Font.Gotham
luckLevelLabel.TextSize = 13
luckLevelLabel.TextColor3 = Colors.textDim
luckLevelLabel.TextXAlignment = Enum.TextXAlignment.Left
luckLevelLabel.Parent = luckLevelRow

local luckLevelButton = UIKit.MakeButton(luckLevelRow, "+", 13)
luckLevelButton.AnchorPoint = Vector2.new(1, 0)
luckLevelButton.Position = UDim2.fromScale(1, 0)
luckLevelButton.Size = UDim2.new(0, 60, 1, 0)

-- Top-right: shard counter + ascension rank pill.
local shardPanel = UIKit.MakePanel(screenGui)
shardPanel.Size = UDim2.fromScale(0.16, 0.09)
shardPanel.Position = UDim2.fromScale(0.82, 0.03)

local shardList = Instance.new("UIListLayout")
shardList.SortOrder = Enum.SortOrder.LayoutOrder
shardList.Padding = UDim.new(0, 2)
shardList.Parent = shardPanel

local shardPadding = Instance.new("UIPadding")
shardPadding.PaddingLeft = UDim.new(0, 10)
shardPadding.PaddingTop = UDim.new(0, 6)
shardPadding.Parent = shardPanel

local shardLabel = UIKit.MakeLabel(shardPanel, 1, Colors.shardBlue, 18)
local rankLabel = UIKit.MakeLabel(shardPanel, 2, Colors.textDim, 13)

-- Bottom-center: channel button + cooldown bar + pity readout.
local channelButton = Instance.new("TextButton")
channelButton.Name = "ChannelButton"
channelButton.Size = UDim2.fromScale(0.1, 0.1)
channelButton.Position = UDim2.fromScale(0.5, 0.86)
channelButton.AnchorPoint = Vector2.new(0.5, 0.5)
channelButton.BackgroundColor3 = Colors.violet
channelButton.Text = "CHANNEL"
channelButton.Font = Enum.Font.GothamBlack
channelButton.TextSize = 18
channelButton.TextColor3 = Color3.new(1, 1, 1)
channelButton.AutoButtonColor = true
channelButton.Parent = screenGui

local channelCorner = Instance.new("UICorner")
channelCorner.CornerRadius = UDim.new(1, 0)
channelCorner.Parent = channelButton

local channelAspect = Instance.new("UIAspectRatioConstraint")
channelAspect.AspectRatio = 1
channelAspect.Parent = channelButton

local cooldownBar = Instance.new("Frame")
cooldownBar.Name = "CooldownBar"
cooldownBar.AnchorPoint = Vector2.new(0.5, 0)
cooldownBar.Position = UDim2.new(0.5, 0, 1, 8)
cooldownBar.Size = UDim2.fromScale(1.4, 0.08)
cooldownBar.BackgroundColor3 = Colors.panel
cooldownBar.BorderSizePixel = 0
cooldownBar.Parent = channelButton

local cooldownBarCorner = Instance.new("UICorner")
cooldownBarCorner.CornerRadius = UDim.new(1, 0)
cooldownBarCorner.Parent = cooldownBar

local cooldownFill = Instance.new("Frame")
cooldownFill.Name = "Fill"
cooldownFill.BackgroundColor3 = Colors.violetBright
cooldownFill.BorderSizePixel = 0
cooldownFill.Size = UDim2.fromScale(0, 1) -- empty = ready
cooldownFill.Parent = cooldownBar

local cooldownFillCorner = Instance.new("UICorner")
cooldownFillCorner.CornerRadius = UDim.new(1, 0)
cooldownFillCorner.Parent = cooldownFill

local pityLabel = Instance.new("TextLabel")
pityLabel.BackgroundTransparency = 1
pityLabel.AnchorPoint = Vector2.new(0.5, 1)
pityLabel.Position = UDim2.new(0.5, 0, 0, -6)
pityLabel.Size = UDim2.fromScale(3, 0.6)
pityLabel.Font = Enum.Font.Gotham
pityLabel.TextSize = 14
pityLabel.TextColor3 = Colors.cyan
pityLabel.Text = ""
pityLabel.Parent = channelButton

local hotkeyLabel = Instance.new("TextLabel")
hotkeyLabel.BackgroundTransparency = 1
hotkeyLabel.AnchorPoint = Vector2.new(0.5, 0)
hotkeyLabel.Position = UDim2.new(0.5, 0, 1, 20)
hotkeyLabel.Size = UDim2.fromScale(1, 0.3)
hotkeyLabel.Font = Enum.Font.Gotham
hotkeyLabel.TextSize = 12
hotkeyLabel.TextColor3 = Colors.textFaint
hotkeyLabel.Text = "[Space]"
hotkeyLabel.Parent = channelButton

-- Right: recent channels feed.
local feedPanel = UIKit.MakePanel(screenGui)
feedPanel.Size = UDim2.fromScale(0.16, 0.4)
feedPanel.Position = UDim2.fromScale(0.82, 0.14)

local feedTitle = UIKit.MakeLabel(feedPanel, 0, Colors.textDim, 13)
feedTitle.Text = "RECENT CHANNELS"
feedTitle.Size = UDim2.new(1, -10, 0, 20)

local feedList = Instance.new("UIListLayout")
feedList.SortOrder = Enum.SortOrder.LayoutOrder
feedList.Padding = UDim.new(0, 2)
feedList.Parent = feedPanel

local feedPadding = Instance.new("UIPadding")
feedPadding.PaddingLeft = UDim.new(0, 10)
feedPadding.PaddingTop = UDim.new(0, 6)
feedPadding.Parent = feedPanel

local nextFeedIndex = 1

local function pushFeedEntry(text: string, color: Color3)
	local entry = Instance.new("TextLabel")
	entry.BackgroundTransparency = 1
	entry.Size = UDim2.new(1, -10, 0, 16)
	entry.Font = Enum.Font.Gotham
	entry.TextSize = 13
	entry.TextColor3 = color
	entry.TextXAlignment = Enum.TextXAlignment.Left
	entry.TextTruncate = Enum.TextTruncate.AtEnd
	entry.Text = text
	entry.LayoutOrder = -nextFeedIndex -- newest = most negative = sorts first (top)
	nextFeedIndex += 1
	entry.Parent = feedPanel

	local entries = {}
	for _, child in feedPanel:GetChildren() do
		if child:IsA("TextLabel") and child ~= feedTitle then
			table.insert(entries, child)
		end
	end
	table.sort(entries, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	for i = RECENT_FEED_MAX_ENTRIES + 1, #entries do
		entries[i]:Destroy()
	end
end

----- State wiring -----

local function formatBreakdown(luck: PlayerState.LuckBreakdown): string
	return `Essence +{luck.essenceLuck}  Level +{luck.luckLevel}  Ascension +{luck.ascensionBonus}`
end

local function refreshFromState(state: PlayerState.State)
	totalLuckLabel.Text = `Total Luck: {state.luck.total}`
	luckBreakdownLabel.Text = formatBreakdown(state.luck)
	shardLabel.Text = `Shards: {state.shards}`
	rankLabel.Text = `Rank {state.ascensionRank}`

	local rollsUntilCadence = Config.Pity.luckDoubleCadence - (state.totalRolls % Config.Pity.luckDoubleCadence)
	pityLabel.Text = `x2 Luck in {rollsUntilCadence} rolls`

	luckLevelLabel.Text = `Luck Lv {state.luckLevel}/{state.luckLevelCap}`
	if state.luckLevel >= state.luckLevelCap then
		luckLevelButton.Text = "MAX"
		luckLevelButton.Active = false
		luckLevelButton.BackgroundTransparency = 0.5
	else
		local cost = Config.LuckLevel.costFor(state.luckLevel)
		luckLevelButton.Text = `+{cost}`
		luckLevelButton.Active = state.shards >= cost
		luckLevelButton.BackgroundTransparency = if state.shards >= cost then 0 else 0.5
	end
end

PlayerState.Changed.Event:Connect(refreshFromState)
refreshFromState(PlayerState.Current)

luckLevelButton.MouseButton1Click:Connect(function()
	PlayerState.RaiseLuckLevel()
end)

local cooldownTween: Tween? = nil

local function startCooldownVisual(duration: number)
	if cooldownTween ~= nil then
		cooldownTween:Cancel()
	end
	cooldownFill.Size = UDim2.fromScale(1, 1)
	channelButton.Active = false
	local tween = TweenService:Create(cooldownFill, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
		Size = UDim2.fromScale(0, 1),
	})
	cooldownTween = tween
	tween:Play()
	tween.Completed:Connect(function()
		channelButton.Active = true
	end)
end

local function onRollResolved(result: PlayerState.RollResult)
	if not result.ok then
		return
	end
	local color = RarityLadder.GetColor(result.rarity :: string)
	local suffix = if result.isNew then "NEW!" else `×{result.count}`
	pushFeedEntry(`{result.displayName :: string} {suffix}`, color)
	startCooldownVisual(Config.Channel.cooldownSeconds)
end

PlayerState.RollResolved.Event:Connect(onRollResolved)

local function requestChannel()
	if not channelButton.Active then
		return
	end
	PlayerState.RequestChannel()
end

channelButton.MouseButton1Click:Connect(requestChannel)

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end
	if input.KeyCode == Enum.KeyCode.Space then
		requestChannel()
	end
end)
