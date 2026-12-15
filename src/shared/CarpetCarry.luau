--!strict
-- CarpetCarry: where dirty carpets are picked up (the carpet mountain's foot) and put down (a station's carpet).
-- Pure geometry, shared by the server checks and the client hints so both agree on the ranges.
local CarpetCarry = {}

-- The point on the bottom of the mountain's bounding box where a ray from its centre towards `toward` leaves the box.
function CarpetCarry.pickupPoint(mountain: CFrame, size: Vector3, toward: Vector3): Vector3
	local d = mountain:PointToObjectSpace(toward) * Vector3.new(1, 0, 1)
	d = if d.Magnitude > 1e-3 then d.Unit else Vector3.zAxis
	local tx = if math.abs(d.X) > 1e-6 then size.X / 2 / math.abs(d.X) else math.huge
	local tz = if math.abs(d.Z) > 1e-6 then size.Z / 2 / math.abs(d.Z) else math.huge
	return mountain:PointToWorldSpace(d * math.min(tx, tz) - Vector3.yAxis * size.Y / 2)
end

-- Horizontal distance from p to a sizeX x sizeZ rectangle centred on cf (0 inside it);
-- math.huge when p is more than 2 studs below or 8 above the rectangle's plane.
function CarpetCarry.rectDistance(cf: CFrame, sizeX: number, sizeZ: number, p: Vector3): number
	local q = cf:PointToObjectSpace(p)
	if q.Y < -2 or q.Y > 8 then
		return math.huge
	end
	local dx = math.max(0, math.abs(q.X) - sizeX / 2)
	local dz = math.max(0, math.abs(q.Z) - sizeZ / 2)
	return math.sqrt(dx * dx + dz * dz)
end

return CarpetCarry
