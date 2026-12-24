--!strict
-- CarpetShape: the carpet outline, a rounded rectangle with a slightly wobbly edge.
-- u, v in 0..1 across the carpet (u along width/X, v along depth/Z). Shared by CarpetSim and CarpetMesh.
local Global = require(script.Parent.Config.Global)
local Catalog = require(script.Parent.Config.CarpetCatalog)
local Contours: { [string]: string } = require(script.Parent.CarpetContours)

local CarpetShape = {}

local WIDTH, DEPTH = Global.carpet.width, Global.carpet.depth
local WOBBLE = 0.04 * WIDTH -- edge wobble up to 4 % of the width
local CORNER = 1.2 -- corner radius in studs
local HALF_X, HALF_Z = WIDTH / 2 - WOBBLE - 0.05, DEPTH / 2 - WOBBLE - 0.05
local FREQUENCIES = { 3, 5, 8, 13 }
local WEIGHTS = { 0.4, 0.3, 0.2, 0.1 } -- sum 1, so the wobble stays within WOBBLE

local phaseCache: { [number]: { number } } = {}

local function phases(seed: number): { number }
	local cached = phaseCache[seed]
	if cached then return cached end
	local random = Random.new(seed)
	local out = {}
	for k = 1, #FREQUENCIES do
		out[k] = random:NextNumber(0, 2 * math.pi)
	end
	phaseCache[seed] = out
	return out
end

-- Signed distance to the edge in studs, negative inside.
function CarpetShape.distance(u: number, v: number, seed: number): number
	local entry = Catalog[seed - 1000]
	local contour = entry and Contours[if entry.name == "41_hochzeit" then "39_basketball" else entry.name] -- the wedding carpet uses that mesh
	if contour then
		local x, y = math.clamp(u, 0, 1) * 64, math.clamp(v, 0, 1) * 48
		local ix, iy = math.min(math.floor(x), 63), math.min(math.floor(y), 47)
		local index = iy * 65 + ix + 1
		local a, b = string.byte(contour, index, index + 1)
		local c, d = string.byte(contour, index + 65, index + 66)
		local top = a + (b - a) * (x - ix)
		local bottom = c + (d - c) * (x - ix)
		return (top + (bottom - top) * (y - iy) - 79) / 32
	end
	local x, z = (u - 0.5) * WIDTH, (v - 0.5) * DEPTH
	local qx = math.abs(x) - (HALF_X - CORNER)
	local qz = math.abs(z) - (HALF_Z - CORNER)
	local ox, oz = math.max(qx, 0), math.max(qz, 0)
	local box = math.sqrt(ox * ox + oz * oz) + math.min(math.max(qx, qz), 0) - CORNER
	local angle = math.atan2(z / DEPTH, x / WIDTH)
	local p = phases(seed)
	local wobble = 0
	for k, frequency in FREQUENCIES do
		wobble += WEIGHTS[k] * math.sin(frequency * angle + p[k])
	end
	return box - WOBBLE * wobble
end

function CarpetShape.inside(u: number, v: number, seed: number): boolean
	return CarpetShape.distance(u, v, seed) <= 0
end

return CarpetShape
