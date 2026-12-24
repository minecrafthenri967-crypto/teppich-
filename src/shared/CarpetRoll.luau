--!strict
-- CarpetRoll: a rolled-up carpet, the same one everywhere: in the hands of players and workers, next to the station and on
-- the counter. A round carpet gives a roll with thin ends and a thick middle, a rectangular one the same thickness all over.
local Catalog = require(script.Parent.Config.CarpetCatalog)
local CarpetShape = require(script.Parent.CarpetShape)

local CarpetRoll = {}

local STRIPS = 30 -- the rug is measured in so many strips across its width
local MUD = Color3.fromRGB(205, 180, 155)

local ends: { [number]: number } = {}
-- how thick the ends are against the middle, 0..1
local function endShare(variant: number): number
	if ends[variant] then return ends[variant] end
	local cloth: { number } = {} -- only the strips that have any
	for i = 1, STRIPS do
		local n = 0
		for j = 1, 24 do
			if CarpetShape.inside((i - 0.5) / STRIPS, (j - 0.5) / 24, 1000 + variant) then n += 1 end
		end
		if n > 0 then table.insert(cloth, n) end
	end
	local outer, middle, fifth = 0, 0, math.max(1, #cloth // 5)
	for i = 1, fifth do
		outer += (cloth[i] + cloth[#cloth + 1 - i]) / 2
		middle += cloth[(#cloth - fifth) // 2 + i]
	end
	ends[variant] = math.sqrt(math.clamp(outer / math.max(1, middle), 0.2, 1)) -- the thickness of a roll grows with the root of its cloth
	return ends[variant]
end

local function cylinder(name: string, length: number, diameter: number, image: string, color: Color3, clean: boolean): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = Enum.PartType.Cylinder -- axis along X
	part.Size = Vector3.new(length, diameter, diameter)
	part.Material = Enum.Material.SmoothPlastic
	part.Color = if clean then Color3.fromRGB(214, 192, 152) else Color3.fromRGB(150, 112, 80)
	part.Massless = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	-- the carpet on the curved outside (the four side faces of a cylinder wrap around it)
	for _, face in { Enum.NormalId.Top, Enum.NormalId.Bottom, Enum.NormalId.Front, Enum.NormalId.Back } do
		local texture = Instance.new("Texture")
		texture.Texture, texture.Face, texture.Color3 = image, face, color
		texture.StudsPerTileU, texture.StudsPerTileV = length, diameter * 1.6
		texture.Parent = part
	end
	return part
end

-- The part to place or weld; everything else hangs on it. tint: colour of a rare carpet
function CarpetRoll.new(variant: number, clean: boolean, length: number, diameter: number, tint: Color3?): Part
	local entry = Catalog[variant] or Catalog[1]
	local color = tint or if clean then Color3.new(1, 1, 1) else MUD
	local share = endShare(if Catalog[variant] then variant else 1)
	if share > 0.85 then return cylinder("Rolle", length, diameter, entry.texture, color, clean) end
	local roll = cylinder("Rolle", length, diameter * share, entry.texture, color, clean)
	for i, part in { { 0.82, 0.5 + share / 2 }, { 0.6, 1 } } do -- two steps from the thin ends to the thick middle
		local belly = cylinder(`Bauch{i}`, length * part[1], diameter * part[2], entry.texture, color, clean)
		local weld = Instance.new("Weld") -- a WeldConstraint would forget its place when the roll is moved before it is in the world
		weld.Part0, weld.Part1 = roll, belly
		weld.Parent = belly
		belly.Parent = roll
	end
	return roll
end

return CarpetRoll
