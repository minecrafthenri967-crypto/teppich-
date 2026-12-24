--!strict
-- Ui: the building kit of the whole interface. One look everywhere: calm dark surfaces, off-white words and a single
-- accent colour for what can be bought or is moving forward; red only warns. Words on the accent turn dark by themselves.
-- Titles and numbers: Oswald, small print: Montserrat. Movement and effects: Hud/Juice. Design: Figma "Teppich UI".
local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")
local Sfx = require(script.Parent.Parent.Wipe.Sfx)
local Juice = require(script.Parent.Juice)

local Ui = {}

local hex = Color3.fromHex
local WHITE = Color3.new(1, 1, 1)
Ui.font = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
Ui.small = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold)
local SMALL = 27 -- texts below this size are small print
Ui.ink = hex("121419") -- shades, and words on the accent
Ui.words = hex("F4F1EA") -- normal text
Ui.white = Ui.words
Ui.soft = hex("A3A9B6") -- quiet text
Ui.accent = hex("FFC23D")
-- main, lip and light top of every colour. The names are roles from the first look: green, yellow and orange are the
-- accent, everything else that was colourful is a raised dark surface now.
local ACCENT, RAISED = { Ui.accent, hex("C98A0C"), hex("FFD06A") }, { hex("2A2E37"), hex("1B1E25"), hex("333843") }
Ui.colors = {
	green = ACCENT, yellow = ACCENT, orange = ACCENT,
	red = { hex("D9434A"), hex("8E2429"), hex("EC6A6F") },
	blue = RAISED, purple = RAISED, pink = RAISED, teal = RAISED, grey = RAISED, white = RAISED,
	card = { hex("20232A"), hex("20232A"), hex("262A32") }, -- on the sheet of a window
	paper = { hex("16181D"), hex("16181D"), hex("1B1E24") }, -- the sheet itself
	glass = { hex("16181D"), hex("16181D"), hex("16181D") }, -- see-through, for what lies over the game all the time
} :: { [string]: { Color3 } }

-- bright colours for things in the world: party lights, the flying carpets of the film
Ui.party = { hex("F0102A"), hex("0A78FF"), hex("1FD60F"), hex("8E14F5"), hex("FF7300"), hex("00B2D6") }

local LIP = 5
local CORNER = 16

function Ui.frame(parent: Instance?, pos: UDim2, size: UDim2): Frame
	local frame = Instance.new("Frame")
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Position, frame.Size = pos, size
	frame.Parent = parent
	return frame
end

