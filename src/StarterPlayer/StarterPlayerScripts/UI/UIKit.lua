--!strict
-- Shared UI building blocks + cosmic-void theme colors (PRD §1), so HUD/Index/Reveal never
-- redefine the same panel/label code or let the palette drift between screens.

local UIKit = {}

UIKit.Colors = {
	panel = Color3.fromRGB(10, 10, 20),
	violet = Color3.fromHex("#8b5cf6"),
	violetBright = Color3.fromHex("#a982ff"),
	cyan = Color3.fromHex("#37e0e8"),
	shardBlue = Color3.fromHex("#7fd4ff"),
	textDim = Color3.fromRGB(200, 200, 210),
	textFaint = Color3.fromRGB(160, 160, 175),
}

function UIKit.MakePanel(parent: Instance): Frame
	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = UIKit.Colors.panel
	frame.BackgroundTransparency = 0.15
	frame.BorderSizePixel = 0
	frame.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = frame
	return frame
end

function UIKit.MakeLabel(parent: Instance, layoutOrder: number, textColor: Color3, textSize: number): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, -10, 0, textSize + 6)
	label.Font = Enum.Font.GothamBold
	label.TextSize = textSize
	label.TextColor3 = textColor
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.LayoutOrder = layoutOrder
	label.Parent = parent
	return label
end

function UIKit.MakeButton(parent: Instance, text: string, textSize: number): TextButton
	local button = Instance.new("TextButton")
	button.BackgroundColor3 = UIKit.Colors.violet
	button.AutoButtonColor = true
	button.Font = Enum.Font.GothamBold
	button.TextColor3 = Color3.new(1, 1, 1)
	button.TextSize = textSize
	button.Text = text
	button.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = button
	return button
end

return UIKit
