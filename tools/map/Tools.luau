--!strict
-- Tools: builds the five tool sets the player buys (ReplicatedStorage.CleanSets.<tool id>) and hangs them on the shop wall.
-- Run in Edit after Hall, Workshop and Polish: require(ServerStorage.MapTools.Tools)(). Rerunning replaces everything.
-- A set holds one model per cleaning step (ToolRig takes them in hand) and a Display (shop wall, opening film):
--   hose / shampoo / squeegee: the dressed ToonModels templates in the colours of the set
--   brush: Head (radius 1, contact point at the origin, +Z away from the player; models called Spin inside it rotate),
--     Handle (at the hand, the pole runs along -Z) and, for the ride-on machine, Cockpit (camera space)
local Storage = game:GetService("ReplicatedStorage")
local B = require(script.Parent.Blocks)
local Kit = require(script.Parent.Kit)
local V, C, R = Vector3.new, CFrame.new, CFrame.Angles
local M = Enum.Material
local rgb = Kit.rgb

local INK, STEEL, MILK, RUBBER = "25384B", "AEBAC6", "F5ECD8", "2A3441"
local FLAT = R(math.pi / 2, 0, 0) -- a disk standing upright, facing Z

-- main and second colour, soap, size of the spray gun and the bucket
type Look = { main: string, second: string, soap: string, gun: number, bucket: number, pole: string, poleWidth: number }
local LOOKS: { [string]: Look } = {
	handBrush = { main = "8A7B68", second = "B08A56", soap = "D9E6A8", gun = 0.32, bucket = 0.95, pole = "B98A55", poleWidth = 0.15 },
	deckBrush = { main = "128BAC", second = "FFB845", soap = "FF9EC7", gun = 0.34, bucket = 1.05, pole = "C9D3DC", poleWidth = 0.14 },
	powerBrush = { main = "F2B21C", second = "25384B", soap = "8BE3F5", gun = 0.36, bucket = 1.14, pole = "2F3947", poleWidth = 0.17 },
	polisher = { main = "D5352F", second = "D8DEE5", soap = "B9A2FF", gun = 0.385, bucket = 1.24, pole = "9FB0C0", poleWidth = 0.2 },
	rideOn = { main = "1E2430", second = "FFC42D", soap = "7DF0B4", gun = 0.41, bucket = 1.35, pole = "FFC42D", poleWidth = 0.3 },
}
local ORDER = { "handBrush", "deckBrush", "powerBrush", "polisher", "rideOn" }

---------------------------------------------------------------------------------------------------- scrub heads

