--!strict
local Style = {}
local rgb = Color3.fromRGB
Style.ink = rgb(53, 26, 42)
Style.gold = Color3.fromHex("FFBD22")
Style.blue = Color3.fromHex("278CEC")
Style.green = Color3.fromHex("54CE25")
Style.gray = Color3.fromHex("8B8794")
Style.cream = Color3.fromHex("FFF3CD")
local white = Color3.new(1,1,1)

function Style.skin(object: GuiObject, color: Color3, radius: number)
	object.BackgroundColor3 = white
	object.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = object
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = Style.ink
	stroke.Thickness = 3
	stroke.Parent = object
	local gloss = Instance.new("UIGradient")
	gloss.Rotation = 90
	gloss.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, color:Lerp(white, 0.72)),
		ColorSequenceKeypoint.new(0.18, color:Lerp(white, 0.30)),
		ColorSequenceKeypoint.new(0.48, color),
		ColorSequenceKeypoint.new(0.9, color),
		ColorSequenceKeypoint.new(1, color:Lerp(Style.ink, 0.4)),
	})
	gloss.Parent = object
end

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

function Style.plate(parent: Instance, pos: UDim2, size: UDim2, color: Color3, radius: number): Frame
	local plate = Style.frame(parent, pos, size)
	plate.BackgroundTransparency = 0
	Style.skin(plate, color, radius)
	return plate
end

function Style.button(parent: Instance, value: string, pos: UDim2, size: UDim2, color: Color3, radius: number): TextButton
	local button = Instance.new("TextButton")
	button.Text = ""
	button.Position = pos
	button.Size = size
	Style.skin(button, color, radius)
	button.Parent = parent
	Style.label(button, value, UDim2.fromOffset(3, 0), UDim2.new(1,-6,1,0), 26).Name = "Caption"
	return button
end

function Style.coin(parent: Instance, pos: UDim2, diameter: number)
	local coin = Style.plate(parent, pos, UDim2.fromOffset(diameter, diameter), Style.gold, diameter)
	Style.label(coin, "★", UDim2.fromScale(0,0), UDim2.fromScale(1,1), diameter-4).TextColor3 = Color3.fromHex("FFE985")
end

return Style
