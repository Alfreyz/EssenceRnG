--!strict
-- Fusion Station (PRD §7). Two-slot picker from owned essences with a spare to fuse; the
-- server (FusionService) is the sole authority on depth cap, consumption, and the result -
-- this screen just picks two ids, confirms, and asks.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local RarityLadder = require(ReplicatedStorage.Shared.RarityLadder)
local EssenceRegistry = require(ReplicatedStorage.Shared.EssenceRegistry)
local Config = require(ReplicatedStorage.Shared.Config)
local PlayerState = require(script.Parent.Parent.Controllers.PlayerState)
local UIKit = require(script.Parent.UIKit)

local Colors = UIKit.Colors

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local isOpen = false
local slotA: string? = nil
local slotB: string? = nil

local refreshSlots: () -> ()
local rebuildList: () -> ()
local onPickEssence: (string) -> ()

local function resolveSlot(id: string?)
	if id == nil then
		return nil
	end
	return EssenceRegistry.Resolve(id, PlayerState.Current.fusedDefs)
end

----- Build GUI -----

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "FusionScreen"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 5
screenGui.Parent = playerGui

local toggleButton = Instance.new("TextButton")
toggleButton.Name = "FusionToggle"
toggleButton.AnchorPoint = Vector2.new(0, 1)
toggleButton.Position = UDim2.fromScale(0.12, 0.97)
toggleButton.Size = UDim2.fromScale(0.09, 0.05)
toggleButton.BackgroundColor3 = Colors.violet
toggleButton.Font = Enum.Font.GothamBold
toggleButton.TextSize = 14
toggleButton.TextColor3 = Color3.new(1, 1, 1)
toggleButton.Text = "FUSION [F]"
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
panel.Name = "FusionPanel"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromScale(0.6, 0.7)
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
titleLabel.Text = "Fusion Station"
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

-- Slots row: click a slot to clear it, click a picker row below to fill the next slot.
local slotsRow = Instance.new("Frame")
slotsRow.BackgroundTransparency = 1
slotsRow.Position = UDim2.fromOffset(0, 36)
slotsRow.Size = UDim2.new(1, 0, 0, 90)
slotsRow.Parent = panel

local function makeSlot(parent: Instance, position: UDim2): TextButton
	local slot = Instance.new("TextButton")
	slot.BackgroundColor3 = Colors.panel
	slot.Size = UDim2.fromScale(0.3, 1)
	slot.Position = position
	slot.Font = Enum.Font.GothamBold
	slot.TextSize = 14
	slot.TextColor3 = Color3.new(1, 1, 1)
	slot.TextWrapped = true
	slot.Text = "Empty slot"
	slot.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = slot
	local stroke = Instance.new("UIStroke")
	stroke.Color = Colors.textFaint
	stroke.Thickness = 2
	stroke.Parent = slot
	return slot
end

local slotAButton = makeSlot(slotsRow, UDim2.fromScale(0, 0))

local plusLabel = Instance.new("TextLabel")
plusLabel.BackgroundTransparency = 1
plusLabel.AnchorPoint = Vector2.new(0.5, 0.5)
plusLabel.Position = UDim2.fromScale(0.5, 0.5)
plusLabel.Size = UDim2.fromScale(0.1, 1)
plusLabel.Font = Enum.Font.GothamBlack
plusLabel.TextSize = 26
plusLabel.TextColor3 = Colors.textDim
plusLabel.Text = "+"
plusLabel.Parent = slotsRow

local slotBButton = makeSlot(slotsRow, UDim2.fromScale(0.7, 0))

slotAButton.MouseButton1Click:Connect(function()
	slotA = nil
	refreshSlots()
end)

slotBButton.MouseButton1Click:Connect(function()
	slotB = nil
	refreshSlots()
end)

local fuseButton = UIKit.MakeButton(panel, "FUSE", 16)
fuseButton.Position = UDim2.fromOffset(0, 132)
fuseButton.Size = UDim2.new(1, 0, 0, 34)
fuseButton.Parent = panel

local resultHintLabel = Instance.new("TextLabel")
resultHintLabel.BackgroundTransparency = 1
resultHintLabel.Position = UDim2.fromOffset(0, 172)
resultHintLabel.Size = UDim2.new(1, 0, 0, 20)
resultHintLabel.Font = Enum.Font.Gotham
resultHintLabel.TextSize = 13
resultHintLabel.TextColor3 = Colors.textDim
resultHintLabel.Text = ""
resultHintLabel.Parent = panel

-- Confirm dialog (PRD §7.3 - never let a player burn a copy by accident).
local confirmOverlay = Instance.new("Frame")
confirmOverlay.BackgroundColor3 = Color3.new(0, 0, 0)
confirmOverlay.BackgroundTransparency = 0.3
confirmOverlay.Size = UDim2.fromScale(1, 1)
confirmOverlay.Visible = false
confirmOverlay.ZIndex = 10
confirmOverlay.Parent = panel

local confirmBox = UIKit.MakePanel(confirmOverlay)
confirmBox.AnchorPoint = Vector2.new(0.5, 0.5)
confirmBox.Position = UDim2.fromScale(0.5, 0.5)
confirmBox.Size = UDim2.fromScale(0.7, 0.3)
confirmBox.ZIndex = 11
confirmBox.Parent = confirmOverlay

local confirmLabel = Instance.new("TextLabel")
confirmLabel.BackgroundTransparency = 1
confirmLabel.Position = UDim2.fromScale(0.05, 0.1)
confirmLabel.Size = UDim2.fromScale(0.9, 0.4)
confirmLabel.Font = Enum.Font.GothamBold
confirmLabel.TextSize = 14
confirmLabel.TextWrapped = true
confirmLabel.TextColor3 = Color3.new(1, 1, 1)
confirmLabel.ZIndex = 11
confirmLabel.Parent = confirmBox

