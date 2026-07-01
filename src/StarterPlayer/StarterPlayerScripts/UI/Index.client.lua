--!strict
-- Index / Collection screen (PRD §6.2). One grid cell per essence type in EssenceDefs.All -
-- rarity-colored border, ×N/NEW badges, ??? silhouette for anything not yet discovered.
-- Wires real Equip/Dismantle/Favorite, replacing Stage 1's auto-equip-first-essence stopgap.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local RarityLadder = require(ReplicatedStorage.Shared.RarityLadder)
local EssenceDefs = require(ReplicatedStorage.Shared.EssenceDefs)
local EssenceRegistry = require(ReplicatedStorage.Shared.EssenceRegistry)
local PlayerState = require(script.Parent.Parent.Controllers.PlayerState)
local UIKit = require(script.Parent.UIKit)

local Colors = UIKit.Colors
local UNDISCOVERED_COLOR = Color3.fromRGB(60, 60, 70)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

type SortMode = "Rarity" | "Name"
type FilterMode = "All" | "Base" | "Fused" | "Favs"

local sortMode: SortMode = "Rarity"
local filterMode: FilterMode = "All"
local searchText = ""
local selectedEssenceId: string? = nil
local isOpen = false

type Cell = {
	frame: TextButton,
	stroke: UIStroke,
	swatch: Frame,
	nameLabel: TextLabel,
	countLabel: TextLabel,
	newLabel: TextLabel,
	equippedLabel: TextLabel,
	def: EssenceDefs.EssenceDef,
}

local cells: { [string]: Cell } = {}

-- Forward-declared: assigned once the elements they touch exist, only ever called after
-- setup finishes (click/event driven).
local refreshCell: (string) -> ()
local refreshAllCells: () -> ()
local refreshDetail: () -> ()
local onCellClicked: (string) -> ()
local applySort: () -> ()
local ensureCell: (string) -> Cell?

----- Build GUI -----

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "IndexScreen"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 5
screenGui.Parent = playerGui

