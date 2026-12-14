--!strict
-- WipeGrid: square dirt mask (0 = dirty, 1 = clean). Index = y * size + x, 0-based.
-- A cell is cleaned when its centre lies within `radius` cells of the stroke segment.
local WipeGrid = {}
WipeGrid.__index = WipeGrid

export type WipeGrid = typeof(setmetatable(
	{} :: { size: number, cells: buffer, cleanCount: number },
	WipeGrid
))

function WipeGrid.new(size: number): WipeGrid
	return setmetatable({ size = size, cells = buffer.create(size * size), cleanCount = 0 }, WipeGrid)
end

-- Cleans the capsule between (u0, v0) and (u1, v1) (0..1, clamped); returns newly cleaned indices.
function WipeGrid.paintStroke(self: WipeGrid, u0: number, v0: number, u1: number, v1: number, radius: number): { number }
	local size, cells = self.size, self.cells
	local ax, ay = math.clamp(u0, 0, 1) * size, math.clamp(v0, 0, 1) * size
	local dx, dy = math.clamp(u1, 0, 1) * size - ax, math.clamp(v1, 0, 1) * size - ay
	local len2 = dx * dx + dy * dy
	local r2 = radius * radius

	local minX = math.max(0, math.floor(math.min(ax, ax + dx) - radius - 0.5))
	local maxX = math.min(size - 1, math.ceil(math.max(ax, ax + dx) + radius - 0.5))
	local minY = math.max(0, math.floor(math.min(ay, ay + dy) - radius - 0.5))
	local maxY = math.min(size - 1, math.ceil(math.max(ay, ay + dy) + radius - 0.5))

	local cleaned = {}
	for y = minY, maxY do
		local py = y + 0.5 - ay
		local row = y * size
		for x = minX, maxX do
			local index = row + x
			if buffer.readu8(cells, index) == 0 then
				local px = x + 0.5 - ax
				local t = if len2 > 0 then math.clamp((px * dx + py * dy) / len2, 0, 1) else 0
				local ex, ey = px - t * dx, py - t * dy
				if ex * ex + ey * ey <= r2 then
					buffer.writeu8(cells, index, 1)
					table.insert(cleaned, index)
				end
			end
		end
	end
	self.cleanCount += #cleaned
	return cleaned
end

-- Share of clean cells, 0..1.
function WipeGrid.coverage(self: WipeGrid): number
	return self.cleanCount / (self.size * self.size)
end

-- Cleans every remaining cell (final flash); returns the newly cleaned indices.
function WipeGrid.clearAll(self: WipeGrid): { number }
	local cells = self.cells
	local cleaned = {}
	for index = 0, self.size * self.size - 1 do
		if buffer.readu8(cells, index) == 0 then
			table.insert(cleaned, index)
		end
	end
	buffer.fill(cells, 0, 1)
	self.cleanCount += #cleaned
	return cleaned
end

-- All clean indices, ascending (rebuilds a renderer from scratch).
function WipeGrid.cleanedIndices(self: WipeGrid): { number }
	local cells = self.cells
	local cleaned = {}
	for index = 0, self.size * self.size - 1 do
		if buffer.readu8(cells, index) == 1 then
			table.insert(cleaned, index)
		end
	end
	return cleaned
end

-- UV centres (0..1) of up to `max` block x block squares with the most dirty cells, most first;
-- only blocks with at least minDirty dirty cells count.
function WipeGrid.dirtiestBlocks(self: WipeGrid, block: number, max: number, minDirty: number): { Vector2 }
	local size, cells = self.size, self.cells
	local found = {}
	for by = 0, size - 1, block do
		for bx = 0, size - 1, block do
			local w, h = math.min(block, size - bx), math.min(block, size - by)
			local dirty = 0
			for y = by, by + h - 1 do
				local row = y * size
				for x = bx, bx + w - 1 do
					if buffer.readu8(cells, row + x) == 0 then
						dirty += 1
					end
				end
			end
			if dirty >= minDirty then
				table.insert(found, { dirty = dirty, uv = Vector2.new((bx + w / 2) / size, (by + h / 2) / size) })
			end
		end
	end
	table.sort(found, function(a, b)
		return a.dirty > b.dirty
	end)
	local spots = {}
	for i = 1, math.min(max, #found) do
		spots[i] = found[i].uv
	end
	return spots
end

function WipeGrid.reset(self: WipeGrid)
	buffer.fill(self.cells, 0, 0)
	self.cleanCount = 0
end

return WipeGrid
