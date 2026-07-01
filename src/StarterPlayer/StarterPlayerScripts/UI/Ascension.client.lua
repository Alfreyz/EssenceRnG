--!strict
-- Ascension (PRD §8). Nothing resets - pure forward climb. Shows the current rank, the
-- additive luck breakdown, and progress toward the next milestone; the ASCEND button just
-- asks the server, which is the sole judge of whether the milestone is actually met.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local PlayerState = require(script.Parent.Parent.Controllers.PlayerState)
local UIKit = require(script.Parent.UIKit)

local Colors = UIKit.Colors

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local isOpen = false

local MILESTONE_LABELS: { [string]: string } = {
	firstMythic = "Discover a Mythic+ essence",
	indexPercent = "Discover %d%% of the base collection",
}

local function describeMilestone(milestoneType: string, milestoneValue: number): string
	if milestoneType == "firstMythic" then
		return MILESTONE_LABELS.firstMythic
	end
	return string.format(MILESTONE_LABELS.indexPercent, milestoneValue * 100)
end

----- Build GUI -----

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "AscensionScreen"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 5
screenGui.Parent = playerGui

local toggleButton = Instance.new("TextButton")
toggleButton.Name = "AscensionToggle"
toggleButton.AnchorPoint = Vector2.new(0, 1)
toggleButton.Position = UDim2.fromScale(0.22, 0.97)
toggleButton.Size = UDim2.fromScale(0.11, 0.05)
toggleButton.BackgroundColor3 = Colors.violet
toggleButton.Font = Enum.Font.GothamBold
toggleButton.TextSize = 14
toggleButton.TextColor3 = Color3.new(1, 1, 1)
toggleButton.Text = "ASCEND [G]"
toggleButton.Parent = screenGui

local toggleCorner = Instance.new("UICorner")
toggleCorner.CornerRadius = UDim.new(0, 8)
toggleCorner.Parent = toggleButton

local backdrop = Instance.new("TextButton")
backdrop.Name = "Backdrop"
backdrop.Size = UDim2.fromScale(1, 1)
backdrop.BackgroundColor3 = Color3.new(0, 0, 0)
backdrop.BackgroundTransparency = 0.4
backdrop.AutoButtonColor = false
backdrop.Text = ""
backdrop.Visible = false
backdrop.ZIndex = 1
backdrop.Parent = screenGui

local panel = UIKit.MakePanel(screenGui)
panel.Name = "AscensionPanel"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromScale(0.5, 0.55)
panel.BackgroundTransparency = 0.03
panel.Visible = false
panel.ZIndex = 2
panel.Parent = screenGui

local panelPadding = Instance.new("UIPadding")
panelPadding.PaddingLeft = UDim.new(0, 16)
panelPadding.PaddingRight = UDim.new(0, 16)
panelPadding.PaddingTop = UDim.new(0, 14)
panelPadding.PaddingBottom = UDim.new(0, 14)
panelPadding.Parent = panel

local headerRow = Instance.new("Frame")
headerRow.BackgroundTransparency = 1
headerRow.Size = UDim2.new(1, 0, 0, 30)
headerRow.Parent = panel

local titleLabel = Instance.new("TextLabel")
titleLabel.BackgroundTransparency = 1
titleLabel.Size = UDim2.new(1, -40, 1, 0)
titleLabel.Font = Enum.Font.GothamBlack
titleLabel.TextSize = 22
titleLabel.TextColor3 = Color3.new(1, 1, 1)
titleLabel.TextXAlignment = Enum.TextXAlignment.Left
titleLabel.Text = "Ascension"
titleLabel.Parent = headerRow

local closeButton = Instance.new("TextButton")
closeButton.AnchorPoint = Vector2.new(1, 0)
closeButton.Position = UDim2.fromScale(1, 0)
closeButton.Size = UDim2.new(0, 30, 1, 0)
closeButton.BackgroundColor3 = Colors.panel
closeButton.Font = Enum.Font.GothamBold
closeButton.TextSize = 18
closeButton.TextColor3 = Color3.new(1, 1, 1)
closeButton.Text = "×"
closeButton.Parent = headerRow

