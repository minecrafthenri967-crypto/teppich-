--!strict
-- HUD look = the user's UI kit images (docs/references/ui/ui_kit.jpg, cut out in assets/ui/kit).
-- Code only places them and writes live text on top; nothing is redrawn with frames or gradients.
local Global = require(game:GetService("ReplicatedStorage").Shared.Config.Global)

local Style = {}
local ui = Global.uiImages
Style.ink = Color3.fromRGB(53, 26, 42)
Style.gold = Color3.fromHex("FFBD22")
Style.green = Color3.fromHex("54CE25")
Style.gray = Color3.fromHex("8B8794")
-- tints for the green kit button (ImageColor3 multiplies the image)
Style.tintNormal = Color3.new(1, 1, 1)
Style.tintGray = Color3.fromRGB(150, 150, 150)
Style.tintGold = Color3.fromRGB(255, 200, 60)
local white = Color3.new(1, 1, 1)

function Style.frame(parent: Instance, pos: UDim2, size: UDim2): Frame
	local frame = Instance.new("Frame")
	frame.BackgroundTransparency = 1
	frame.Size = size
	frame.Position = pos
	frame.Parent = parent
	return frame
end

function Style.label(parent: Instance, value: string, pos: UDim2, size: UDim2, maxSize: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Position = pos
	label.Size = size
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.Text = value
	label.TextColor3 = white
	label.TextStrokeTransparency = 0
	label.TextStrokeColor3 = Style.ink
	label.TextScaled = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = maxSize
	limit.Parent = label
	label.Parent = parent
	return label
end

-- A kit image. slice = {left, top, right, bottom} in image pixels keeps the outline crisp when stretched.
function Style.image(parent: Instance, key: string, pos: UDim2, size: UDim2, slice: {number}?, sliceScale: number?): ImageLabel
	local image = Instance.new("ImageLabel")
	image.BackgroundTransparency = 1
	image.Image = ui[key]
	image.Position = pos
	image.Size = size
	if slice then
		image.ScaleType = Enum.ScaleType.Slice
		image.SliceCenter = Rect.new(slice[1], slice[2], slice[3], slice[4])
		image.SliceScale = sliceScale or 1
	else
		image.ScaleType = Enum.ScaleType.Fit
	end
	image.Parent = parent
	return image
end

-- A kit image that can be clicked.
function Style.imageButton(parent: Instance, key: string, pos: UDim2, size: UDim2, slice: {number}?, sliceScale: number?): ImageButton
	local button = Instance.new("ImageButton")
	button.BackgroundTransparency = 1
	button.Image = ui[key]
	button.Position = pos
	button.Size = size
	button.AutoButtonColor = true
	if slice then
		button.ScaleType = Enum.ScaleType.Slice
		button.SliceCenter = Rect.new(slice[1], slice[2], slice[3], slice[4])
		button.SliceScale = sliceScale or 1
	else
		button.ScaleType = Enum.ScaleType.Fit
	end
	button.Parent = parent
	return button
end

-- Green kit pill button (587 x 191) stretched horizontally, with a caption child named "Caption".
function Style.button(parent: Instance, value: string, pos: UDim2, size: UDim2, maxText: number?): ImageButton
	local button = Style.imageButton(parent, "btnGreen", pos, size, {96, 60, 491, 131}, 0.26)
	Style.label(button, value, UDim2.new(0, 8, 0, 3), UDim2.new(1, -16, 1, -8), maxText or 26).Name = "Caption"
	return button
end

-- Cream window panel with the red X in its top-right corner; returns panel and its close button.
function Style.window(parent: Instance, pos: UDim2, size: UDim2): (ImageLabel, TextButton)
	local panel = Style.image(parent, "window", pos, size, {130, 130, 535, 430}, 0.5)
	panel.Active = true
	local close = Instance.new("TextButton")
	close.Text = ""
	close.BackgroundTransparency = 1
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, 0, 0, 0)
	close.Size = UDim2.fromOffset(60, 60) -- covers the kit's X (image px 558..651, 12..100 at slice scale 0.5)
	close.Parent = panel
	return panel, close
end

function Style.coin(parent: Instance, pos: UDim2, diameter: number): ImageLabel
	return Style.image(parent, "coin", pos, UDim2.fromOffset(diameter, diameter))
end

return Style