-- Toggle tab, always visible (bottom-left, mirrors the channel button's hotkey label).
local toggleButton = Instance.new("TextButton")
toggleButton.Name = "IndexToggle"
toggleButton.AnchorPoint = Vector2.new(0, 1)
toggleButton.Position = UDim2.fromScale(0.02, 0.97)
toggleButton.Size = UDim2.fromScale(0.09, 0.05)
toggleButton.BackgroundColor3 = Colors.violet
toggleButton.Font = Enum.Font.GothamBold
toggleButton.TextSize = 14
toggleButton.TextColor3 = Color3.new(1, 1, 1)
toggleButton.Text = "INDEX [I]"
toggleButton.Parent = screenGui

local toggleCorner = Instance.new("UICorner")
toggleCorner.CornerRadius = UDim.new(0, 8)
toggleCorner.Parent = toggleButton

-- Dimmed backdrop behind the panel; a TextButton so clicking outside the panel closes it.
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

-- Main panel.
local panel = UIKit.MakePanel(screenGui)
panel.Name = "IndexPanel"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromScale(0.72, 0.78)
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

-- Header row: "Discovered X/Y" + close button.
local headerRow = Instance.new("Frame")
headerRow.BackgroundTransparency = 1
headerRow.Size = UDim2.new(1, 0, 0, 30)
headerRow.Parent = panel

local discoveredLabel = Instance.new("TextLabel")
discoveredLabel.BackgroundTransparency = 1
discoveredLabel.Size = UDim2.new(1, -40, 1, 0)
discoveredLabel.Font = Enum.Font.GothamBlack
discoveredLabel.TextSize = 22
discoveredLabel.TextColor3 = Color3.new(1, 1, 1)
discoveredLabel.TextXAlignment = Enum.TextXAlignment.Left
discoveredLabel.Parent = headerRow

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

-- Controls row: sort, filter tabs, search.
local controlsRow = Instance.new("Frame")
controlsRow.BackgroundTransparency = 1
controlsRow.Position = UDim2.fromOffset(0, 36)
controlsRow.Size = UDim2.new(1, 0, 0, 28)
controlsRow.Parent = panel

local controlsList = Instance.new("UIListLayout")
controlsList.FillDirection = Enum.FillDirection.Horizontal
controlsList.SortOrder = Enum.SortOrder.LayoutOrder
controlsList.Padding = UDim.new(0, 6)
controlsList.VerticalAlignment = Enum.VerticalAlignment.Center
controlsList.Parent = controlsRow

local function makeToggleTab(parent: Instance, text: string, layoutOrder: number): TextButton
	local button = Instance.new("TextButton")
	button.Size = UDim2.new(0, 64, 1, 0)
	button.BackgroundColor3 = Colors.panel
	button.Font = Enum.Font.GothamBold
	button.TextSize = 12
	button.TextColor3 = Colors.textDim
	button.Text = text
	button.LayoutOrder = layoutOrder
	button.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = button
	return button
end

local sortRarityButton = makeToggleTab(controlsRow, "Rarity", 1)
local sortNameButton = makeToggleTab(controlsRow, "Name", 2)

local spacer = Instance.new("Frame")
spacer.BackgroundTransparency = 1
spacer.Size = UDim2.new(0, 16, 1, 0)
spacer.LayoutOrder = 3
spacer.Parent = controlsRow

local filterAllButton = makeToggleTab(controlsRow, "All", 4)
local filterBaseButton = makeToggleTab(controlsRow, "Base", 5)
local filterFusedButton = makeToggleTab(controlsRow, "Fused", 6)
local filterFavsButton = makeToggleTab(controlsRow, "Favs", 7)

local searchBox = Instance.new("TextBox")
searchBox.Size = UDim2.new(0, 160, 1, 0)
searchBox.LayoutOrder = 8
searchBox.BackgroundColor3 = Colors.panel
searchBox.Font = Enum.Font.Gotham
searchBox.TextSize = 13
searchBox.TextColor3 = Color3.new(1, 1, 1)
searchBox.PlaceholderText = "Search..."
searchBox.PlaceholderColor3 = Colors.textFaint
searchBox.ClearTextOnFocus = false
searchBox.Text = ""
searchBox.Parent = controlsRow

local searchCorner = Instance.new("UICorner")
searchCorner.CornerRadius = UDim.new(0, 6)
searchCorner.Parent = searchBox

local searchPadding = Instance.new("UIPadding")
searchPadding.PaddingLeft = UDim.new(0, 8)
searchPadding.Parent = searchBox

-- Body: grid (left) + detail panel (right).
local bodyRow = Instance.new("Frame")
bodyRow.BackgroundTransparency = 1
bodyRow.Position = UDim2.fromOffset(0, 72)
bodyRow.Size = UDim2.new(1, 0, 1, -72)
bodyRow.Parent = panel

local gridScroll = Instance.new("ScrollingFrame")
gridScroll.Size = UDim2.new(0.66, -8, 1, 0)
gridScroll.BackgroundTransparency = 1
gridScroll.BorderSizePixel = 0
gridScroll.ScrollBarThickness = 6
gridScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
gridScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
gridScroll.Parent = bodyRow

local gridLayout = Instance.new("UIGridLayout")
gridLayout.CellSize = UDim2.fromOffset(96, 96)
gridLayout.CellPadding = UDim2.fromOffset(8, 8)
gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
gridLayout.Parent = gridScroll

-- Detail panel.
local detailPanel = UIKit.MakePanel(bodyRow)
detailPanel.AnchorPoint = Vector2.new(1, 0)
detailPanel.Position = UDim2.fromScale(1, 0)
detailPanel.Size = UDim2.fromScale(0.32, 1)
detailPanel.Parent = bodyRow

local detailPadding = Instance.new("UIPadding")
detailPadding.PaddingLeft = UDim.new(0, 12)
detailPadding.PaddingRight = UDim.new(0, 12)
detailPadding.PaddingTop = UDim.new(0, 12)
detailPadding.Parent = detailPanel

local detailList = Instance.new("UIListLayout")
detailList.SortOrder = Enum.SortOrder.LayoutOrder
detailList.Padding = UDim.new(0, 6)
detailList.Parent = detailPanel

local detailNameLabel = UIKit.MakeLabel(detailPanel, 1, Color3.new(1, 1, 1), 20)
local detailRarityLabel = UIKit.MakeLabel(detailPanel, 2, Colors.textDim, 14)
local detailStatsLabel = UIKit.MakeLabel(detailPanel, 3, Colors.textDim, 13)
detailStatsLabel.TextWrapped = true
detailStatsLabel.Size = UDim2.new(1, 0, 0, 80)

local equipButton = UIKit.MakeButton(detailPanel, "EQUIP", 14)
equipButton.LayoutOrder = 4
equipButton.Size = UDim2.new(1, 0, 0, 30)

local favoriteButton = UIKit.MakeButton(detailPanel, "☆ FAVORITE", 14)
favoriteButton.LayoutOrder = 5
favoriteButton.Size = UDim2.new(1, 0, 0, 30)

local dismantleButton = UIKit.MakeButton(detailPanel, "DISMANTLE", 14)
dismantleButton.LayoutOrder = 6
dismantleButton.Size = UDim2.new(1, 0, 0, 30)
dismantleButton.BackgroundColor3 = Color3.fromHex("#ff4d6d")

local detailEmptyLabel = UIKit.MakeLabel(detailPanel, 7, Colors.textFaint, 13)
detailEmptyLabel.Text = "Select an essence to see details."
detailEmptyLabel.TextWrapped = true
detailEmptyLabel.Size = UDim2.new(1, 0, 0, 40)

----- Cells -----

local function buildCell(def: EssenceDefs.EssenceDef): Cell
	local frame = Instance.new("TextButton")
	frame.Name = def.id
	frame.BackgroundColor3 = Colors.panel
	frame.AutoButtonColor = true
	frame.Text = ""
	frame.Parent = gridScroll

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = frame

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Parent = frame

	local swatch = Instance.new("Frame")
	swatch.Size = UDim2.fromScale(0.4, 0.4)
	swatch.Position = UDim2.fromScale(0.3, 0.08)
	swatch.BorderSizePixel = 0
	swatch.Parent = frame

	local swatchCorner = Instance.new("UICorner")
	swatchCorner.CornerRadius = UDim.new(1, 0)
	swatchCorner.Parent = swatch

	local nameLabel = Instance.new("TextLabel")
	nameLabel.BackgroundTransparency = 1
	nameLabel.Size = UDim2.new(1, -8, 0, 28)
	nameLabel.Position = UDim2.fromScale(0, 0.55)
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.TextSize = 11
	nameLabel.TextColor3 = Color3.new(1, 1, 1)
	nameLabel.TextWrapped = true
	nameLabel.Parent = frame

	local countLabel = Instance.new("TextLabel")
	countLabel.BackgroundTransparency = 1
	countLabel.AnchorPoint = Vector2.new(1, 1)
	countLabel.Position = UDim2.new(1, -4, 1, -2)
	countLabel.Size = UDim2.fromOffset(40, 16)
	countLabel.Font = Enum.Font.GothamBold
	countLabel.TextSize = 12
	countLabel.TextColor3 = Colors.textDim
	countLabel.TextXAlignment = Enum.TextXAlignment.Right
	countLabel.Parent = frame

	local newLabel = Instance.new("TextLabel")
	newLabel.BackgroundTransparency = 1
	newLabel.Position = UDim2.fromOffset(2, 2)
	newLabel.Size = UDim2.fromOffset(36, 14)
	newLabel.Font = Enum.Font.GothamBlack
	newLabel.TextSize = 11
	newLabel.TextColor3 = Colors.cyan
	newLabel.Text = "NEW"
	newLabel.Visible = false
	newLabel.Parent = frame

	local equippedLabel = Instance.new("TextLabel")
	equippedLabel.BackgroundTransparency = 1
	equippedLabel.AnchorPoint = Vector2.new(1, 0)
	equippedLabel.Position = UDim2.new(1, -2, 0, 2)
	equippedLabel.Size = UDim2.fromOffset(16, 14)
	equippedLabel.Font = Enum.Font.GothamBlack
	equippedLabel.TextSize = 12
	equippedLabel.TextColor3 = Colors.violetBright
	equippedLabel.Text = "★"
	equippedLabel.Visible = false
	equippedLabel.Parent = frame

	frame.MouseButton1Click:Connect(function()
		onCellClicked(def.id)
	end)

	return {
		frame = frame,
		stroke = stroke,
		swatch = swatch,
		nameLabel = nameLabel,
		countLabel = countLabel,
		newLabel = newLabel,
		equippedLabel = equippedLabel,
		def = def,
	}
end

for _, def in EssenceDefs.All do
	cells[def.id] = buildCell(def)
end

----- Sort / filter / search -----

local function matchesFilter(def: EssenceDefs.EssenceDef, entry: PlayerState.IndexEntry?): boolean
	if filterMode == "Base" then
		return def.fusionDepth == 0
	elseif filterMode == "Fused" then
		return def.fusionDepth > 0
	elseif filterMode == "Favs" then
		return entry ~= nil and entry.fav
	end
	return true
end

local function matchesSearch(def: EssenceDefs.EssenceDef): boolean
	if searchText == "" then
		return true
	end
	return string.find(string.lower(def.displayName), string.lower(searchText), 1, true) ~= nil
end

refreshCell = function(essenceId: string)
	local cell = cells[essenceId]
	local def = cell.def
	local entry = PlayerState.Current.index[essenceId]
	local discovered = entry ~= nil

	cell.frame.Visible = matchesFilter(def, entry) and matchesSearch(def)

	if discovered then
		local rarityColor = RarityLadder.GetColor(def.rarity)
		cell.stroke.Color = rarityColor
		cell.swatch.BackgroundColor3 = def.aura.coreColor
		cell.nameLabel.Text = def.displayName
		cell.countLabel.Text = `×{(entry :: PlayerState.IndexEntry).count}`
		cell.newLabel.Visible = PlayerState.NewlyDiscovered[essenceId] == true
	else
		cell.stroke.Color = UNDISCOVERED_COLOR
		cell.swatch.BackgroundColor3 = UNDISCOVERED_COLOR
		cell.nameLabel.Text = "???"
		cell.countLabel.Text = ""
		cell.newLabel.Visible = false
	end

	cell.equippedLabel.Visible = discovered and PlayerState.Current.equippedEssenceId == essenceId
end

-- Creates a cell on demand for an id not covered by the initial EssenceDefs.All pass
-- (i.e. a fusion result - PRD §7.5: "endless combos auto-fill the Index"). Returns nil if
-- the id can't be resolved yet (e.g. fusedDefs hasn't synced this id down yet).
ensureCell = function(essenceId: string): Cell?
	local existing = cells[essenceId]
	if existing ~= nil then
		return existing
	end
	local def = EssenceRegistry.Resolve(essenceId, PlayerState.Current.fusedDefs)
	if def == nil then
		return nil
	end
	local cell = buildCell(def)
	cells[essenceId] = cell
	applySort()
	return cell