local closeCorner = Instance.new("UICorner")
closeCorner.CornerRadius = UDim.new(0, 6)
closeCorner.Parent = closeButton

local subtitleLabel = Instance.new("TextLabel")
subtitleLabel.BackgroundTransparency = 1
subtitleLabel.Position = UDim2.fromOffset(0, 32)
subtitleLabel.Size = UDim2.new(1, 0, 0, 18)
subtitleLabel.Font = Enum.Font.Gotham
subtitleLabel.TextSize = 12
subtitleLabel.TextColor3 = Colors.textFaint
subtitleLabel.TextXAlignment = Enum.TextXAlignment.Left
subtitleLabel.Text = "Nothing resets. Every rank is a permanent, forward climb."
subtitleLabel.Parent = panel

local rankLabel = Instance.new("TextLabel")
rankLabel.BackgroundTransparency = 1
rankLabel.Position = UDim2.fromOffset(0, 58)
rankLabel.Size = UDim2.new(1, 0, 0, 34)
rankLabel.Font = Enum.Font.GothamBlack
rankLabel.TextSize = 26
rankLabel.TextColor3 = Colors.cyan
rankLabel.TextXAlignment = Enum.TextXAlignment.Left
rankLabel.Parent = panel

-- Additive breakdown (PRD §1: "this honesty is an identity choice" - shown again here,
-- dedicated, per the Ascension mockup).
local breakdownPanel = UIKit.MakePanel(panel)
breakdownPanel.Position = UDim2.fromOffset(0, 100)
breakdownPanel.Size = UDim2.new(1, 0, 0, 64)

local breakdownPadding = Instance.new("UIPadding")
breakdownPadding.PaddingLeft = UDim.new(0, 10)
breakdownPadding.PaddingTop = UDim.new(0, 8)
breakdownPadding.Parent = breakdownPanel

local breakdownList = Instance.new("UIListLayout")
breakdownList.SortOrder = Enum.SortOrder.LayoutOrder
breakdownList.Padding = UDim.new(0, 2)
breakdownList.Parent = breakdownPanel

local totalLuckLabel = UIKit.MakeLabel(breakdownPanel, 1, Colors.cyan, 18)
local breakdownLabel = UIKit.MakeLabel(breakdownPanel, 2, Colors.textDim, 13)

-- Progress toward the next rank.
local progressTitleLabel = Instance.new("TextLabel")
progressTitleLabel.BackgroundTransparency = 1
progressTitleLabel.Position = UDim2.fromOffset(0, 176)
progressTitleLabel.Size = UDim2.new(1, 0, 0, 18)
progressTitleLabel.Font = Enum.Font.GothamBold
progressTitleLabel.TextSize = 13
progressTitleLabel.TextColor3 = Color3.new(1, 1, 1)
progressTitleLabel.TextXAlignment = Enum.TextXAlignment.Left
progressTitleLabel.Text = "Next milestone"
progressTitleLabel.Parent = panel

local milestoneLabel = Instance.new("TextLabel")
milestoneLabel.BackgroundTransparency = 1
milestoneLabel.Position = UDim2.fromOffset(0, 196)
milestoneLabel.Size = UDim2.new(1, 0, 0, 18)
milestoneLabel.Font = Enum.Font.Gotham
milestoneLabel.TextSize = 13
milestoneLabel.TextColor3 = Colors.textDim
milestoneLabel.TextXAlignment = Enum.TextXAlignment.Left
milestoneLabel.Parent = panel

local progressBar = Instance.new("Frame")
progressBar.Position = UDim2.fromOffset(0, 220)
progressBar.Size = UDim2.new(1, 0, 0, 14)
progressBar.BackgroundColor3 = Colors.panel
progressBar.BorderSizePixel = 0
progressBar.Parent = panel

