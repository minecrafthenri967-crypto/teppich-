--!strict
-- CarpetCarry: pickup point at the mountain's foot and the station range used by server checks.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

return function(t: any)
	local CarpetCarry = require(ReplicatedStorage.Shared.CarpetCarry) :: any

	t.test("pickupPoint is the foot of the bounding box on the side facing the target", function()
		local mountain = CFrame.new(0, 20, -100)
		local size = Vector3.new(80, 40, 70)
		local p = CarpetCarry.pickupPoint(mountain, size, Vector3.new(0, 5, 0)) -- hall straight ahead in +Z
		t.expect.near(p.X, 0)
		t.expect.near(p.Y, 0)
		t.expect.near(p.Z, -65)
		local side = CarpetCarry.pickupPoint(mountain, size, Vector3.new(500, 0, -100)) -- target in +X
		t.expect.near(side.X, 40)
		t.expect.near(side.Z, -100)
	end)

	t.test("rectDistance is 0 inside, horizontal outside, huge far above or below", function()
		local cf = CFrame.new(10, 1, 10)
		t.expect.near(CarpetCarry.rectDistance(cf, 12, 9, Vector3.new(12, 4, 11)), 0)
		t.expect.near(CarpetCarry.rectDistance(cf, 12, 9, Vector3.new(10 + 6 + 3, 4, 10)), 3)
		t.expect.equal(CarpetCarry.rectDistance(cf, 12, 9, Vector3.new(10, 30, 10)), math.huge)
		t.expect.equal(CarpetCarry.rectDistance(cf, 12, 9, Vector3.new(10, -5, 10)), math.huge)
	end)
end