end

refreshAllCells = function()
	for essenceId in PlayerState.Current.index do
		ensureCell(essenceId)
	end
	for essenceId in cells do
		refreshCell(essenceId)
	end
end

applySort = function()
	local ids = {}
	for essenceId in cells do
		table.insert(ids, essenceId)
	end
	table.sort(ids, function(a, b)
		local defA, defB = cells[a].def, cells[b].def
		if sortMode == "Name" then
			return defA.displayName < defB.displayName
		end
		local orderA = RarityLadder.Get(defA.rarity).order
		local orderB = RarityLadder.Get(defB.rarity).order
		if orderA ~= orderB then
			return orderA < orderB
		end
		return defA.displayName < defB.displayName
	end)
	for i, essenceId in ids do
		cells[essenceId].frame.LayoutOrder = i
	end
end

local function setActiveTab(buttons: { TextButton }, active: TextButton)
	for _, button in buttons do
		button.BackgroundColor3 = if button == active then Colors.violet else Colors.panel
	end
end

local sortButtons = { sortRarityButton, sortNameButton }
local filterButtons = { filterAllButton, filterBaseButton, filterFusedButton, filterFavsButton }

sortRarityButton.MouseButton1Click:Connect(function()
	sortMode = "Rarity"
	setActiveTab(sortButtons, sortRarityButton)
	applySort()
end)