local progressBarCorner = Instance.new("UICorner")
progressBarCorner.CornerRadius = UDim.new(1, 0)
progressBarCorner.Parent = progressBar

local progressFill = Instance.new("Frame")
progressFill.BackgroundColor3 = Colors.violetBright
progressFill.BorderSizePixel = 0
progressFill.Size = UDim2.fromScale(0, 1)
progressFill.Parent = progressBar

local progressFillCorner = Instance.new("UICorner")
progressFillCorner.CornerRadius = UDim.new(1, 0)
progressFillCorner.Parent = progressFill

local ascendButton = UIKit.MakeButton(panel, "ASCEND", 16)
ascendButton.Position = UDim2.fromOffset(0, 246)
ascendButton.Size = UDim2.new(1, 0, 0, 34)
ascendButton.Parent = panel

local maxedLabel = Instance.new("TextLabel")
maxedLabel.BackgroundTransparency = 1
maxedLabel.Position = UDim2.fromOffset(0, 176)
maxedLabel.Size = UDim2.new(1, 0, 0, 60)
maxedLabel.Font = Enum.Font.GothamBold
maxedLabel.TextSize = 14
maxedLabel.TextColor3 = Colors.cyan
maxedLabel.TextWrapped = true
maxedLabel.Text = "All configured ranks reached - more arrive with future content updates."
maxedLabel.Visible = false
maxedLabel.Parent = panel

----- State wiring -----

local function refresh(state: PlayerState.State)
	rankLabel.Text = `Rank {state.ascensionRank}`
	totalLuckLabel.Text = `Total Luck: {state.luck.total}`
	breakdownLabel.Text = `Essence +{state.luck.essenceLuck}  Level +{state.luck.luckLevel}  Ascension +{state.luck.ascensionBonus}`

	local next = state.nextAscension
	if next == nil then
		progressTitleLabel.Visible = false
		milestoneLabel.Visible = false
		progressBar.Visible = false
		ascendButton.Visible = false
		maxedLabel.Visible = true
		return
	end

	progressTitleLabel.Visible = true
	milestoneLabel.Visible = true
	progressBar.Visible = true
	ascendButton.Visible = true
	maxedLabel.Visible = false

	milestoneLabel.Text = `{describeMilestone(next.milestoneType, next.milestoneValue)} -> +{next.luckBonus} luck, higher Luck Level cap`
	progressFill.Size = UDim2.fromScale(next.progress, 1)

	ascendButton.Text = if next.met then "ASCEND" else `{math.floor(next.progress * 100)}% there`
	ascendButton.Active = next.met
	ascendButton.BackgroundTransparency = if next.met then 0 else 0.5
end

PlayerState.Changed.Event:Connect(refresh)
refresh(PlayerState.Current)

ascendButton.MouseButton1Click:Connect(function()
	if ascendButton.Active then
		PlayerState.AscendRequest()
	end
end)

----- Open / close -----

local function setOpen(open: boolean)
	isOpen = open
	backdrop.Visible = open
	panel.Visible = open
	if open then
		PlayerState.OpenScreen("Ascension")
		refresh(PlayerState.Current)
	end
end

PlayerState.ScreenOpened.Event:Connect(function(screenName: string)
	if screenName ~= "Ascension" and isOpen then
		setOpen(false)
	end
end)

toggleButton.MouseButton1Click:Connect(function()
	setOpen(not isOpen)
end)

closeButton.MouseButton1Click:Connect(function()
	setOpen(false)
end)

backdrop.MouseButton1Click:Connect(function()
	setOpen(false)
end)

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end
	if input.KeyCode == Enum.KeyCode.G then
		setOpen(not isOpen)
	elseif input.KeyCode == Enum.KeyCode.Escape and isOpen then
		setOpen(false)
	end
end)
