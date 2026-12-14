--!strict
-- CarpetSteps: the spray -> scrub -> squeegee flow of one carpet. Pure logic on one WipeGrid,
-- which is reset between steps so every step starts at coverage 0.
local Types = require(script.Parent.Types)
local WipeGrid = require(script.Parent.WipeGrid)

local CarpetSteps = {}
CarpetSteps.__index = CarpetSteps

export type CarpetSteps = typeof(setmetatable(
	{} :: { steps: { Types.StepDef }, grid: WipeGrid.WipeGrid, current: number },
	CarpetSteps
))

function CarpetSteps.new(steps: { Types.StepDef }, size: number): CarpetSteps
	assert(#steps >= 1, "CarpetSteps needs at least one step")
	return setmetatable({ steps = steps, grid = WipeGrid.new(size), current = 1 }, CarpetSteps)
end

function CarpetSteps.index(self: CarpetSteps): number
	return self.current
end

function CarpetSteps.step(self: CarpetSteps): Types.StepDef
	return self.steps[self.current]
end

function CarpetSteps.isFinal(self: CarpetSteps): boolean
	return self.current == #self.steps
end

function CarpetSteps.coverage(self: CarpetSteps): number
	return self.grid:coverage()
end

-- paints the current step; returns the newly covered indices
function CarpetSteps.paint(self: CarpetSteps, u0: number, v0: number, u1: number, v1: number, radius: number): { number }
	return self.grid:paintStroke(u0, v0, u1, v1, radius)
end

-- the final step ends by the player (roll-up), never automatically
function CarpetSteps.shouldAdvance(self: CarpetSteps): boolean
	return not self:isFinal() and self.grid:coverage() >= self:step().doneAt
end

-- returns the current step's remaining cells (for the renderer to fill), then starts the next step
function CarpetSteps.advance(self: CarpetSteps): { number }
	local rest = self.grid:clearAll()
	self.grid:reset()
	self.current = math.min(self.current + 1, #self.steps)
	return rest
end

-- cells covered in the current step (renderer rebuild)
function CarpetSteps.cleaned(self: CarpetSteps): { number }
	return self.grid:cleanedIndices()
end

function CarpetSteps.missedSpots(self: CarpetSteps, block: number, max: number, minDirty: number): { Vector2 }
	return self.grid:dirtiestBlocks(block, max, minDirty)
end

function CarpetSteps.reset(self: CarpetSteps)
	self.grid:reset()
	self.current = 1
end

return CarpetSteps
