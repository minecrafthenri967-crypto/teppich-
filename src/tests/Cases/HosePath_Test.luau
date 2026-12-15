--!strict
-- HosePath: the green hose's floor route goes around the carpet, never across it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

return function(t: any)
	local HosePath = require(ReplicatedStorage.Shared.HosePath) :: any
	local HX, HZ = 6.6, 5.1

	local function stays_outside(a: Vector2, route: { Vector2 }, b: Vector2): boolean
		local from = a
		for _, point in route do
			if HosePath.crosses(from, point, HX, HZ) then return false end
			from = point
		end
		return not HosePath.crosses(from, b, HX, HZ)
	end

	t.test("a straight route that misses the carpet needs no corners", function()
		t.expect.equal(#HosePath.around(Vector2.new(-10, 8), Vector2.new(10, 8), HX, HZ), 0)
		t.expect.equal(#HosePath.around(Vector2.new(-10, -5.1), Vector2.new(10, -5.1), HX, HZ), 0) -- along an edge
	end)

	t.test("a route across the carpet goes around one corner", function()
		local a, b = Vector2.new(0, 7), Vector2.new(-12, -6) -- behind the player at the front -> the reel, back left
		local route = HosePath.around(a, b, HX, HZ)
		t.expect.equal(#route, 1)
		t.expect.truthy(stays_outside(a, route, b))
		t.expect.truthy(route[1].X < 0) -- the near (left) side, not the long way round
	end)

	t.test("from one side to the opposite side it takes two neighbouring corners", function()
		local a, b = Vector2.new(0, 7), Vector2.new(0, -7)
		local route = HosePath.around(a, b, HX, HZ)
		t.expect.equal(#route, 2)
		t.expect.truthy(stays_outside(a, route, b))
	end)
end
