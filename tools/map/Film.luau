--!strict
-- Film: the props of the opening film and the finale, built once in Edit into ReplicatedStorage.FilmModels, plus Grandma
-- on the porch. The film clones them on each client, nothing here collides or runs a script.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Blocks = require(script.Parent.Blocks)
local Figures = require(script.Parent.Figures)
local Kit = require(script.Parent.Kit)
local rgb = Kit.rgb
local M = Enum.Material
local V, C, R = Vector3.new, CFrame.new, CFrame.Angles
local SIDE = R(0, 0, math.pi / 2) -- turns an upright cylinder along the X axis

local INK, MILK, GOLD = "2C2440", "FFF1CE", "F4C542"

local function look(hex: string, material: Enum.Material?): Kit.Look
	return { color = rgb(hex), material = material, collide = false }
end

local function studded(p: Part, sides: boolean?): Part
	Blocks.stud(p, sides)
	return p
end

-- A tipper lorry. Front = -Z, pivot on the ground in the middle. "Bed" is an own model whose pivot is the rear hinge.
local function truck(parent: Instance)
	local m = Kit.model(parent, "Truck")
	Kit.box(m, "Chassis", V(4.2, 0.8, 14.6), C(0, 1.9, 0), look("3A4560"))
	studded(Kit.box(m, "Cabin", V(5.6, 4.4, 4.2), C(0, 4.4, -5.4), look("F28A1E")), true)
	studded(Kit.box(m, "Roof", V(5.9, 0.5, 4.5), C(0, 6.8, -5.4), look("D96E12")))
	Kit.box(m, "Windshield", V(4.8, 1.9, 0.2), C(0, 5.2, -7.52), look("9ADCF5"))
	for _, x in { -1, 1 } do
		Kit.box(m, "SideWindow", V(0.2, 1.6, 2), C(x * 2.84, 5.2, -5.7), look("9ADCF5"))
		Kit.cyl(m, "Headlight", 1, 0.35, C(x * 1.9, 3, -7.6) * R(math.pi / 2, 0, 0), look("FFF3A8", M.Neon))
		Kit.box(m, "Mirror", V(0.3, 1.1, 0.6), C(x * 3.25, 5.4, -7.2), look(INK))
		Kit.box(m, "Fender", V(0.6, 0.5, 7), C(x * 2.75, 3, 4.6), look("3A4560"))
		for _, z in { -5.2, 3, 5.8 } do
			Kit.cyl(m, "Wheel", 2.6, 1.1, C(x * 2.35, 1.3, z) * SIDE, look("2A2833", M.Rubber))
			Kit.cyl(m, "Hub", 1.2, 1.16, C(x * 2.35, 1.3, z) * SIDE, look("FFD248"))
		end
	end
	Kit.box(m, "Grille", V(3, 0.9, 0.2), C(0, 3, -7.54), look(INK))
	Kit.box(m, "Bumper", V(6, 0.8, 0.7), C(0, 1.9, -7.7), look(MILK))
	Kit.cyl(m, "Beacon", 0.9, 0.7, C(0, 7.35, -5.4), look("FF7A2B", M.Neon))
	Kit.cyl(m, "Exhaust", 0.55, 4.6, C(-2.5, 6, -2.9), look("8C889C", M.Metal))

	local bed = Kit.model(m, "Bed")
	studded(Kit.box(bed, "Floor", V(5.8, 0.4, 10.4), C(0, 2.6, 2), look("2F7FC4")))
	for _, x in { -1, 1 } do
		local wall = studded(Kit.box(bed, "Wall", V(0.4, 2.8, 10.4), C(x * 2.8, 4.1, 2), look("2F7FC4")), true)
		Blocks.sign(wall, if x < 0 then Enum.NormalId.Left else Enum.NormalId.Right, "TEPPICH-ABFUHR", MILK, 120)
		Kit.box(bed, "Rail", V(0.6, 0.4, 10.6), C(x * 2.8, 5.6, 2), look("1F5E96"))
	end
	studded(Kit.box(bed, "FrontWall", V(5.8, 3.6, 0.4), C(0, 4.5, -3.1), look("1F5E96")), true)
	Kit.box(bed, "Tailgate", V(5.6, 2.6, 0.3), C(0, 4.1, 7.1), look("1F5E96"))
	bed.WorldPivot = C(0, 2.4, 7)
	m.WorldPivot = CFrame.identity -- no PrimaryPart: it would take over the pivot
end

