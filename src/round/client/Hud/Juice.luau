--!strict
-- Juice: the pictures of the interface and everything that makes it feel alive - flying coins, bursts, confetti, light
-- rays, rolling numbers, the flash at the edge of the screen and the kick of the camera. One pool of pieces, one ticker.
-- Everything here is decoration: with reduced motion switched on it does nothing.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Juice = {}
local player = Players.LocalPlayer

---------------------------------------------------------------------------------------------------- pictures

-- drawn by assets/blender/toon/icons.py: 16 stickers of 256 px per sheet, and white shapes that get tinted here
local SHEETS = { "rbxassetid://140630041354998", "rbxassetid://72384031144922", "rbxassetid://113906497858705" }
local ICONS: { [string]: number } = {
	money = 0, gem = 1, collection = 2, missions = 3, upgrades = 4, shop = 5, cursor = 6, quest = 7,
	hose = 8, shampoo = 9, scrub = 10, squeegee = 11, star = 12, starEmpty = 13, check = 14, lock = 15,
	mountain = 16, home = 17, sell = 18, wait = 19, music = 20, handBrush = 21, deckBrush = 22, powerBrush = 23,
	polisher = 24, rideOn = 25, vacuumRobot = 26, washer = 27, drone = 28, forklift = 29, crane = 30, close = 31,
	mouse = 32, bolt = 33, prestige = 34, worker = 35,
	teeth = 36, key = 37, ring = 38, glasses = 39, sock = 40, purse = 41, controller = 42, duck = 43, phone = 44, pizza = 45, tape = 46, trophy = 47,
}
local EFFECTS = "rbxassetid://112001927193723"
local SHAPES: { [string]: { number } } = { rays = { 0, 0, 512 }, edge = { 512, 0, 512 }, glow = { 0, 512, 256 }, glint = { 256, 512, 256 }, wave = { 512, 512, 256 }, dot = { 768, 512, 256 } }
-- the same drawings as single pictures, for particles in the world
Juice.particles = { glint = "rbxassetid://111189503528828", wave = "rbxassetid://77786538846408", star = "rbxassetid://106993343648985", money = "rbxassetid://97429211822375", coin = "rbxassetid://111251854918856" }