function Ui.round(target: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = target
end

function Ui.outline(target: Instance, thickness: number, color: Color3?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = thickness
	stroke.Color = color or Ui.ink
	if target:IsA("TextLabel") then
		stroke.ApplyStrokeMode, stroke.LineJoinMode = Enum.ApplyStrokeMode.Contextual, Enum.LineJoinMode.Bevel -- keeps the holes in O and 0 open
	else
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	end
	stroke.Parent = target
	return stroke
end

local function shades(pair: { Color3 }): ColorSequence
	return ColorSequence.new(pair[3], pair[1])
end

-- the surface a thing lies on: the nearest face of a card or button, or the track of a bar
local function ground(thing: Instance): Instance?
	local at = thing.Parent
	while at and not at:IsA("LayerCollector") do
		if at.Name == "Face" or at.Name == "Track" then return at end
		at = at.Parent
	end
	return nil
end
local function tint(label: TextLabel)
	local face = ground(label)
	local card = if face and face.Name == "Face" then face.Parent else nil
	label.TextColor3 = if card and card:GetAttribute("Accent") then Ui.ink else label:GetAttribute("Ink") :: Color3
end

-- a face from light to dark, a hair of light around it; buttons (lip) stand on a dark edge
local function dress(base: GuiObject, color: string, r: number, lip: number): Frame
	local pair = Ui.colors[color]
	local glass = color == "glass"
	base:SetAttribute("Color", color)
	base:SetAttribute("Accent", pair == ACCENT or nil)
	base.BackgroundTransparency, base.BackgroundColor3 = if glass then 0.18 else 0, pair[2]
	Ui.round(base, r)
	local face = Ui.frame(base, UDim2.new(), UDim2.new(1, 0, 1, -lip))
	face.Name = "Face"
	face.BackgroundTransparency, face.BackgroundColor3 = if glass then 1 else 0, WHITE
	Ui.round(face, r)
	local gradient = Instance.new("UIGradient")
	gradient.Name = "Shade"
	gradient.Rotation, gradient.Color = 90, shades(pair)
	gradient.Parent = face
	local edge = Ui.outline(base, 1.5, WHITE)
	edge.Name, edge.Transparency = "Edge", 0.9
	return face
end

-- A card. Returns the whole card (move, size and hide this one) and its face (put content here).
function Ui.card(parent: Instance?, pos: UDim2, size: UDim2, color: string?, radius: number?): (Frame, Frame)
	local base = Ui.frame(parent, pos, size)
	return base, dress(base, color or "paper", radius or CORNER, 0)
end

function Ui.recolor(card: GuiObject, color: string)
	if card:GetAttribute("Color") == color then return end
	local pair = Ui.colors[color]
	local accent = pair == ACCENT or nil
	card:SetAttribute("Color", color)
	card.BackgroundColor3 = pair[2]
	local face = card:FindFirstChild("Face")
	local gradient = face and face:FindFirstChild("Shade")
	if gradient and gradient:IsA("UIGradient") then gradient.Color = shades(pair) end
	if card:GetAttribute("Accent") == accent then return end
	card:SetAttribute("Accent", accent)
	for _, label in card:GetDescendants() do
		if label:IsA("TextLabel") and label:GetAttribute("Ink") then tint(label) end
	end
end

function Ui.text(parent: Instance?, value: string, pos: UDim2, size: UDim2, maxSize: number, color: Color3?, align: Enum.TextXAlignment?): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position, label.Size = pos, size
	label.FontFace = if maxSize < SMALL then Ui.small else Ui.font
	label.Text = value
	label.TextScaled = true
	label.TextWrapped = true
	label.TextXAlignment = align or Enum.TextXAlignment.Center
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = maxSize
	limit.Parent = label
	label.Parent = parent
	label:SetAttribute("Ink", color or Ui.words)
	tint(label)
	local face = ground(label)
	if not face or face.Name == "Track" then Ui.outline(label, math.clamp(maxSize * 0.06, 1.6, 4)) end -- free over the picture
	return label
end

-- the colour of a big word: the accent, a warning or plain
function Ui.burn(label: TextLabel, color: string)
	label:SetAttribute("Ink", if Ui.colors[color] == ACCENT then Ui.accent elseif color == "red" then Ui.colors.red[3] else Ui.words)
	tint(label)
end

Ui.setIcon = Juice.setImage
function Ui.icon(parent: Instance?, name: string, pos: UDim2, pixels: number): ImageLabel
	local image = Juice.image(parent, name, pos, pixels)
	image.AnchorPoint = Vector2.zero
	image.ScaleType = Enum.ScaleType.Fit
	return image
end

-- a white line symbol (Juice.glyphs) for menus
function Ui.glyph(parent: Instance?, name: string, pos: UDim2, pixels: number, color: Color3?): ImageLabel
	local image = Ui.icon(parent, name, pos, pixels)
	Juice.setGlyph(image, name)
	image.ImageColor3 = color or Ui.words
	return image
end

-- The real thing from the world as a picture. from: where the camera stands, seen from its middle.
function Ui.model(parent: Instance, source: Instance, pos: UDim2, size: UDim2, from: Vector3?): ViewportFrame
	local view = Instance.new("ViewportFrame")
	view.BackgroundTransparency = 1
	view.Position, view.Size = pos, size
	view.Ambient, view.LightColor = Color3.fromRGB(165, 165, 175), Color3.fromRGB(255, 250, 240)
	view.LightDirection = Vector3.new(-1, -1.4, -0.8)
	local copy = source:Clone()
	local model: Model
	if copy:IsA("Model") then
		model = copy
	else
		model = Instance.new("Model")
		copy.Parent = model
	end
	local world = Instance.new("WorldModel")
	model.Parent = world
	world.Parent = view
	local cf, extents = model:GetBoundingBox()
	local camera = Instance.new("Camera")
	camera.FieldOfView = 28
	camera.CFrame = CFrame.lookAt(cf.Position + (from or Vector3.new(-1, 0.45, 0.7)).Unit * (extents.Magnitude / 2 / math.sin(math.rad(14))), cf.Position)
	camera.Parent = view
	view.CurrentCamera = camera
	view.Parent = parent
	return view
end

export type Button = { button: TextButton, face: Frame, caption: TextLabel?, icon: ImageLabel?, setColor: (string) -> (), setEnabled: (boolean, string?) -> (), isEnabled: () -> boolean }

-- A push button. The clickable part never moves; its body grows under the pointer, sinks while pressed and lets pieces fly
-- on release. Light runs over it as long as it can be used.
function Ui.button(parent: Instance?, pos: UDim2, size: UDim2, color: string, caption: string?, iconName: string?, maxText: number?): Button
	local button = Instance.new("TextButton")
	button.Text = ""
	button.AutoButtonColor = false
	button.BackgroundTransparency = 1
	button.Position, button.Size = pos, size
	local body = Ui.frame(button, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1))
	body.Name = "Body"
	body.AnchorPoint = Vector2.new(0.5, 0.5)
	local face = dress(body, color, CORNER - 4, LIP)
	local scale = Instance.new("UIScale")
	scale.Parent = body
	local glyph = iconName and string.match(iconName, "^glyph:(.+)$") -- "glyph:shop": the line symbol instead of the sticker
	local icon = if iconName then (if glyph then Ui.glyph else Ui.icon)(face, glyph or iconName, if caption then UDim2.new(0, 4, 0.5, 0) else UDim2.fromScale(0.5, 0.5), 50) else nil
	if icon then icon.AnchorPoint = if caption then Vector2.new(0, 0.5) else Vector2.new(0.5, 0.5) end
	local label = if caption
		then Ui.text(face, caption, UDim2.new(0, if icon then 56 else 8, 0, 4), UDim2.new(1, if icon then -66 else -16, 1, -8), maxText or 26, Ui.white)
		else nil
	if label then label.Name = "Caption" end
	local down, hover = false, false
	local enabled = true -- not Interactable: a click would fall through to the shade behind the window and close it
	Juice.gleam(face, CORNER - 4, function() return if not enabled or not body:GetAttribute("Accent") then nil elseif hover then 1.2 else 6 end)
	local motion: Tween? = nil
	local function move()
		if GuiService.ReducedMotionEnabled then return end
		if motion then motion:Cancel() end
		local pressed = down and enabled
		local goal = if pressed then 0.9 elseif hover and enabled then 1.04 else 1
		local tween = TweenService:Create(scale, TweenInfo.new(if pressed then 0.07 else 0.22, Enum.EasingStyle.Back), { Scale = goal })
		motion = tween
		tween:Play()
	end
	button.MouseEnter:Connect(function()
		hover = true
		move()
		if enabled then Sfx.play("uiClick", 0.1, 1.6) end
	end)
	button.MouseLeave:Connect(function() hover, down = false, false; move() end)
	button.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			down = true
			move()
			Sfx.play(if enabled then "uiClick" else "denied", 0.45)
		end
	end)
	button.InputEnded:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
		if down and enabled then Juice.burst(body, { "glint" }, 6, math.min(110, body.AbsoluteSize.Y * 1.1), nil, 26) end
		down = false
		move()
	end)
	button.Parent = parent
	local current = color
	return {
		button = button, face = face, caption = label, icon = icon,
		setColor = function(name) current = name; Ui.recolor(body, name) end,
		setEnabled = function(on, off)
			if on ~= enabled then
				enabled = on
				move()
			end
			Ui.recolor(body, if on then current else off or "grey")
		end,
		isEnabled = function() return enabled end,
	}