local function bristles(parent: Instance, columns: number, rows: number, width: number, depth: number, height: number, colors: { string }, wild: number)
	for i = 1, columns do
		for k = 1, rows do
			local x = ((i - 0.5) / columns - 0.5) * width
			local z = ((k - 0.5) / rows - 0.5) * depth
			local lean = wild * math.sin(i * 12.9 + k * 78.2)
			B.box(parent, "Bristle", V(width / columns * 0.72, height, depth / rows * 0.72), C(x, height / 2, z) * R(lean, 0, -lean * 0.8), colors[(i + k) % #colors + 1], M.SmoothPlastic)
		end
	end
end

-- a round brush or pad that turns; its axis is the middle of the part Pad
local function spinner(parent: Instance, at: Vector3, diameter: number, pad: string, mark: string, brush: boolean)
	local spin = Kit.model(parent, "Spin")
	local f = C(at)
	spin.PrimaryPart = B.disk(spin, "Pad", diameter, 0.16, f * C(0, if brush then 0.36 else 0.09, 0), pad)
	local count = if brush then 14 else 6
	for i = 1, count do
		local a = f * R(0, i / count * 2 * math.pi, 0)
		if brush then
			B.box(spin, "Bristle", V(0.2, 0.36, 0.26) * (diameter / 2), a * C(0, 0.18, -diameter * 0.41) * R(0.22, 0, 0), if i % 2 == 0 then mark else MILK, M.SmoothPlastic)
		else
			B.box(spin, "Mark", V(0.1, 0.05, 0.34) * (diameter / 2), a * C(0, 0.185, -diameter * 0.37), mark, M.SmoothPlastic)
		end
	end
end

local HEADS: { [string]: (Model, Look) -> Vector3 } = {} -- returns where the pole starts
function HEADS.handBrush(head, look)
	bristles(head, 8, 4, 1.75, 0.82, 0.46, { "E9D8A6", "D8C48C", "C9B27A" }, 0.2)
	B.box(head, "Block", V(1.2, 0.3, 0.92), C(0, 0.58, 0), "8D5C34", M.Wood)
	for _, x in { -0.6, 0.6 } do B.disk(head, "BlockEnd", 0.92, 0.3, C(x, 0.58, 0), "8D5C34").Material = M.Wood end
	B.box(head, "Stick", V(0.2, 0.3, 0.86), C(0, 0.82, -0.1) * R(0.18, 0, 0), look.pole, M.Wood)
	for _, z in { -0.32, 0.12 } do B.box(head, "Tape", V(0.62, 0.42, 0.2), C(0, 0.74, z) * R(0.1, z, 0), "9AA3AC", M.SmoothPlastic) end
	return V(0, 0.92, -0.42)
end
function HEADS.deckBrush(head, look)
	bristles(head, 12, 4, 2, 0.78, 0.44, { "FFFFFF", "8BD6F0" }, 0.05)
	B.box(head, "Block", V(2.08, 0.26, 0.84), C(0, 0.54, 0), look.main, M.Plastic)
	B.box(head, "Scraper", V(2.02, 0.34, 0.09), C(0, 0.44, 0.46), RUBBER)
	B.box(head, "Rail", V(1.5, 0.1, 0.3), C(0, 0.71, 0), look.second)
	B.box(head, "Socket", V(0.34, 0.34, 0.42), C(0, 0.86, -0.06) * R(0.6, 0, 0), INK)
	return V(0, 0.95, -0.12)
end
function HEADS.powerBrush(head, look)
	spinner(head, Vector3.zero, 2, look.second, look.main, true)
	B.disk(head, "Skirt", 1.72, 0.16, C(0, 0.53, 0), RUBBER)
	B.disk(head, "Motor", 1.24, 0.5, C(0, 0.82, 0), look.main)
	B.disk(head, "Band", 1.28, 0.12, C(0, 0.78, 0), look.second)
	B.disk(head, "Cap", 0.8, 0.16, C(0, 1.13, 0), look.second)
	for i = -1, 1 do B.box(head, "Vent", V(0.12, 0.05, 0.42), C(i * 0.2, 1.22, 0.08), STEEL) end
	B.box(head, "Neck", V(0.36, 0.42, 0.5), C(0, 1.08, -0.5) * R(0.6, 0, 0), look.second)
	return V(0, 1.2, -0.62)
end
function HEADS.polisher(head, look)
	spinner(head, Vector3.zero, 1.94, "C8453D", MILK, false)
	B.disk(head, "Shroud", 2.08, 0.3, C(0, 0.36, 0), look.main)
	B.disk(head, "Bumper", 2.16, 0.1, C(0, 0.24, 0), RUBBER)
	B.disk(head, "Chrome", 1.5, 0.08, C(0, 0.54, 0), look.second)
	B.disk(head, "Motor", 0.96, 0.78, C(0, 0.9, 0.12), look.second)
	B.disk(head, "MotorCap", 1, 0.12, C(0, 1.32, 0.12), look.main)
	for i = 0, 7 do
		local a = R(0, i * math.pi / 4, 0)
		B.box(head, "Fin", V(0.07, 0.5, 0.08), C(0, 0.9, 0.12) * a * C(0, 0, 0.49), INK)
	end
	B.box(head, "Tank", V(0.8, 0.44, 0.34), C(0, 0.76, -0.6), "5CC3E8")
	B.box(head, "TankLid", V(0.84, 0.09, 0.38), C(0, 1.02, -0.6), INK)
	return V(0, 1.06, -0.6)
end
function HEADS.rideOn(head, look)
	for _, at in { V(-0.5, 0, -0.32), V(0.5, 0, -0.32), V(0, 0, 0.5) } do spinner(head, at, 0.98, "3A4354", look.second, true) end
	B.disk(head, "Deck", 2.06, 0.2, C(0, 0.55, 0), look.main)
	B.disk(head, "Rim", 2.14, 0.08, C(0, 0.5, 0), look.second)
	for _, at in { V(-0.5, 0, -0.32), V(0.5, 0, -0.32), V(0, 0, 0.5) } do
		B.disk(head, "Motor", 0.5, 0.34, C(at + V(0, 0.8, 0)), look.second)
		B.disk(head, "MotorCap", 0.34, 0.1, C(at + V(0, 1, 0)), look.main)
	end
	for _, x in { -0.62, 0.62 } do
		B.box(head, "LampBox", V(0.36, 0.24, 0.2), C(x, 0.76, 0.52) * R(0, x * 0.7, 0), look.main)
		B.box(head, "Lamp", V(0.28, 0.16, 0.06), C(x, 0.76, 0.63) * R(0, x * 0.7, 0), "FFF3C4", M.Neon)
	end
	B.box(head, "Joint", V(0.5, 0.34, 0.5), C(0, 0.8, -0.22), "5B6675")
	return V(0, 0.96, -0.3)
end

local HANDLES: { [string]: (Model, Look) -> () } = {} -- the pole runs along -Z, the player's hand is at the origin
function HANDLES.handBrush(handle)
	for i, z in { 0.05, -0.24, -0.62 } do B.disk(handle, "Tape", 0.21, 0.16, C(0, 0, z) * FLAT * R(0, 0, i * 0.05), "9AA3AC") end
end
function HANDLES.deckBrush(handle, look)
	B.disk(handle, "Grip", 0.22, 0.75, C(0, 0, -0.2) * FLAT, look.main)
	B.disk(handle, "GripEnd", 0.26, 0.1, C(0, 0, 0.2) * FLAT, look.second)
end
function HANDLES.powerBrush(handle, look)
	B.disk(handle, "Grip", 0.26, 0.5, C(0, 0, 0) * FLAT, RUBBER)
	B.box(handle, "Battery", V(0.42, 0.4, 0.62), C(0, 0.02, -0.72), look.main)
	B.box(handle, "BatteryFoot", V(0.44, 0.14, 0.64), C(0, -0.2, -0.72), look.second)
	for i = -1, 1 do B.box(handle, "Charge", V(0.07, 0.03, 0.07), C(i * 0.12, 0.235, -0.6), "6BEA7C", M.Neon) end
end
function HANDLES.polisher(handle, look)
	local z = -0.7 -- far enough ahead of the hand to be in the picture
	B.box(handle, "Bar", V(1.5, 0.12, 0.12), C(-0.3, 0, z), look.second, M.Metal)
	for _, x in { -0.86, 0.26 } do B.box(handle, "Grip", V(0.42, 0.18, 0.18), C(x, 0, z), RUBBER) end
	B.box(handle, "Box", V(0.36, 0.24, 0.34), C(0, 0.04, z - 0.1), look.main)
	B.box(handle, "Lever", V(0.36, 0.05, 0.07), C(-0.86, 0.02, z - 0.17), look.main)
end

-- the ride-on machine from the driver's seat, in camera space: wheel and dashboard at the lower edge of the picture
local function cockpit(set: Instance, look: Look)
	local model = Kit.model(set, "Cockpit")
	local f = C(0, -1.42, -1.95) * R(0.55, 0, 0)
	B.box(model, "Dash", V(2.5, 0.16, 0.62), f * C(0, -0.16, -0.42), look.main)
	B.box(model, "DashEdge", V(2.54, 0.07, 0.08), f * C(0, -0.06, -0.72), look.second)
	for i = 0, 15 do
		B.box(model, "Rim", V(0.215, 0.085, 0.085), f * R(0, i * math.pi / 8, 0) * C(0, 0.2, 0.5), RUBBER)
	end
	for i = 0, 2 do B.box(model, "Spoke", V(0.09, 0.05, 0.5), f * R(0, i * 2 * math.pi / 3, 0) * C(0, 0.19, 0.25), "5B6675") end
	B.disk(model, "Hub", 0.26, 0.09, f * C(0, 0.21, 0), look.second)
	for _, x in { -0.86, 0.86 } do
		B.disk(model, "Dial", 0.38, 0.06, f * C(x, -0.06, -0.42), MILK)
		B.disk(model, "DialRing", 0.44, 0.05, f * C(x, -0.07, -0.42), look.second)
		B.box(model, "Needle", V(0.03, 0.03, 0.16), f * C(x, -0.02, -0.42) * R(0, x, 0) * C(0, 0, -0.05), "E8393F")
	end
end

---------------------------------------------------------------------------------------------------- water, soap, squeegee

local function template(set: Instance, source: string, step: string): (Model, CFrame)
	local model = (Storage :: any).ToonModels[source]:Clone() :: Model
	model.Name = step
	model.Parent = set
	return model, model:GetPivot()
end
local function paint(model: Model, colors: { [string]: string })
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and colors[part.Name] then part.Color = rgb(colors[part.Name]) end
	end
end

-- the painted texture of a template would hide the colour of the set
local function plain(model: Model, color: string)
	local mesh = model.PrimaryPart :: MeshPart
	mesh:ClearAllChildren()
	mesh.TextureID = ""
	mesh.Color, mesh.Material = rgb(color), M.SmoothPlastic
end

local function hose(set: Instance, look: Look, tier: number)
	local model, at = template(set, "Blaster", "hose")
	model:SetAttribute("Scale", look.gun)
	paint(model, { Body = look.main, Sleeve = look.main, TopShell = look.second, NozzleHousing = look.second, GripCap = look.second, Trigger = look.second })
	local extra = Kit.folder(model, "Set")
	if tier == 3 or tier == 4 then -- a pressure tank on top
		B.disk(extra, "Tank", 0.62, 1.15, at * C(0, 0.92, 2.55) * FLAT, look.second)
		B.disk(extra, "TankBand", 0.66, 0.16, at * C(0, 0.92, 2.55) * FLAT, look.main)
	end
	if tier >= 4 then -- more barrels
		for _, x in { -0.42, 0.42 } do
			B.disk(extra, "SideBarrel", 0.26, 1.9, at * C(x, 0.02, 1.1) * FLAT, "5B6675")
			B.disk(extra, "SideNozzle", 0.33, 0.26, at * C(x, 0.02, 0.2) * FLAT, look.second)
		end
	end
	if tier == 5 then
		for _, x in { -0.62, 0.62 } do
			B.disk(extra, "Tank", 0.5, 1.4, at * C(x, 0.42, 2.55) * FLAT, look.second)
			B.disk(extra, "Glow", 0.53, 0.12, at * C(x, 0.42, 2.55) * FLAT, look.soap).Material = M.Neon
		end
	end
end

local function shampoo(set: Instance, look: Look, tier: number)
	local model, at = template(set, "Bucket", "shampoo")
	model:SetAttribute("Scale", look.bucket)
	model:SetAttribute("Soap", rgb(look.soap))
	plain(model, if tier == 1 then "8F9AA5" else look.main)
	paint(model, { HandleCap = look.second, BaseRing = look.second })
	local extra = Kit.folder(model, "Set")
	B.disk(extra, "Band", 0.66, 0.07, at * C(0, 0.12, 0), look.second)
	B.disk(extra, "Base", 0.56, 0.09, at * C(0, -0.29, 0), look.second)
	if tier >= 3 then B.disk(extra, "SecondBand", 0.62, 0.05, at * C(0, -0.02, 0), look.second) end
	if tier == 5 then B.disk(extra, "Glow", 0.64, 0.04, at * C(0, 0.055, 0), look.soap).Material = M.Neon end
end

local function squeegee(set: Instance, look: Look, tier: number)
	local model, at = template(set, "Squeegee", "squeegee")
	plain(model, look.main)
	paint(model, { Spine = look.second, BladeEnd = RUBBER })
	local extra = Kit.folder(model, "Set")
	B.box(extra, "Lip", V(3.98, 0.12, 0.1), at * C(0, 0.06, 0), RUBBER)
	B.box(extra, "Beam", V(3.7, 0.16, 0.3), at * C(0, 0.33, 0), look.second)
	if tier >= 3 then
		for _, x in { -1.1, 1.1 } do B.box(extra, "Strut", V(0.12, 0.12, 1.1), at * C(x * 0.5, 0.62, 0) * CFrame.lookAt(Vector3.zero, V(x, -0.55, 0)), look.second) end
	end
	if tier == 5 then B.box(extra, "Glow", V(3.4, 0.05, 0.06), at * C(0, 0.42, 0.14), look.soap, M.Neon) end
end

---------------------------------------------------------------------------------------------------- whole tools

-- head, pole and handle in one piece, standing upright on the ground. scale: of the head
local function whole(set: Instance, look: Look, scale: number, length: number): Model
	local display = Kit.model(set, "Display")
	local head = (set :: any).brush.Head:Clone() :: Model
	head:ScaleTo(scale)
	head.Parent = display
	local socket = (set :: any).brush:GetAttribute("Socket") * scale
	local top = socket + V(0, length, -length * 0.12)
	B.box(display, "Pole", V(look.poleWidth, look.poleWidth, (top - socket).Magnitude), CFrame.lookAt((socket + top) / 2, top), look.pole)
	local handle = (set :: any).brush.Handle:Clone() :: Model
	local ahead = if handle:FindFirstChild("Bar") then 0.65 else 0 -- the bar of the polisher sits ahead of the hand: move it to the top
	handle:PivotTo(CFrame.lookAt(top, socket, Vector3.zAxis) * C(0, 0, ahead))
	handle.Parent = display
	display.WorldPivot = CFrame.identity
	return display
end

-- the ride-on machine as a small model of itself, front to +Z
local function vehicle(set: Instance, look: Look)
	local display = Kit.model(set, "Display")
	local head = (set :: any).brush.Head:Clone() :: Model
	head:PivotTo(C(0, 0, 2))
	head.Parent = display
	B.box(display, "Arm", V(0.3, 0.3, 1.5), C(0, 1.1, 1.2) * R(0.25, 0, 0), look.second)
	B.box(display, "Chassis", V(1.9, 0.5, 3), C(0, 0.85, -0.6), look.main, M.Plastic)
	B.box(display, "Hood", V(1.6, 0.8, 1), C(0, 1.4, 0.3), look.second, M.Plastic)
	B.box(display, "Seat", V(1.1, 0.25, 0.9), C(0, 1.3, -0.95), RUBBER)
	B.box(display, "SeatBack", V(1.1, 1, 0.22), C(0, 1.8, -1.45) * R(-0.12, 0, 0), RUBBER)
	B.box(display, "Tank", V(1.6, 0.9, 0.55), C(0, 1.5, -1.85), look.second)
	B.box(display, "Column", V(0.13, 0.7, 0.13), C(0, 1.95, 0) * R(-0.4, 0, 0), "5B6675")
	B.disk(display, "Wheel", 0.75, 0.1, C(0, 2.25, -0.14) * R(-0.4, 0, 0), RUBBER)
	for _, x in { -1, 1 } do
		for _, z in { -1.5, 0.35 } do
			B.disk(display, "Tyre", 1.05, 0.42, C(x, 0.53, z) * R(0, 0, math.pi / 2), RUBBER)
			B.disk(display, "Hub", 0.5, 0.45, C(x, 0.53, z) * R(0, 0, math.pi / 2), look.second)
		end
		B.box(display, "Lamp", V(0.34, 0.24, 0.08), C(x * 0.52, 1.5, 0.82), "FFF3C4", M.Neon)
	end
	display.WorldPivot = CFrame.identity
end

-- puts the middle of the model there, turned like at, at most this high and wide
local function hang(model: Model, at: CFrame, width: number, height: number)
	local _, size = model:GetBoundingBox()
	model:ScaleTo(math.min(width / math.max(size.X, size.Z), height / size.Y))
	model:PivotTo(at.Rotation)
	local middle = model:GetBoundingBox()
	model:PivotTo(at.Rotation + at.Position - middle.Position)
end

return function(): string
	local sets = Kit.folder(Storage, "CleanSets")
	for tier, id in ORDER do
		local look = LOOKS[id]
		local set = Kit.folder(sets, id)
		set:SetAttribute("PoleColor", rgb(look.pole))
		set:SetAttribute("PoleWidth", look.poleWidth)
		hose(set, look, tier)
		shampoo(set, look, tier)
		squeegee(set, look, tier)
		local brush = Kit.model(set, "brush")
		local head = Kit.model(brush, "Head")
		brush:SetAttribute("Socket", HEADS[id](head, look))
		brush:SetAttribute("Scrubs", tier <= 2) -- pushed to and fro instead of turning
		head.WorldPivot = CFrame.identity
		if HANDLES[id] then
			local handle = Kit.model(brush, "Handle")
			HANDLES[id](handle, look)
			handle.WorldPivot = CFrame.identity
		end
		if id == "rideOn" then
			cockpit(brush, look)
			brush.Cockpit.WorldPivot = CFrame.identity
			vehicle(set, look)
		else
			whole(set, look, 0.85, if tier == 1 then 3.4 else 2.2)
		end
	end
	-- the shop wall: everything but the start tool, from left to right
	local items = (workspace :: any).Hall.Shop.Items
	for i = 2, #ORDER do
		local item = items[ORDER[i]] :: Model
		local old = item:FindFirstChild("Display")
		if old then old:Destroy() end
		local display = (sets :: any)[ORDER[i]].Display:Clone() :: Model
		local wall = V(218.95, 7.75, -21 + (i - 2) * 3.5)
		-- machines turn their side to the room, brushes their front
		hang(display, CFrame.new(wall) * R(0, if i == #ORDER then math.rad(-150) else -math.pi / 2, 0), 3.1, 3.2)
		display.Parent = item
	end
	return `sets {#sets:GetChildren()}, parts {#sets:GetDescendants()}`
end
