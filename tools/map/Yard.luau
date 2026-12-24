--!strict
-- Yard: the scrapyard around the hall and the carpet mountain (fence, gate, junk, Opa's hut, village, hills).
-- Rebuilds Workspace.Yard from scratch; run it in Edit mode: require(ServerStorage.MapTools.Yard)()
local Kit = require(script.Parent.Kit)
local rgb = Kit.rgb
local M = Enum.Material
local box, cyl, ball, wedge, bar = Kit.box, Kit.cyl, Kit.ball, Kit.wedge, Kit.bar

local X0, X1, Z0, Z1 = 122, 278, -172, 62 -- the fence
local GATE = -60 -- z of the gate in the west fence
local rng = Random.new(1954)

local PAINT = { rgb("D9583B"), rgb("E9A23B"), rgb("3E8FB0"), rgb("5BA66B"), rgb("B7472A"), rgb("7C8FA3"), rgb("D7C49E") }
local function paint(): Color3
	return PAINT[rng:NextInteger(1, #PAINT)]
end
local steel = { color = rgb("5B6470"), material = M.Metal }
local dark = { color = rgb("2C2F36"), material = M.SmoothPlastic }
local wood = { color = rgb("9A6A3F"), material = M.WoodPlanks }
local glass = { color = rgb("A9DDF0"), material = M.Glass, transparency = 0.25, reflectance = 0.1 }

local function ground(yard: Instance)
	local platform = workspace.IndustrialHallArea:FindFirstChild("HallPlatform")
	if platform and platform:IsA("BasePart") then
		platform.Size = Vector3.new(X1 - X0 + 14, 8, Z1 - Z0 + 14)
		platform.CFrame = CFrame.new((X0 + X1) / 2, -4, (Z0 + Z1) / 2)
		platform.Material = M.Ground
		platform.Color = rgb("B08F68")
	end
	local path = { color = rgb("C9BBA3"), material = M.Concrete, collide = false }
	-- concrete slabs: hall -> mountain, and across to the stand and the gate
	for z = -74, -54, 5 do
		for x = 188, 212, 6 do
			box(yard, "Slab", Vector3.new(5.7, 0.12, 4.7), CFrame.new(x, 0.03, z) * CFrame.Angles(0, rng:NextNumber(-0.02, 0.02), 0), path)
		end
	end
	for x = 128, 182, 6 do
		for z = -64, -56, 5 do
			box(yard, "Slab", Vector3.new(5.7, 0.12, 4.7), CFrame.new(x, 0.03, z) * CFrame.Angles(0, rng:NextNumber(-0.03, 0.03), 0), path)
		end
	end
	for x = 218, 242, 6 do
		for z = -72, -62, 5 do
			box(yard, "Slab", Vector3.new(5.7, 0.12, 4.7), CFrame.new(x, 0.03, z) * CFrame.Angles(0, rng:NextNumber(-0.03, 0.03), 0), path)
		end
	end
	-- the road outside the gate
	box(yard, "Road", Vector3.new(150, 0.6, 16), CFrame.new(X0 - 77, -0.4, GATE), { color = rgb("4B4D55"), material = M.Asphalt })
	for x = X0 - 145, X0 - 10, 10 do
		box(yard, "RoadLine", Vector3.new(5, 0.1, 0.6), CFrame.new(x, -0.08, GATE), { color = rgb("F4EBD0"), collide = false, shadow = false })
	end
end

local function fence(yard: Instance)
	local group = Kit.folder(yard, "Fence")
	local function side(from: Vector3, to: Vector3)
		local length = (to - from).Magnitude
		local count = math.floor(length / 7.8 + 0.5)
		local width = length / count
		local frame = CFrame.lookAt(from, to)
		for i = 0, count - 1 do
			local at = frame * CFrame.new(0, 0, -(i + 0.5) * width)
			if at.X < X0 + 2 and math.abs(at.Z - GATE) < 11 then continue end
			local height = rng:NextNumber(8, 10.5)
			local tilt = CFrame.Angles(rng:NextNumber(-0.03, 0.03), 0, rng:NextNumber(-0.03, 0.03))
			local color = paint():Lerp(rgb("8A7A6A"), rng:NextNumber(0.15, 0.45))
			box(group, "Panel", Vector3.new(0.35, height, width + 0.15), at * CFrame.new(0, height / 2 - 0.2, 0) * tilt, { color = color, material = M.CorrodedMetal })
			for k = -3, 3 do -- corrugation ribs
				box(group, "Rib", Vector3.new(0.6, height - 0.6, 0.28), at * CFrame.new(0, height / 2 - 0.2, k * width / 7.4) * tilt, { color = color:Lerp(Color3.new(), 0.12), material = M.Metal, collide = false })
			end
			box(group, "Post", Vector3.new(0.7, 11, 0.7), at * CFrame.new(0, 5, width / 2), steel)
		end
		local mid = (from + to) / 2 + Vector3.yAxis * 30
		box(group, "Border", Vector3.new(1, 60, length), CFrame.lookAt(mid, mid + (to - from)), { color = Color3.new(1, 1, 1), transparency = 1, shadow = false })
	end
	side(Vector3.new(X0, 0, Z0), Vector3.new(X1, 0, Z0))
	side(Vector3.new(X1, 0, Z0), Vector3.new(X1, 0, Z1))
	side(Vector3.new(X1, 0, Z1), Vector3.new(X0, 0, Z1))
	side(Vector3.new(X0, 0, Z1), Vector3.new(X0, 0, Z0))

	-- gate with the big arch sign
	local gate = Kit.model(yard, "Gate")
	for _, dz in { -11, 11 } do
		box(gate, "Tower", Vector3.new(2.4, 15, 2.4), CFrame.new(X0, 7.5, GATE + dz), { color = rgb("B7472A"), material = M.Brick })
		box(gate, "TowerCap", Vector3.new(3, 0.8, 3), CFrame.new(X0, 15.3, GATE + dz), { color = rgb("E8DDC5"), material = M.Concrete })
	end
	local sign = box(gate, "ArchSign", Vector3.new(0.8, 5, 23), CFrame.new(X0, 14, GATE), { color = rgb("2F5E8C"), material = M.Wood })
	for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
		Kit.text(sign, face, "OPAS TEPPICH-WÄSCHEREI", rgb("FFE9A8"), 30)
	end
	for _, dy in { -2.7, 2.7 } do
		box(gate, "SignTrim", Vector3.new(1.1, 0.5, 23.6), CFrame.new(X0, 14 + dy, GATE), { color = rgb("F0C04E"), material = M.Wood })
	end
	for i = -4, 4 do
		box(gate, "GateBar", Vector3.new(0.35, 7.5, 0.35), CFrame.new(X0, 4, GATE + i * 2.1), steel)
	end
	for _, y in { 1.4, 6.8 } do
		box(gate, "GateRail", Vector3.new(0.45, 0.45, 19.6), CFrame.new(X0, y, GATE), steel)
	end
end

local function container(parent: Instance, cf: CFrame, color: Color3)
	local m = Kit.model(parent, "Container")
	local look = { color = color, material = M.Metal }
	box(m, "Box", Vector3.new(8, 8, 20), cf * CFrame.new(0, 4, 0), look)
	local rib = { color = color:Lerp(Color3.new(), 0.16), material = M.Metal, collide = false }
	for z = -9, 9, 1.8 do
		for _, x in { -4.05, 4.05 } do
			box(m, "Rib", Vector3.new(0.3, 7, 0.7), cf * CFrame.new(x, 4, z), rib)
		end
	end
	local edge = { color = color:Lerp(Color3.new(), 0.35), material = M.Metal, collide = false }
	for _, x in { -3.9, 3.9 } do
		for _, y in { 0.2, 7.8 } do
			box(m, "Rail", Vector3.new(0.5, 0.5, 20.3), cf * CFrame.new(x, y, 0), edge)
		end
	end
	for _, x in { -2.8, -1, 1, 2.8 } do
		cyl(m, "LockBar", 0.25, 7, cf * CFrame.new(x, 4, -10.2), { color = rgb("C9CDD3"), material = M.Metal, collide = false })
	end
end

local function junk(yard: Instance)
	local group = Kit.folder(yard, "Junk")
	local flat = CFrame.Angles(0, 0, 0)
	-- west side
	container(group, CFrame.new(130, 0, -110) * flat, rgb("3E8FB0"))
	container(group, CFrame.new(130.6, 8, -108) * CFrame.Angles(0, 0.08, 0), rgb("E9A23B"))
	container(group, CFrame.new(130, 0, -132), rgb("D9583B"))
	-- north, behind the mountain
	container(group, CFrame.new(178, 0, -164) * CFrame.Angles(0, math.pi / 2, 0), rgb("5BA66B"))
	container(group, CFrame.new(202, 0, -164.5) * CFrame.Angles(0, math.pi / 2, 0), rgb("7C8FA3"))
	container(group, CFrame.new(190, 8, -164) * CFrame.Angles(0, math.pi / 2 + 0.05, 0), rgb("D9583B"))
	-- east
	container(group, CFrame.new(271, 0, -30), rgb("E9A23B"))
	container(group, CFrame.new(271, 0, -8), rgb("3E8FB0"))
	container(group, CFrame.new(270.5, 8, -18) * CFrame.Angles(0, -0.06, 0), rgb("5BA66B"))
	-- behind the hall
	container(group, CFrame.new(150, 0, 52) * CFrame.Angles(0, math.pi / 2, 0), rgb("D9583B"))
	-- clothes lines (Courtyard hangs the washed rugs on them)
	local line = Kit.model(group, "ClothesLine")
	for _, z in { -34, -14 } do
		cyl(line, "Pole", 0.5, 8, CFrame.new(238, 4, z), wood)
		box(line, "Arm", Vector3.new(4, 0.35, 0.35), CFrame.new(238, 7.8, z), wood)
	end
	for _, x in { 236.4, 239.6 } do
		bar(line, "Rope", Vector3.new(x, 7.9, -34), Vector3.new(x, 7.9, -14), 0.1, { color = rgb("F3EAD6"), collide = false })
	end
end

local function hut(yard: Instance)
	local m = Kit.model(yard, "OpasBuero")
	local cf = CFrame.new(152, 0, -86) * CFrame.Angles(0, math.rad(200), 0) -- front (local -Z) looks at the yard
	local plank = { color = rgb("E8C27A"), material = M.WoodPlanks }
	local trim = { color = rgb("FFF4DC"), material = M.Wood }
	box(m, "Floor", Vector3.new(16, 0.8, 16), cf * CFrame.new(0, 0.4, -1), wood)
	box(m, "Walls", Vector3.new(14, 8, 10), cf * CFrame.new(0, 4.8, 2), plank)
	for _, x in { -7, 7 } do
		for _, z in { -3, 7 } do
			box(m, "Corner", Vector3.new(0.7, 8.2, 0.7), cf * CFrame.new(x, 4.8, z), trim)
		end
	end
	local red = { color = rgb("C8452F"), material = M.Slate }
	for _, s in { -1, 1 } do
		box(m, "Roof", Vector3.new(16.4, 0.6, 9), cf * CFrame.new(0, 10.9, 2 + s * 3.4) * CFrame.Angles(s * 0.62, 0, 0), red)
		wedge(m, "Gable", Vector3.new(14, 4.4, 5), cf * CFrame.new(0, 11, 2 + s * 2.5) * CFrame.Angles(0, if s == 1 then math.pi else 0, 0), plank)
	end
	box(m, "PorchRoof", Vector3.new(16, 0.4, 5), cf * CFrame.new(0, 8.5, -5.4) * CFrame.Angles(-0.16, 0, 0), red)
	for _, x in { -7, 7 } do
		box(m, "PorchPost", Vector3.new(0.6, 7.6, 0.6), cf * CFrame.new(x, 4.6, -7.3), trim)
	end
	box(m, "Door", Vector3.new(3.4, 6.2, 0.3), cf * CFrame.new(-3, 3.9, -3.1), { color = rgb("2F7E8C"), material = M.Wood })
	ball(m, "Knob", 0.45, cf * CFrame.new(-1.9, 3.8, -3.35), { color = rgb("F0C04E"), material = M.Metal })
	box(m, "WindowFrame", Vector3.new(5, 3.6, 0.3), cf * CFrame.new(3.2, 4.9, -3.1), trim)
	box(m, "Window", Vector3.new(4.4, 3, 0.4), cf * CFrame.new(3.2, 4.9, -3.12), { color = rgb("FFE7A0"), material = M.Neon, transparency = 0.25 })
	box(m, "WindowBar", Vector3.new(0.2, 3, 0.5), cf * CFrame.new(3.2, 4.9, -3.14), trim)
	local sign = box(m, "Sign", Vector3.new(8, 1.7, 0.3), cf * CFrame.new(0, 9.4, -8.1), { color = rgb("7E5430"), material = M.Wood })
	Kit.text(sign, Enum.NormalId.Front, "OPAS BÜRO", rgb("FFE9A8"), 40)
	box(m, "Chimney", Vector3.new(1.8, 5, 1.8), cf * CFrame.new(4.4, 13, 4), { color = rgb("9C4A34"), material = M.Brick })
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Rate, smoke.Lifetime = 3, NumberRange.new(4, 6)
	smoke.Speed, smoke.SpreadAngle = NumberRange.new(2, 3), Vector2.new(8, 8)
	smoke.Size = NumberSequence.new(1, 4)
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
	local vent = box(m, "Vent", Vector3.new(1, 0.2, 1), cf * CFrame.new(4.4, 15.6, 4), dark)
	smoke.Parent = vent
	-- rocking bench
	box(m, "BenchSeat", Vector3.new(5, 0.4, 1.6), cf * CFrame.new(3.4, 2.1, -5.4), wood)
	box(m, "BenchBack", Vector3.new(5, 1.8, 0.3), cf * CFrame.new(3.4, 3.2, -4.6), wood)
	for _, x in { 1.2, 5.6 } do
		box(m, "BenchLeg", Vector3.new(0.4, 1.4, 1.5), cf * CFrame.new(x, 1.4, -5.4), wood)
	end
end

local function tree(parent: Instance, at: Vector3, scale: number)
	local m = Kit.model(parent, "Tree")
	local green = rgb("6FBF4A"):Lerp(rgb("3E9447"), rng:NextNumber())
	cyl(m, "Trunk", 1.8 * scale, 8 * scale, CFrame.new(at + Vector3.yAxis * 4 * scale), { color = rgb("8A5A35"), material = M.Wood })
	for i, o in { Vector3.new(0, 11, 0), Vector3.new(3, 9, 1), Vector3.new(-2.6, 9.4, -1.6), Vector3.new(0.4, 9, 2.8) } do
		ball(m, "Leaves", (if i == 1 then 8.5 else 6) * scale, CFrame.new(at + o * scale), { color = green:Lerp(Color3.new(1, 1, 0.6), i * 0.03), material = M.Grass, collide = false })
	end
end

local function house(parent: Instance, cf: CFrame, wall: Color3, roof: Color3)
	local m = Kit.model(parent, "House")
	box(m, "Walls", Vector3.new(18, 14, 14), cf * CFrame.new(0, 7, 0), { color = wall, material = M.Plaster })
	for _, s in { -1, 1 } do
		box(m, "Roof", Vector3.new(20, 0.8, 11.5), cf * CFrame.new(0, 17.2, s * 4.2) * CFrame.Angles(s * 0.7, 0, 0), { color = roof, material = M.Slate })
		wedge(m, "Gable", Vector3.new(18, 6.4, 7), cf * CFrame.new(0, 17.2, s * 3.5) * CFrame.Angles(0, if s == 1 then math.pi else 0, 0), { color = wall, material = M.Plaster })
		for _, x in { -5, 5 } do
			for _, y in { 4.5, 10.5 } do
				box(m, "Frame", Vector3.new(3.6, 3.6, 0.3), cf * CFrame.new(x, y, s * 7.05), { color = rgb("FFF7E6") })
				box(m, "Window", Vector3.new(2.9, 2.9, 0.4), cf * CFrame.new(x, y, s * 7.08), glass)
			end
		end
	end
	box(m, "Door", Vector3.new(3, 5.6, 0.4), cf * CFrame.new(0, 2.8, -7.1), { color = roof })
end

local function outside(yard: Instance)
	local group = Kit.folder(yard, "Outside")
	local terrain = workspace.Terrain
	terrain:Clear()
	terrain:SetMaterialColor(M.Grass, rgb("7CC24E"))
	terrain.Decoration = false
	local center = Vector3.new((X0 + X1) / 2, 0, (Z0 + Z1) / 2)
	terrain:FillBlock(CFrame.new(center + Vector3.new(0, -8.6, 0)), Vector3.new(760, 16, 760), M.Grass)
	-- the yard itself is a flat platform: no grass voxels inside the fence
	terrain:FillBlock(CFrame.new(center + Vector3.new(0, 4, 0)), Vector3.new(X1 - X0 + 2, 16, Z1 - Z0 + 2), M.Air)
	for i = 0, 25 do -- a ring of hills hides the edge of the world
		local a = i / 26 * math.pi * 2
		if math.abs(a - math.pi) < 0.12 then continue end -- the road leaves to the west
		local radius = rng:NextNumber(285, 330)
		local size = rng:NextNumber(55, 85)
		terrain:FillBall(center + Vector3.new(math.cos(a) * radius, -size * 0.45, math.sin(a) * radius), size, M.Grass)
		task.wait()
	end
	for i = 1, 70 do
		local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(0, 1)
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		-- from just outside the fence outwards
		local edge = math.min((X1 - X0) / 2 / math.max(math.abs(dir.X), 1e-3), (Z1 - Z0) / 2 / math.max(math.abs(dir.Z), 1e-3))
		local at = center + dir * (edge + 10 + r * 85)
		if at.X < X0 and math.abs(at.Z - GATE) < 40 then continue end
		tree(group, at - Vector3.yAxis * 0.6, rng:NextNumber(0.9, 1.7))
	end
	local walls = { rgb("FBE3B4"), rgb("F6C6A8"), rgb("CFE6EE"), rgb("F3F0E2"), rgb("D9E8BF") }
	local roofs = { rgb("C8452F"), rgb("5B6C8F"), rgb("8C5A3A"), rgb("2F7E8C") }
	for i = 0, 5 do
		local x = X0 - 22 - i * 22
		house(group, CFrame.new(x, -0.6, GATE - 22) * CFrame.Angles(0, math.pi, 0), walls[i % 5 + 1], roofs[i % 4 + 1])
		house(group, CFrame.new(x - 6, -0.6, GATE + 22), walls[(i + 2) % 5 + 1], roofs[(i + 1) % 4 + 1])
	end
	-- soft cartoon clouds
	for i = 1, 14 do
		local a = i / 14 * math.pi * 2
		local at = center + Vector3.new(math.cos(a) * rng:NextNumber(160, 330), rng:NextNumber(95, 140), math.sin(a) * rng:NextNumber(160, 330))
		local m = Kit.model(group, "Cloud")
		for k = -2, 2 do
			ball(m, "Puff", rng:NextNumber(14, 24) - math.abs(k) * 3, CFrame.new(at + Vector3.new(k * 9, rng:NextNumber(-1, 3), rng:NextNumber(-4, 4))), { color = Color3.new(1, 1, 1), collide = false, shadow = false, transparency = 0.08 })
		end
	end
end

return function()
	rng = Random.new(1954)
	local yard = Kit.folder(workspace, "Yard")
	ground(yard)
	fence(yard)
	junk(yard)
	hut(yard)
	outside(yard)
	return #yard:GetDescendants()
end
