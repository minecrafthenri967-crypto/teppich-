--!strict
-- HosePath: a floor route from a to b around an axis-aligned rectangle (the carpet plus a margin), in the
-- rectangle's local 2D space (centre 0, half sizes hx, hz). Returns the corners to pass, in order
-- (empty when the straight line already misses the rectangle). Pure, no instances.
local HosePath = {}

local INSET = 1e-3 -- the boundary itself is outside, so a route may run along an edge

-- true when the segment p -> q passes through the open interior of the rectangle (Liang-Barsky clip)
function HosePath.crosses(p: Vector2, q: Vector2, hx: number, hz: number): boolean
	local ax, az = hx - INSET, hz - INSET
	local d = q - p
	local t0, t1 = 0, 1
	for _, edge in { { -d.X, p.X + ax }, { d.X, ax - p.X }, { -d.Y, p.Y + az }, { d.Y, az - p.Y } } do
		local dir, dist = edge[1], edge[2]
		if dir == 0 then
			if dist <= 0 then return false end -- parallel and outside this slab
		else
			local t = dist / dir
			if dir < 0 then
				t0 = math.max(t0, t)
			else
				t1 = math.min(t1, t)
			end
			if t0 >= t1 then return false end
		end
	end
	return t1 - t0 > 1e-6
end

-- Shortest route from a to b over at most two neighbouring corners that never enters the rectangle.
function HosePath.around(a: Vector2, b: Vector2, hx: number, hz: number): { Vector2 }
	if not HosePath.crosses(a, b, hx, hz) then return {} end
	local corners = { Vector2.new(-hx, -hz), Vector2.new(hx, -hz), Vector2.new(hx, hz), Vector2.new(-hx, hz) }
	local best, bestLength = {}, math.huge
	local function try(route: { Vector2 })
		local from, length = a, 0
		for _, point in route do
			if HosePath.crosses(from, point, hx, hz) then return end
			length += (point - from).Magnitude
			from = point
		end
		if HosePath.crosses(from, b, hx, hz) then return end
		length += (b - from).Magnitude
		if length < bestLength then best, bestLength = route, length end
	end
	for i, corner in corners do
		try({ corner })
		try({ corner, corners[i % 4 + 1] })
		try({ corner, corners[(i + 2) % 4 + 1] })
	end
	return best
end

return HosePath
