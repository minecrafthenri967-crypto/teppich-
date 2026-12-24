--!strict
-- HandHint: shows a movement instead of explaining it. A drawn mouse (or a finger on touch screens) presses and moves the
-- way the player should, with one short sentence below.
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Ui = require(script.Parent.Parent.Hud.Ui)

local TRAIL = 9
type Move = { mouse: string, touch: string, path: (number) -> (number, number, boolean) } -- seconds -> x, y, pressed

-- one movement per cleaning step
local MOVES: { [string]: Move } = {
	hose = {
		mouse = "Maustaste halten und zielen!", touch = "Finger halten und zielen!",
		path = function(t) return math.sin(t * 2.3) * 104, math.sin(t * 4.6) * 16, true end,
	},
	shampoo = {
		mouse = "Halten und alles einseifen!", touch = "Halten und alles einseifen!",
		path = function(t) return math.sin(t * 1.9) * 100, math.sin(t * 3.8) * 18, true end,
	},
	brush = {
		mouse = "Halten und im Kreis schrubben!", touch = "Halten und im Kreis schrubben!",
		path = function(t) return math.cos(t * 3.6) * 62, math.sin(t * 3.6) * 30, true end,
	},
	squeegee = {
		mouse = "Halten und Schaum wegschieben!", touch = "Halten und Schaum wegschieben!",
		path = function(t)
			local s = t % 1.9
			if s < 1.25 then return -108 + 216 * (s / 1.25), 0, true end
			return 108 - 216 * ((s - 1.25) / 0.65), -26 * math.sin((s - 1.25) / 0.65 * math.pi), false
		end,
	},
}

local HandHint = {}

-- returns show(step): a key of MOVES, or nil to hide
function HandHint.new(parent: Frame): (string?) -> ()
	local box = Ui.frame(parent, UDim2.new(), UDim2.fromOffset(440, 186))
	box.Name = "HandHint"
	box.AnchorPoint = Vector2.new(0.5, 1)
	box.BackgroundTransparency, box.BackgroundColor3 = 0.2, Ui.ink
	box.Visible = false
	Ui.round(box, 34)
	local text = Ui.text(box, "", UDim2.new(0, 14, 1, -52), UDim2.new(1, -28, 0, 44), 33, Ui.white)

	local dots: { Frame } = {}
	for i = 1, TRAIL do
		local dot = Ui.frame(box, UDim2.new(), UDim2.fromOffset(18, 18))
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.BackgroundTransparency, dot.BackgroundColor3 = 0.2 + i / TRAIL * 0.7, Ui.accent
		Ui.round(dot, 100)
		dots[i] = dot
	end
	local pointer = Ui.frame(box, UDim2.new(), UDim2.fromOffset(62, 90))
	pointer.AnchorPoint = Vector2.new(0.5, 0.35)
	-- the mouse: body, left button, wheel
	local mouse = Ui.frame(pointer, UDim2.new(), UDim2.fromScale(1, 1))
	mouse.BackgroundTransparency, mouse.BackgroundColor3 = 0, Ui.white
	Ui.round(mouse, 31)
	Ui.outline(mouse, 4)
	local left = Ui.frame(mouse, UDim2.fromOffset(5, 6), UDim2.fromOffset(25, 36))
	left.BackgroundTransparency = 0
	Ui.round(left, 13)
	local wheel = Ui.frame(mouse, UDim2.new(0.5, -4, 0, 15), UDim2.fromOffset(8, 18))
	wheel.BackgroundTransparency, wheel.BackgroundColor3 = 0, Ui.ink
	Ui.round(wheel, 4)
	-- the finger: a ring where it touches, the finger below it
	local finger = Ui.frame(pointer, UDim2.new(), UDim2.fromScale(1, 1))
	local ring = Ui.frame(finger, UDim2.fromScale(0.5, 0.35), UDim2.fromOffset(60, 60))
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	Ui.round(ring, 100)
	local ringLine = Ui.outline(ring, 6, Ui.colors.yellow[1])
	local tip = Ui.frame(finger, UDim2.fromScale(0.5, 0.24), UDim2.fromOffset(34, 76))
	tip.AnchorPoint = Vector2.new(0.5, 0)
	tip.BackgroundTransparency, tip.BackgroundColor3, tip.Rotation = 0, Color3.fromHex("FFD2A6"), -14
	Ui.round(tip, 17)
	Ui.outline(tip, 4)

	local current: string? = nil
	local began = 0
	local connection: RBXScriptConnection? = nil
	local function draw()
		local move = MOVES[current :: string]
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		mouse.Visible, finger.Visible = not touch, touch
		text.Text = if touch then move.touch else move.mouse
		local t = if GuiService.ReducedMotionEnabled then 0 else os.clock() - began
		local x, y, pressed = move.path(t)
		pointer.Position = UDim2.new(0.5, x, 0, 66 + y)
		left.BackgroundColor3 = if pressed then Ui.colors.orange[1] else Ui.colors.grey[1]
		ringLine.Transparency = if pressed then 0 else 1
		for i, dot in dots do
			local px, py, drawn = move.path(math.max(0, t - i * 0.05))
			dot.Position = UDim2.new(0.5, px, 0, 58 + py)
			dot.Visible = drawn
		end
	end

	return function(step)
		if step == current then return end
		current = step
		if connection then
			connection:Disconnect()
			connection = nil
		end
		if not step then
			box.Visible = false
			return
		end
		began = os.clock()
		local upright = parent.AbsoluteSize.X < parent.AbsoluteSize.Y
		box.Position = if upright then UDim2.fromScale(0.5, 0.82) else UDim2.new(0.5, 0, 1, -30 - (tonumber(parent:GetAttribute("BottomClear")) or 0)) -- above the thumbstick and the jump button
		draw()
		Ui.pop(box, 0.7)
		connection = RunService.RenderStepped:Connect(draw)
	end
end

return HandHint