end

-- A progress bar; returns the frame and a setter (0..1).
function Ui.bar(parent: Instance?, pos: UDim2, size: UDim2, color: string): (Frame, (number, boolean?) -> ())
	local radius = math.min(12, size.Y.Offset / 2)
	local track = Ui.frame(parent, pos, size)
	track.BackgroundTransparency = 0
	track.Name = "Track"
	track.BackgroundColor3 = hex("343945")
	Ui.round(track, radius)
	local fill = Ui.frame(track, UDim2.new(), UDim2.fromScale(0, 1))
	fill.BackgroundTransparency, fill.BackgroundColor3 = 0, if color == "red" then Ui.colors.red[1] else Ui.accent
	Ui.round(fill, radius)
	local previous, motion = -1, nil :: Tween?
	return track, function(fraction, instant)
		local amount = math.clamp(fraction, 0, 1)
		if amount == previous then return end
		previous = amount
		if motion then motion:Cancel() end
		local goal = UDim2.fromScale(amount, 1)
		fill.Visible = amount > 0
		if instant or amount == 0 or GuiService.ReducedMotionEnabled then
			fill.Size = goal
		else
			local tween = TweenService:Create(fill, TweenInfo.new(0.18, Enum.EasingStyle.Quad), { Size = goal })
			motion = tween
			tween:Play()
		end
	end
end

-- shows something with a jump: it shoots past its size and swings back
function Ui.pop(target: GuiObject, from: number?)
	target.Visible = true
	local scale = Juice.scale(target)
	if GuiService.ReducedMotionEnabled then
		scale.Scale = 1
		return
	end
	scale.Scale = from or 0.5
	TweenService:Create(scale, TweenInfo.new(0.38, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

-- money that jumps out of something in the world
function Ui.float(adornee: BasePart, text: string)
	local board = Instance.new("BillboardGui")
	board.Size = UDim2.fromOffset(240, 70)
	board.StudsOffsetWorldSpace = Vector3.new(0, 2, 0)
	board.AlwaysOnTop = true
	board.MaxDistance = 80
	local label = Ui.text(board, text, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 0.9), 54, Ui.white)
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	Ui.burn(label, "green")
	board.Parent = adornee
	Ui.pop(label, 0.2)
	TweenService:Create(board, TweenInfo.new(1, Enum.EasingStyle.Quad), { StudsOffsetWorldSpace = Vector3.new(0, 6.5, 0) }):Play()
	task.delay(1, function() board:Destroy() end)
end

return Ui
