--!strict
-- WipeGrid: dirt mask logic the client renderer (Task 7) paints from.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

return function(t: any)
	local WipeGrid = require(ReplicatedStorage.Shared.WipeGrid) :: any
	local SIZE = 128

	t.test("new grid has coverage 0", function()
		t.expect.equal(WipeGrid.new(SIZE):coverage(), 0)
	end)

	t.test("single point stroke with radius 4 cleans about pi*4^2 cells", function()
		local cleaned = WipeGrid.new(SIZE):paintStroke(0.5, 0.5, 0.5, 0.5, 4)
		t.expect.truthy(#cleaned >= 40 and #cleaned <= 60)
	end)

	t.test("fast horizontal swipe leaves no dirty cell on its row", function()
		local grid = WipeGrid.new(SIZE)
		local cleaned = grid:paintStroke(0, 0.5, 1, 0.5, 2)
		local set = {}
		for _, index in cleaned do
			t.expect.falsy(set[index]) -- each index reported once
			set[index] = true
		end
		local y = SIZE // 2
		for x = 0, SIZE - 1 do
			t.expect.truthy(set[y * SIZE + x])
		end
		t.expect.near(grid:coverage(), #cleaned / (SIZE * SIZE), 1e-9)
	end)

	t.test("repainting the same stroke returns nothing new", function()
		local grid = WipeGrid.new(SIZE)
		grid:paintStroke(0.2, 0.3, 0.6, 0.7, 5)
		local before = grid:coverage()
		t.expect.equal(#grid:paintStroke(0.2, 0.3, 0.6, 0.7, 5), 0)
		t.expect.equal(grid:coverage(), before)
	end)

	t.test("out-of-range coordinates are clamped to in-bounds cells", function()
		local grid = WipeGrid.new(SIZE)
		local cleaned = grid:paintStroke(-1, 2, -1, 2, 3)
		t.expect.truthy(#cleaned > 0)
		for _, index in cleaned do
			t.expect.truthy(index >= 0 and index < SIZE * SIZE)
			t.expect.truthy(index % SIZE <= 3 and index // SIZE >= SIZE - 4) -- corner (u=0, v=1)
		end
	end)

	t.test("clearAll returns exactly the previously dirty cells", function()
		local grid = WipeGrid.new(SIZE)
		local first = grid:paintStroke(0.1, 0.1, 0.9, 0.9, 6)
		local rest = grid:clearAll()
		t.expect.equal(grid:coverage(), 1)
		t.expect.equal(#first + #rest, SIZE * SIZE)
		local wasClean = {}
		for _, index in first do
			wasClean[index] = true
		end
		for _, index in rest do
			t.expect.falsy(wasClean[index])
		end
		t.expect.equal(#grid:clearAll(), 0)
	end)

	t.test("reset makes coverage 0 again", function()
		local grid = WipeGrid.new(SIZE)
		grid:clearAll()
		grid:reset()
		t.expect.equal(grid:coverage(), 0)
		t.expect.equal(#grid:paintStroke(0.5, 0.5, 0.5, 0.5, 4) > 0, true)
	end)

	t.test("cleanedIndices returns exactly the painted cells", function()
		local grid = WipeGrid.new(SIZE)
		grid:paintStroke(0.2, 0.3, 0.6, 0.7, 5)
		local cleaned = grid:cleanedIndices()
		t.expect.equal(#cleaned, math.round(grid:coverage() * SIZE * SIZE))
		for i = 2, #cleaned do
			t.expect.truthy(cleaned[i] > cleaned[i - 1])
		end
	end)

	-- cleans every cell outside x 32..47 / y 64..79 with single-point strokes
	local function gridWithOneDirtyBlock()
		local grid = WipeGrid.new(SIZE)
		for y = 0, SIZE - 1 do
			for x = 0, SIZE - 1 do
				if x < 32 or x > 47 or y < 64 or y > 79 then
					local u, v = (x + 0.5) / SIZE, (y + 0.5) / SIZE
					grid:paintStroke(u, v, u, v, 0.5)
				end
			end
		end
		return grid
	end

	t.test("dirtiestBlocks finds the one dirty block", function()
		local spots = gridWithOneDirtyBlock():dirtiestBlocks(16, 3, 64)
		t.expect.equal(#spots, 1)
		t.expect.near(spots[1].X, 40 / SIZE, 1 / SIZE)
		t.expect.near(spots[1].Y, 72 / SIZE, 1 / SIZE)
	end)

	t.test("dirtiestBlocks ignores blocks below minDirty", function()
		t.expect.deepEqual(gridWithOneDirtyBlock():dirtiestBlocks(16, 3, 257), {})
	end)

	t.test("1000 strokes with radius 10 on a 128 grid take under 50 ms", function()
		local grid = WipeGrid.new(SIZE)
		local rng = Random.new(1)
		local start = os.clock()
		for _ = 1, 1000 do
			local u, v = rng:NextNumber(), rng:NextNumber()
			grid:paintStroke(u, v, u + rng:NextNumber(-0.05, 0.05), v + rng:NextNumber(-0.05, 0.05), 10)
		end
		local elapsed = (os.clock() - start) * 1000
		print(string.format("WipeGrid perf: 1000 strokes in %.2f ms", elapsed))
		t.expect.truthy(elapsed < 50)
	end)
end
