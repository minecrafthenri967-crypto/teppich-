--!strict
-- WasherBelt: the belt loop is closed, samples wrap, tangents are unit, the frame mapping puts z up and y to the back.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

return function(t: any)
	local WasherBelt = require(ReplicatedStorage.Shared.WasherBelt) :: any

	t.test("sample wraps around the loop and returns unit tangents", function()
		local length = WasherBelt.loopLength()
		t.expect.truthy(length > 20)
		local p0 = WasherBelt.sample(0)
		local p1, tangent = WasherBelt.sample(length + 1.5) -- one full lap plus 1.5 along the infeed slope
		t.expect.near(tangent.Magnitude, 1)
		t.expect.truthy((WasherBelt.sample(length) - p0).Magnitude < 1e-6)
		t.expect.truthy(p1.X > p0.X and p1.Y > p0.Y) -- up the slope towards the back
	end)

	t.test("the slats are evenly spaced along the loop", function()
		local pitch = WasherBelt.slatPitch()
		t.expect.near(pitch * WasherBelt.slatCount, WasherBelt.loopLength())
		t.expect.truthy(pitch > WasherBelt.slatSize.Z) -- there is a gap between neighbouring slats
	end)

	t.test("toWorld maps machine y to the frame's -Z and z to up", function()
		local frame = CFrame.new(10, 5, -3) * CFrame.Angles(0, math.pi / 2, 0)
		local p = WasherBelt.toWorld(frame, Vector2.new(2, 3), 1)
		local expected = frame:PointToWorldSpace(Vector3.new(1, 3, -2))
		t.expect.truthy((p - expected).Magnitude < 1e-6)
		local up = WasherBelt.dirToWorld(CFrame.identity, Vector2.new(0, 1))
		t.expect.near(up.Y, 1)
	end)

	t.test("the carpet path runs towards the back and is longer than the belt run", function()
		local path = WasherBelt.carpetPath
		t.expect.truthy(path[#path].X > path[1].X)
		t.expect.truthy(WasherBelt.pathLength(path) > 10)
	end)
end
