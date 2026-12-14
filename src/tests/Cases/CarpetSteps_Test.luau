--!strict
-- CarpetSteps: spray -> scrub -> squeegee state machine on one shared WipeGrid (Review Focus 1, 4).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

return function(t: any)
	local Shared = ReplicatedStorage.Shared
	local CarpetSteps = require(Shared.CarpetSteps) :: any
	local Global = require(Shared.Config.Global) :: any
	local SIZE = 64

	local function new()
		return CarpetSteps.new(Global.steps, SIZE)
	end

	-- paints full-width horizontal rows from the top until coverage reaches target
	local function paintTo(steps: any, target: number)
		local row = 0
		while steps:coverage() < target and row < SIZE do
			local v = (row + 0.5) / SIZE
			steps:paint(0, v, 1, v, 0.5)
			row += 1
		end
	end

	t.test("starts at step 1 with coverage 0", function()
		local steps = new()
		t.expect.equal(steps:index(), 1)
		t.expect.equal(steps:step().id, "spray")
		t.expect.equal(steps:coverage(), 0)
		t.expect.falsy(steps:isFinal())
	end)

	t.test("shouldAdvance only after doneAt", function()
		local steps = new()
		local doneAt = Global.steps[1].doneAt
		-- one row is 1/64 of the grid: stop one row short of doneAt
		paintTo(steps, doneAt - 1.5 / SIZE)
		t.expect.truthy(steps:coverage() < doneAt)
		t.expect.falsy(steps:shouldAdvance())
		paintTo(steps, doneAt)
		t.expect.truthy(steps:shouldAdvance())
	end)

	t.test("advance returns the remaining cells and resets coverage", function()
		local steps = new()
		paintTo(steps, 0.85)
		local cleanedBefore = math.round(steps:coverage() * SIZE * SIZE)
		t.expect.equal(#steps:advance(), SIZE * SIZE - cleanedBefore)
		t.expect.equal(steps:index(), 2)
		t.expect.equal(steps:step().id, "scrub")
		t.expect.equal(steps:coverage(), 0)
	end)

	t.test("final step never asks to advance", function()
		local steps = new()
		steps:advance()
		steps:advance()
		paintTo(steps, 1)
		t.expect.equal(steps:index(), 3)
		t.expect.truthy(steps:isFinal())
		t.expect.equal(steps:coverage(), 1)
		t.expect.falsy(steps:shouldAdvance())
	end)

	t.test("paint after advance does not reuse the old stroke", function()
		local steps = new()
		steps:paint(0, 0.5, 0.5, 0.5, 2)
		steps:advance()
		local cleaned = steps:paint(0.9, 0.9, 0.9, 0.9, 2)
		t.expect.truthy(#cleaned >= 8 and #cleaned <= 16) -- ~pi * 2^2
	end)

	t.test("cleaned lists the current step's cells", function()
		local steps = new()
		steps:advance()
		local painted = steps:paint(0.2, 0.2, 0.4, 0.2, 3)
		t.expect.equal(#steps:cleaned(), #painted)
	end)

	t.test("reset goes back to step 1", function()
		local steps = new()
		steps:advance()
		paintTo(steps, 0.5)
		steps:reset()
		t.expect.equal(steps:index(), 1)
		t.expect.equal(steps:coverage(), 0)
	end)
end