function Juice.setImage(image: ImageLabel, name: string)
	local shape = SHAPES[name]
	if shape then
		image.Image, image.ImageRectOffset, image.ImageRectSize = EFFECTS, Vector2.new(shape[1], shape[2]), Vector2.one * shape[3]
		return
	end
	local index = ICONS[name] or 0
	image.Image, image.ImageRectOffset, image.ImageRectSize = SHEETS[index // 16 + 1], Vector2.new(index % 4, index % 16 // 4) * 256, Vector2.one * 256
end

-- white line symbols for menus (assets/ui/glyphs, drawn by tools/ui/build_glyphs.py): 4 x 4 cells of 256 px
local GLYPH_SHEET = "rbxassetid://74787754458658"
local GLYPHS: { [string]: number } = {
	upgrades = 0, shop = 1, missions = 2, collection = 3, gem = 4, hose = 5, shampoo = 6, scrub = 7,
	squeegee = 8, check = 9, lock = 10, close = 11, ride = 12, music = 13, plus = 14, bolt = 15,
}
function Juice.setGlyph(image: ImageLabel, name: string)
	local index = GLYPHS[name]
	image.Image, image.ImageRectOffset, image.ImageRectSize = GLYPH_SHEET, Vector2.new(index % 4, index // 4) * 256, Vector2.one * 256
end

-- a centred picture
function Juice.image(parent: Instance?, name: string, position: UDim2, pixels: number, color: Color3?): ImageLabel
	local image = Instance.new("ImageLabel")
	image.Name = name
	image.BackgroundTransparency = 1
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.Position, image.Size = position, UDim2.fromOffset(pixels, pixels)
	image.ImageColor3 = color or Color3.new(1, 1, 1)
	Juice.setImage(image, name)
	image.Parent = parent
	return image
end

---------------------------------------------------------------------------------------------------- the ticker

local alive: { [Instance]: (number, number) -> () } = {}
-- step(time, dt) runs every frame until the thing is destroyed
function Juice.animate(target: Instance, step: (number, number) -> ())
	if GuiService.ReducedMotionEnabled then return end
	alive[target] = step
	target.Destroying:Once(function() alive[target] = nil end)
end

-- slowly turning light behind something important
function Juice.rays(parent: Instance, color: Color3, pixels: number, transparency: number?): ImageLabel
	local rays = Juice.image(parent, "rays", UDim2.fromScale(0.5, 0.5), pixels, color)
	rays.ImageTransparency = transparency or 0
	rays.ZIndex = 0
	Juice.animate(rays, function(t) rays.Rotation = t * 28 % 360 end)
	return rays
end

-- a band of light that runs over a face; every() returns the seconds between two runs, or nil for none
function Juice.gleam(face: GuiObject, radius: number, every: () -> number?)
	if GuiService.ReducedMotionEnabled then return end
	local band = Instance.new("Frame")
	band.Name = "Gleam"
	band.Size, band.BackgroundColor3, band.BorderSizePixel, band.ZIndex = UDim2.fromScale(1, 1), Color3.new(1, 1, 1), 0, 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = band
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 22
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.36, 1), NumberSequenceKeypoint.new(0.42, 0.4),
		NumberSequenceKeypoint.new(0.54, 0.4), NumberSequenceKeypoint.new(0.6, 1), NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Offset = Vector2.new(-1, 0)
	gradient.Parent = band
	band.Parent = face
	local start = math.random() * 2
	Juice.animate(band, function(t)
		local pause = every()
		band.Visible = pause ~= nil
		if pause then gradient.Offset = Vector2.new(math.min(1, (t + start) % pause / 0.55 * 2 - 1), 0) end
	end)
end

---------------------------------------------------------------------------------------------------- scale

-- the one scale of a thing: Ui.pop and Juice.bump share it, two scales on one object would fight
function Juice.scale(target: GuiObject): UIScale
	local scale = target:FindFirstChild("PopScale")
	if scale and scale:IsA("UIScale") then return scale end
	local new = Instance.new("UIScale")
	new.Name = "PopScale"
	new.Parent = target
	return new
end

-- a short punch: larger at once, back with a swing
function Juice.bump(target: GuiObject, size: number?)
	if GuiService.ReducedMotionEnabled then return end
	local scale = Juice.scale(target)
	scale.Scale = size or 1.2
	TweenService:Create(scale, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

-- rolls a number up or down to its new value
local rolling: { [TextLabel]: { shown: number, target: number, speed: number, write: (number) -> string } } = {}
function Juice.count(label: TextLabel, value: number, write: (number) -> string, from: number?)
	local roll = rolling[label]
	if not roll then
		roll = { shown = from or value, target = value, speed = 0, write = write }
		rolling[label] = roll
		label.Destroying:Once(function() rolling[label] = nil end)
	elseif from then
		roll.shown = from
	end
	roll.target = value
	roll.speed = math.abs(value - roll.shown) / 0.55
	if GuiService.ReducedMotionEnabled then roll.shown = value end
	label.Text = write(roll.shown)
end

---------------------------------------------------------------------------------------------------- pieces

local COUNT = 110
type Piece = { gui: ImageLabel, age: number, life: number, step: (Piece, number) -> (), done: (() -> ())?, x: number, y: number, vx: number, vy: number, pull: number, spin: number }
local pieces: { Piece } = {}
local nextPiece = 1

local layer = Instance.new("ScreenGui")
layer.Name = "CarpetJuice"
layer.ScreenInsets, layer.ResetOnSpawn, layer.DisplayOrder = Enum.ScreenInsets.None, false, 102
layer.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
layer.Parent = player:WaitForChild("PlayerGui")
for i = 1, COUNT do
	local image = Juice.image(layer, "dot", UDim2.new(), 0)
	image.Visible, image.BorderSizePixel, image.ZIndex = false, 0, 2
	pieces[i] = { gui = image, age = 1, life = 0, step = function() end, done = nil, x = 0, y = 0, vx = 0, vy = 0, pull = 0, spin = 0 }
end
local edge = Juice.image(layer, "edge", UDim2.fromScale(0.5, 0.5), 0)
edge.Size, edge.ImageTransparency, edge.ZIndex = UDim2.fromScale(1, 1), 1, 1

-- the interface is drawn in logical pixels; this is their size on the screen
local function unit(): number
	local hud = (player :: any).PlayerGui:FindFirstChild("CarpetGameHUD")
	local canvas = hud and hud:FindFirstChild("CanvasScale", true)
	return if canvas and canvas:IsA("UIScale") then canvas.Scale else 1
end
local function middle(at: GuiObject | Vector2): Vector2
	if typeof(at) == "Vector2" then return at end
	local object = at :: GuiObject
	return object.AbsolutePosition + object.AbsoluteSize / 2 - layer.AbsolutePosition
end

local function spawnPiece(name: string?, color: Color3?, at: Vector2, width: number, height: number, life: number): Piece
	local piece = pieces[nextPiece]
	nextPiece = nextPiece % COUNT + 1
	if piece.done and piece.age < piece.life then piece.done() end -- a flying coin that is needed again still counts
	local image = piece.gui
	if name then
		Juice.setImage(image, name)
		image.ImageColor3, image.BackgroundTransparency = color or Color3.new(1, 1, 1), 1
	else
		image.Image, image.BackgroundTransparency, image.BackgroundColor3 = "", 0, color or Color3.new(1, 1, 1)
	end
	image.ImageTransparency = 0
	image.Size, image.Position, image.Rotation = UDim2.fromOffset(width, height), UDim2.fromOffset(at.X, at.Y), math.random(0, 360)
	image.Visible = true
	piece.x, piece.y, piece.age, piece.life, piece.done = at.X, at.Y, 0, life, nil
	return piece
end

local function thrown(piece: Piece, dt: number)
	piece.vy += piece.pull * dt
	piece.x += piece.vx * dt
	piece.y += piece.vy * dt
	piece.gui.Position = UDim2.fromOffset(piece.x, piece.y)
	piece.gui.Rotation += piece.spin * dt
	local left = 1 - piece.age / piece.life
	if left < 0.35 then piece.gui.ImageTransparency = 1 - left / 0.35 end
end

-- pictures fly out of something in all directions and fall
function Juice.burst(at: GuiObject | Vector2, names: { string }, count: number, reach: number, color: Color3?, size: number?)
	if GuiService.ReducedMotionEnabled then return end
	local s, from = unit(), middle(at)
	for i = 1, count do
		local angle = (i + math.random() * 0.8) / count * 2 * math.pi
		local speed = reach * s * (1.6 + math.random() * 1.5)
		local pixels = (size or 30) * s * (0.6 + math.random() * 0.7)
		local piece = spawnPiece(names[i % #names + 1], color, from, pixels, pixels, 0.5 + math.random() * 0.3)
		piece.vx, piece.vy = math.cos(angle) * speed, math.sin(angle) * speed - reach * s
		piece.pull, piece.spin, piece.step = reach * s * 6, (math.random() - 0.5) * 500, thrown
	end
end

-- a ring that opens around something
function Juice.wave(at: GuiObject | Vector2, color: Color3, pixels: number)
	if GuiService.ReducedMotionEnabled then return end
	local from = middle(at)
	local ring = Juice.image(layer, "wave", UDim2.fromOffset(from.X, from.Y), pixels * unit() * 0.2, color)
	local tween = TweenService:Create(ring, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(pixels * unit(), pixels * unit()), ImageTransparency = 1 })
	tween.Completed:Once(function() ring:Destroy() end)
	tween:Play()
end

local PAPER = { "FFC23D", "F4F1EA", "D9434A", "A3A9B6" }
-- two cannons shoot paper from the lower corners
function Juice.confetti(count: number)
	if GuiService.ReducedMotionEnabled then return end
	local s, size = unit(), layer.AbsoluteSize
	for i = 1, math.min(count, COUNT) do
		local side = if i % 2 == 0 then 1 else -1
		local piece = spawnPiece(nil, Color3.fromHex(PAPER[i % #PAPER + 1]), Vector2.new(if side > 0 then -10 else size.X + 10, size.Y * 0.86), math.random(13, 21) * s, math.random(20, 34) * s, 2.2 + math.random() * 0.8)
		piece.vx, piece.vy = side * size.X * (0.15 + math.random() * 0.75), -size.Y * (0.9 + math.random() * 1.1)
		piece.spin = (math.random() - 0.5) * 900
		local sway = math.random() * 6
		piece.step = function(p: Piece, dt: number)
			p.vx *= 1 - 1.5 * dt
			p.vy = math.min(p.vy + size.Y * 2.3 * dt, size.Y * 0.42)
			p.x += (p.vx + math.sin(p.age * 6 + sway) * 60 * s) * dt
			p.y += p.vy * dt
			p.gui.Position = UDim2.fromOffset(p.x, p.y)
			p.gui.Rotation += p.spin * dt
			p.gui.BackgroundTransparency = math.clamp((p.age / p.life - 0.8) * 5, 0, 1)
		end
	end
end

-- pictures jump out of one place and are sucked into another (coins into the wallet); landed runs per picture
function Juice.fly(name: string, at: GuiObject | Vector2, target: GuiObject, count: number, landed: ((number) -> ())?)
	if GuiService.ReducedMotionEnabled or not target.Visible then return end
	local s, from = unit(), middle(at)
	for i = 1, count do
		local piece = spawnPiece(name, nil, from, 46 * s, 46 * s, 0.75 + i * 0.045)
		local angle, reach = math.random() * 2 * math.pi, (60 + math.random() * 90) * s
		local out = from + Vector2.new(math.cos(angle), math.sin(angle)) * reach
		piece.gui.Rotation = math.random(-20, 20)
		piece.step = function(p: Piece)
			local open = 1 - (1 - math.min(1, p.age / 0.28)) ^ 3
			local home = math.clamp((p.age - 0.24) / (p.life - 0.24), 0, 1) ^ 2.4
			local place = from:Lerp(out, open):Lerp(middle(target), home)
			p.gui.Position = UDim2.fromOffset(place.X, place.Y)
			local pixels = 46 * s * (1 - home * 0.35)
			p.gui.Size = UDim2.fromOffset(pixels, pixels)
		end
		piece.done = function()
			if landed then landed(i) end
		end
	end
end

RunService.RenderStepped:Connect(function(dt)
	local now = os.clock()
	for target, step in alive do step(now, dt) end
	for label, roll in rolling do
		if roll.shown == roll.target then continue end
		local move = roll.speed * dt
		roll.shown = if math.abs(roll.target - roll.shown) <= move then roll.target else roll.shown + math.sign(roll.target - roll.shown) * move
		label.Text = roll.write(roll.shown)
	end
	for _, piece in pieces do
		if piece.age >= piece.life then continue end
		piece.age += dt
		if piece.age < piece.life then
			piece.step(piece, dt)
		else
			piece.gui.Visible = false
			local done = piece.done
			piece.done = nil
			if done then done() end
		end
	end
end)

---------------------------------------------------------------------------------------------------- screen and camera

-- light at the edge of the screen
function Juice.flash(color: Color3, strength: number?)
	if GuiService.ReducedMotionEnabled then return end
	edge.ImageColor3 = color
	edge.ImageTransparency = 1 - (strength or 0.8) * 0.7
	TweenService:Create(edge, TweenInfo.new(0.55, Enum.EasingStyle.Quad), { ImageTransparency = 1 }):Play()
end

-- the picture jumps towards the player and swings back
local rest: number? = nil
function Juice.kick(degrees: number)
	local camera = workspace.CurrentCamera
	if GuiService.ReducedMotionEnabled or not camera or player:GetAttribute("Cutscene") == true then return end
	local usual = rest or camera.FieldOfView
	rest = usual
	camera.FieldOfView = usual - degrees
	local tween = TweenService:Create(camera, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { FieldOfView = usual })
	tween:Play()
end

return Juice