local confirmYesButton = UIKit.MakeButton(confirmBox, "CONFIRM", 14)
confirmYesButton.Position = UDim2.fromScale(0.05, 0.6)
confirmYesButton.Size = UDim2.fromScale(0.4, 0.3)
confirmYesButton.ZIndex = 11
confirmYesButton.Parent = confirmBox

local confirmNoButton = UIKit.MakeButton(confirmBox, "CANCEL", 14)
confirmNoButton.Position = UDim2.fromScale(0.55, 0.6)
confirmNoButton.Size = UDim2.fromScale(0.4, 0.3)
confirmNoButton.BackgroundColor3 = Colors.panel
confirmNoButton.ZIndex = 11
confirmNoButton.Parent = confirmBox

-- Picker list: everything owned with a spare (count >= 2) at a fusable depth.
local listTitle = UIKit.MakeLabel(panel, 0, Colors.textDim, 13)
listTitle.Position = UDim2.fromOffset(0, 200)
listTitle.Text = "OWNED (with a spare to fuse)"

local listScroll = Instance.new("ScrollingFrame")
listScroll.Position = UDim2.fromOffset(0, 224)
listScroll.Size = UDim2.new(1, 0, 1, -224)
listScroll.BackgroundTransparency = 1
listScroll.BorderSizePixel = 0
listScroll.ScrollBarThickness = 6
listScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
listScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
listScroll.Parent = panel

local listLayout = Instance.new("UIListLayout")
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Padding = UDim.new(0, 4)
listLayout.Parent = listScroll

----- Logic -----

rebuildList = function()
	for _, child in listScroll:GetChildren() do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end

	local order = 0
	for essenceId, entry in PlayerState.Current.index do
		if entry.count < 2 then
			continue
		end
		local def = EssenceRegistry.Resolve(essenceId, PlayerState.Current.fusedDefs)
		if def == nil or def.fusionDepth >= Config.Fusion.maxFusionDepth then
			continue
		end

		order += 1
		local row = Instance.new("TextButton")
		row.Size = UDim2.new(1, 0, 0, 28)
		row.BackgroundColor3 = Colors.panel
		row.Font = Enum.Font.Gotham
		row.TextSize = 13
		row.TextColor3 = RarityLadder.GetColor(def.rarity)
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.Text = `  {def.displayName} ×{entry.count}`
		row.LayoutOrder = order
		row.Parent = listScroll

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 6)
		corner.Parent = row

		row.MouseButton1Click:Connect(function()
			onPickEssence(essenceId)
		end)
	end
end

refreshSlots = function()
	local defA = resolveSlot(slotA)
	local defB = resolveSlot(slotB)

	slotAButton.Text = if defA ~= nil then defA.displayName else "Empty slot"
	slotAButton.TextColor3 = if defA ~= nil then RarityLadder.GetColor(defA.rarity) else Color3.new(1, 1, 1)
	slotBButton.Text = if defB ~= nil then defB.displayName else "Empty slot"
	slotBButton.TextColor3 = if defB ~= nil then RarityLadder.GetColor(defB.rarity) else Color3.new(1, 1, 1)

	if defA ~= nil and defB ~= nil then
		local rarity = RarityLadder.Higher(defA.rarity, defB.rarity)
		resultHintLabel.Text = `Result rarity floor: {rarity} (server has final say - a curated recipe may differ)`
		fuseButton.Active = true
		fuseButton.BackgroundTransparency = 0
	else
		resultHintLabel.Text = ""
		fuseButton.Active = false
		fuseButton.BackgroundTransparency = 0.5
	end
end

onPickEssence = function(essenceId: string)
	if slotA == nil then
		slotA = essenceId
	elseif slotB == nil then
		slotB = essenceId
	else
		slotA = essenceId
		slotB = nil
	end
	refreshSlots()
end

fuseButton.MouseButton1Click:Connect(function()
	if slotA == nil or slotB == nil then
		return
	end
	local defA = resolveSlot(slotA)
	local defB = resolveSlot(slotB)
	if defA == nil or defB == nil then
		return
	end
	confirmLabel.Text =
		`Fuse {defA.displayName} + {defB.displayName}? Both are permanently consumed - this cannot be undone.`
	confirmOverlay.Visible = true
end)

confirmYesButton.MouseButton1Click:Connect(function()
	confirmOverlay.Visible = false
	if slotA ~= nil and slotB ~= nil then
		PlayerState.FuseRequest(slotA, slotB)
	end
end)

confirmNoButton.MouseButton1Click:Connect(function()
	confirmOverlay.Visible = false
end)

PlayerState.FusionResolved.Event:Connect(function(result: PlayerState.FusionResultPayload)
	if result.ok then
		slotA = nil
		slotB = nil
		refreshSlots()
	end
end)

PlayerState.Changed.Event:Connect(function()
	rebuildList()
	refreshSlots()
end)

----- Open / close -----

local function setOpen(open: boolean)
	isOpen = open
	backdrop.Visible = open
	panel.Visible = open
	if open then
		PlayerState.OpenScreen("Fusion")
		rebuildList()
		refreshSlots()
	end
end

PlayerState.ScreenOpened.Event:Connect(function(screenName: string)
	if screenName ~= "Fusion" and isOpen then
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
	if input.KeyCode == Enum.KeyCode.F then
		setOpen(not isOpen)
	elseif input.KeyCode == Enum.KeyCode.Escape and isOpen then
		setOpen(false)
	end
end)

rebuildList()
refreshSlots()