-- What the rider of the scooter sees of it. Pivot = the rider's eyes, looking along -Z. "Skin" and "Sleeve" get the
-- player's own colours, "Needle" turns with the speed.
local function scooter(parent: Instance)
	local m = Kit.model(parent, "Scooter")
	Kit.box(m, "Shield", V(1.7, 1.2, 0.5), C(0, -2.75, -2.75) * R(0.35, 0, 0), look("35B6C9"))
	Kit.box(m, "Stripe", V(0.34, 1.24, 0.54), C(0, -2.75, -2.75) * R(0.35, 0, 0), look(MILK))
	local dash = C(0, -1.72, -2.5) * R(0.62, 0, 0)
	Kit.cyl(m, "Dash", 0.98, 0.42, dash, look("35B6C9"))
	Kit.cyl(m, "Dial", 0.78, 0.46, dash, look("FFF8E7"))
	Kit.cyl(m, "DialRing", 0.86, 0.43, dash, look(INK))
	Kit.box(m, "Needle", V(0.06, 0.04, 0.34), dash * C(0, 0.24, -0.12), look("F4605F"))
	Kit.ball(m, "NeedleCap", 0.13, dash * C(0, 0.23, 0), look(INK))
	for _, x in { -1, 1 } do
		Kit.bar(m, "Bar", V(x * 0.42, -1.78, -2.45), V(x * 1.5, -1.62, -2.12), 0.17, look("E4E8EC", M.Metal))
		local grip = CFrame.lookAt(V(x * 1.42, -1.63, -2.14), V(x * 2.42, -1.5, -1.86))
		Kit.box(m, "Grip", V(0.24, 0.24, 0.74), grip, look("F4605F"))
		Kit.bar(m, "MirrorStem", V(x * 0.95, -1.68, -2.3), V(x * 1.28, -0.98, -2.5), 0.08, look("E4E8EC", M.Metal))
		Kit.cyl(m, "MirrorBack", 0.62, 0.12, C(x * 1.3, -0.88, -2.5) * R(math.pi / 2, 0, 0), look("35B6C9"))
		Kit.cyl(m, "MirrorGlass", 0.5, 0.14, C(x * 1.3, -0.88, -2.49) * R(math.pi / 2, 0, 0), look("BDEBFF"))
		Kit.box(m, "Skin", V(0.52, 0.42, 0.56), CFrame.lookAt(V(x * 1.46, -1.55, -2.08), V(x * 1.3, -1.72, -3)), look("F3C7A0"))
		Kit.box(m, "Skin", V(0.5, 0.5, 0.8), CFrame.lookAt(V(x * 1.6, -1.78, -1.6), V(x * 1.46, -1.55, -2.08)), look("F3C7A0"))
		Kit.box(m, "Sleeve", V(0.6, 0.6, 1.3), CFrame.lookAt(V(x * 1.82, -2.12, -0.9), V(x * 1.6, -1.78, -1.6)), look("4FB4F0"))
	end
	Kit.ball(m, "Bell", 0.3, C(0.62, -1.62, -2.35), look("F0C04E", M.Metal))
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then p.CastShadow = false end
	end
	m.WorldPivot = CFrame.identity
end

-- Grandma's wedding carpet, upright, front = -Z: the same red and gold as the big one on the finale stage.
local function weddingRug(parent: Instance)
	local m = Kit.model(parent, "WeddingRug")
	local cloth = Kit.box(m, "Cloth", V(6, 3.7, 0.2), CFrame.identity, look("E8324A", M.Fabric))
	m.PrimaryPart = cloth
	Kit.box(m, "Border", V(6.5, 4.2, 0.14), CFrame.identity, look(GOLD, M.Carpet))
	for _, side in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local heart = Kit.text(cloth, side, "♥", rgb("FFE27A"), 60)
		heart.Size, heart.Position = UDim2.fromScale(1, 1.3), UDim2.fromScale(0, -0.31) -- the glyph fills only half of its line
		local names = heart:Clone()
		names.Text = "OMA & OPA"
		names.Size, names.Position = UDim2.fromScale(0.8, 0.27), UDim2.fromScale(0.1, 0.66)
		names.Parent = heart.Parent
	end
	for _, x in { -3.45, 3.45 } do
		for i = -5, 5 do Kit.box(m, "Fringe", V(0.45, 0.2, 0.08), C(x, i * 0.36, 0), look(MILK, M.Fabric)) end
	end
end

-- the old red telephone Grandpa pulls out of the pile
local function phone(parent: Instance)
	local m = Kit.model(parent, "Phone")
	m.PrimaryPart = Kit.box(m, "Handle", V(0.26, 1.1, 0.26), CFrame.identity, look("E23B3B"))
	for _, y in { -0.55, 0.55 } do Kit.cyl(m, "Cup", 0.46, 0.3, C(0, y, -0.16) * R(math.pi / 2, 0, 0), look("B32F3C")) end
end

return function(): string
	local folder = Kit.folder(ReplicatedStorage, "FilmModels")
	truck(folder)
	scooter(folder)
	weddingRug(folder)
	phone(folder)
	local old = workspace:FindFirstChild("Oma")
	if old then old:Destroy() end
	-- on the porch in front of the door, looking into the yard
	local porch = (workspace :: any).Yard.OpasBuero.Door.CFrame :: CFrame
	local at = porch * CFrame.new(-0.4, 0, -3.2)
	local floor = workspace:Raycast(at.Position + Vector3.yAxis * 2, -Vector3.yAxis * 8)
	Figures.oma(workspace, CFrame.new(at.X, if floor then floor.Position.Y else 0.8, at.Z) * porch.Rotation)
	return `{#folder:GetDescendants()} film parts`
end