sortNameButton.MouseButton1Click:Connect(function()
	sortMode = "Name"
	setActiveTab(sortButtons, sortNameButton)
	applySort()
end)

filterAllButton.MouseButton1Click:Connect(function()
	filterMode = "All"
	setActiveTab(filterButtons, filterAllButton)
	refreshAllCells()
end)

filterBaseButton.MouseButton1Click:Connect(function()
	filterMode = "Base"
	setActiveTab(filterButtons, filterBaseButton)
	refreshAllCells()
end)

filterFusedButton.MouseButton1Click:Connect(function()
	filterMode = "Fused"
	setActiveTab(filterButtons, filterFusedButton)
	refreshAllCells()
end)

filterFavsButton.MouseButton1Click:Connect(function()
	filterMode = "Favs"
	setActiveTab(filterButtons, filterFavsButton)
	refreshAllCells()
end)

searchBox:GetPropertyChangedSignal("Text"):Connect(function()
	searchText = searchBox.Text
	refreshAllCells()
end)

setActiveTab(sortButtons, sortRarityButton)
setActiveTab(filterButtons, filterAllButton)
applySort()

----- Detail panel -----

refreshDetail = function()
	local essenceId = selectedEssenceId
	if essenceId == nil then
		detailNameLabel.Visible = false
		detailRarityLabel.Visible = false
		detailStatsLabel.Visible = false
		equipButton.Visible = false
		favoriteButton.Visible = false
		dismantleButton.Visible = false
		detailEmptyLabel.Visible = true
		return
	end

	local entry = PlayerState.Current.index[essenceId]
	local discovered = entry ~= nil
	local def = EssenceRegistry.Resolve(essenceId, PlayerState.Current.fusedDefs)

	detailEmptyLabel.Visible = false
	detailNameLabel.Visible = true
	detailRarityLabel.Visible = true
	detailStatsLabel.Visible = true

	if not discovered or def == nil then
		detailNameLabel.Text = "???"
		detailRarityLabel.Text = "Not yet discovered"
		detailRarityLabel.TextColor3 = Colors.textFaint
		detailStatsLabel.Text = "Channel to find this essence."
		equipButton.Visible = false
		favoriteButton.Visible = false
		dismantleButton.Visible = false
		return
	end

	local ownedEntry = entry :: PlayerState.IndexEntry

	detailNameLabel.Text = def.displayName
	detailRarityLabel.Text = def.rarity
	detailRarityLabel.TextColor3 = RarityLadder.GetColor(def.rarity)
	local firstSeenText = os.date("%Y-%m-%d", ownedEntry.firstSeen)
	detailStatsLabel.Text =
		`Luck +{def.trait.luck}\nOwned ×{ownedEntry.count}\nFirst seen {firstSeenText}\nTags: {table.concat(def.tags, ", ")}`

	equipButton.Visible = true
	favoriteButton.Visible = true
	dismantleButton.Visible = true

	local isEquipped = PlayerState.Current.equippedEssenceId == essenceId
	equipButton.Text = if isEquipped then "EQUIPPED" else "EQUIP"
	equipButton.Active = not isEquipped
	equipButton.BackgroundTransparency = if isEquipped then 0.5 else 0

	favoriteButton.Text = if ownedEntry.fav then "★ FAVORITED" else "☆ FAVORITE"

	local canDismantle = ownedEntry.count > 1
	dismantleButton.Text = if canDismantle then `DISMANTLE (+{def.shardValue})` else "DISMANTLE"
	dismantleButton.Active = canDismantle
	dismantleButton.BackgroundTransparency = if canDismantle then 0 else 0.5
