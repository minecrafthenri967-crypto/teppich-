--!strict
-- Edit-mode trim for the existing map. No new hitboxes or ray targets.
local Kit = require(script.Parent.Kit)
local M = Enum.Material
local Blocks = {}
local rgb = Kit.rgb

-- Only Plastic displays Roblox's integral surface studs. One part covers a whole panel.
function Blocks.stud(p: BasePart, sides: boolean?)
	p.Material = M.Plastic
	p.TopSurface = Enum.SurfaceType.Studs
	if sides then
		p.FrontSurface, p.BackSurface = Enum.SurfaceType.Studs, Enum.SurfaceType.Studs
		p.LeftSurface, p.RightSurface = Enum.SurfaceType.Studs, Enum.SurfaceType.Studs
	end
end

function Blocks.box(parent: Instance, name: string, size: Vector3, at: CFrame, hex: string, material: Enum.Material?): Part
	local p = Kit.box(parent, name, size, at, { color = rgb(hex), material = material, collide = false, shadow = false })
	p.CanQuery = false
	if material == M.Plastic then Blocks.stud(p) end
	return p
end

function Blocks.disk(parent: Instance, name: string, diameter: number, height: number, at: CFrame, hex: string): Part
	local p = Kit.cyl(parent, name, diameter, height, at, { color = rgb(hex), collide = false, shadow = false })
	p.CanQuery = false
	return p
end

function Blocks.sign(p: BasePart, side: Enum.NormalId, text: string, color: string, distance: number?)
	local label = Kit.text(p, side, text, rgb(color), 54)
	local gui = label.Parent :: SurfaceGui
	gui.Name = "Lettering"
	gui.LightInfluence = 0.1
	gui.MaxDistance = distance or 110
	gui.ZOffset = 0.02
	local stroke = Instance.new("UIStroke")
	stroke.Color = rgb("172D4C")
	stroke.Thickness = 2.5
	stroke.Parent = label
	return label
end

local GREENS = { { "298649", "61B739", "A0D432" }, { "2E8B57", "55AD3F", "93CB3A" }, { "237A4B", "4FA548", "86C440" } }

-- The block tree of the whole map: three studded crowns, slightly turned against each other. height = trunk, width = lowest crown.
function Blocks.tree(parent: Instance, at: CFrame, height: number, width: number, kind: number)
	local greens = GREENS[kind % #GREENS + 1]
	Blocks.box(parent, "Trunk", Vector3.new(width * 0.2, height, width * 0.2), at * CFrame.new(0, height / 2, 0), "815232", M.Wood).CastShadow = true
	local y = height - width * 0.06
	for i, crown in { { 1, 0.66 }, { 0.78, 0.5 }, { 0.48, 0.3 } } do
		local size = Vector3.new(crown[1], crown[2], crown[1]) * width
		local turn = CFrame.Angles(0, math.rad((kind * 37 + i * 53) % 17 - 8), 0)
		local leaves = Blocks.box(parent, "Leaves", size, at * CFrame.new(0, y + size.Y / 2, 0) * turn, greens[i], M.Plastic)
		Blocks.stud(leaves, true)
		leaves.CastShadow = i < 3
		y += size.Y * 0.94
	end
end

-- Hold the new decoration outside Workspace during construction. Rerunning replaces only our own folder.
function Blocks.build(parent: Instance, name: string, build: (Folder) -> ())
	local batch = Instance.new("Folder")
	batch.Name = name
	build(batch)
	local old = parent:FindFirstChild(name)
	if old then old:Destroy() end
	batch.Parent = parent
	task.wait()
end

return Blocks