end

onCellClicked = function(essenceId: string)
	selectedEssenceId = essenceId
	PlayerState.NewlyDiscovered[essenceId] = nil
	refreshDetail()
	refreshCell(essenceId)
end

equipButton.MouseButton1Click:Connect(function()
	if selectedEssenceId ~= nil then
		PlayerState.EquipEssence(selectedEssenceId)
	end
end)

favoriteButton.MouseButton1Click:Connect(function()
	if selectedEssenceId ~= nil then
		PlayerState.ToggleFavorite(selectedEssenceId)
	end
end)

dismantleButton.MouseButton1Click:Connect(function()
	if selectedEssenceId ~= nil then
		PlayerState.DismantleEssence(selectedEssenceId)
	end
end)

----- Header + open/close -----

-- Counts against the static catalog only - fusion results are open-ended (PRD §7.5), so
-- folding them into this ratio would make "X/Y" a moving, meaningless target. This matches
-- AscensionRules' indexPercent milestone denominator for the same reason.
local function refreshHeader()
	local total = #EssenceDefs.All
	local discovered = 0
	for essenceId in PlayerState.Current.index do
		if EssenceDefs.ById[essenceId] ~= nil then
			discovered += 1
		end
	end
	discoveredLabel.Text = `Discovered {discovered}/{total}`
end

local function setOpen(open: boolean)
	isOpen = open
	backdrop.Visible = open
	panel.Visible = open
	if open then
		PlayerState.OpenScreen("Index")
		refreshHeader()
		refreshAllCells()
		refreshDetail()
	end
end

PlayerState.ScreenOpened.Event:Connect(function(screenName: string)
	if screenName ~= "Index" and isOpen then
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
	if input.KeyCode == Enum.KeyCode.I then
		setOpen(not isOpen)
	elseif input.KeyCode == Enum.KeyCode.Escape and isOpen then
		setOpen(false)
	end
end)

PlayerState.Changed.Event:Connect(function(_state: PlayerState.State)
	refreshHeader()
	refreshAllCells()
	refreshDetail()
end)

refreshHeader()
refreshAllCells()
refreshDetail()
