--!strict
-- CarpetSim: per-cell carpet material (spec 10f). Pure, no instances.
-- Cells: index i = y * w + x (0-based), u = (x + 0.5) / w, v = (y + 0.5) / h.
-- Fields (f32 buffers): dirt 0..1, hard 0..0.9, wet 0..1, foam 0..1.5 (piles may hold more), grime (dirt loosened into the foam).
-- "Ausmal-Verbot": every effect is a rate per second with a soft radius; nothing flips a cell in one frame.
local Global = require(script.Parent.Config.Global)
local CarpetShape = require(script.Parent.CarpetShape)

local CarpetSim = {}
CarpetSim.__index = CarpetSim

export type CarpetSim = typeof(setmetatable(
	{} :: {
		w: number,
		h: number,
		seed: number,
		inside: buffer, -- u8, 1 = cell centre inside the shape
		insideCount: number,
		dirt: buffer,
		crust: buffer, -- loose surface thickness, independent of embedded dirt
		runoff: buffer, -- moving muddy water, rendered independently of soap
		hard: buffer,
		wet: buffer,
		foam: buffer,
		grime: buffer,
		scratch: buffer,
		-- paint rect (taken by takeDirtyRect) and the last effect rect (tick spreads there)
		dx0: number, dy0: number, dx1: number, dy1: number,
		lx0: number, ly0: number, lx1: number, ly1: number,
		carryFoam: number,
		carryGrime: number,
	},
	CarpetSim
))

local FOAM_MAX = 1.5
local GRID = 16777216 -- 2^24: brush moves dirt in steps that f32 stores exactly, so dirt + grime is conserved

local function readf(b: buffer, i: number): number
	return buffer.readf32(b, i * 4)
end

local function writef(b: buffer, i: number, value: number)
	buffer.writef32(b, i * 4, value)
end

-- 1 out to inner * radius, smooth falloff to 0 at the radius
local function falloff(distance: number, radius: number, inner: number): number
	local t = math.clamp((radius - distance) / ((1 - inner) * radius), 0, 1)
	return t * t * (3 - 2 * t)
end

function CarpetSim.new(w: number, h: number, seed: number): CarpetSim
	local n = w * h
	local self = setmetatable({
		w = w,
		h = h,
		seed = seed,
		inside = buffer.create(n),
		insideCount = 0,
		dirt = buffer.create(n * 4),
		crust = buffer.create(n * 4),
		runoff = buffer.create(n * 4),
		hard = buffer.create(n * 4),
		wet = buffer.create(n * 4),
		foam = buffer.create(n * 4),
		grime = buffer.create(n * 4),
		scratch = buffer.create(n * 4),
		dx0 = math.huge, dy0 = math.huge, dx1 = -1, dy1 = -1,
		lx0 = 0, ly0 = 0, lx1 = -1, ly1 = -1,
		carryFoam = 0,
		carryGrime = 0,
	}, CarpetSim)

	local count = 0
	for y = 0, h - 1 do
		for x = 0, w - 1 do
			if CarpetShape.inside((x + 0.5) / w, (y + 0.5) / h, seed) then
				buffer.writeu8(self.inside, y * w + x, 1)
				count += 1
			end
		end
	end
	self.insideCount = count

	-- hardness: soft base 0..0.2 plus a few ragged crusts 0.6..0.9
	local random = Random.new(seed)
	local crusts = {}
	for k = 1, random:NextInteger(4, 7) do
		crusts[k] = {
			x = random:NextNumber(0.12, 0.88) * w,
			y = random:NextNumber(0.12, 0.88) * h,
			r = random:NextNumber(3, 6),
			hard = random:NextNumber(0.6, 0.9),
		}
	end
	local z = (seed % 997) * 0.37 + 0.5
	for y = 0, h - 1 do
		for x = 0, w - 1 do
			local hard = 0.2 * math.clamp(math.noise(x * 0.09, y * 0.09, z) + 0.5, 0, 1)
			for k, crust in crusts do
				local away = (x + 0.5 - crust.x) ^ 2 + (y + 0.5 - crust.y) ^ 2
				if away > (1.25 * crust.r) ^ 2 then continue end -- 80,000 noise calls less per carpet
				local ragged = crust.r * (0.75 + 0.5 * math.clamp(math.noise(x * 0.35, y * 0.35, z + k) + 0.5, 0, 1))
				if away <= ragged * ragged then
					hard = math.max(hard, crust.hard)
				end
			end
			writef(self.hard, y * w + x, hard)
		end
	end
	self:reset()
	return self
end

-- Dirt back to 1 inside, wet/foam/grime to 0. Hardness stays (it belongs to the carpet).
function CarpetSim.reset(self: CarpetSim)
	local n = self.w * self.h
	for i = 0, n - 1 do
		writef(self.dirt, i, if buffer.readu8(self.inside, i) == 1 then 1 else 0)
		writef(self.crust, i, if buffer.readu8(self.inside, i) == 1 then 1 else 0)
	end
	buffer.fill(self.wet, 0, 0)
	buffer.fill(self.runoff, 0, 0)
	buffer.fill(self.foam, 0, 0)
	buffer.fill(self.grime, 0, 0)
	self.carryFoam, self.carryGrime = 0, 0
	self.lx0, self.ly0, self.lx1, self.ly1 = 0, 0, -1, -1
	self:_markDirty(0, 0, self.w - 1, self.h - 1)
end

function CarpetSim.flattenCrust(self: CarpetSim)
	buffer.fill(self.crust, 0, 0)
	self:_markDirty(0, 0, self.w - 1, self.h - 1)
end

-- The washer cleans consecutive rows from the leading edge.
function CarpetSim.washRows(self: CarpetSim, first: number, last: number)
	local offset = first * self.w * 4
	local count = (last - first + 1) * self.w * 4
	buffer.fill(self.dirt, offset, 0, count)
	buffer.fill(self.crust, offset, 0, count)
	self:_markDirty(0, first, self.w - 1, last)
end

function CarpetSim._markDirty(self: CarpetSim, x0: number, y0: number, x1: number, y1: number)
	self.dx0 = math.min(self.dx0, x0)
	self.dy0 = math.min(self.dy0, y0)
	self.dx1 = math.max(self.dx1, x1)
	self.dy1 = math.max(self.dy1, y1)
end

function CarpetSim._touch(self: CarpetSim, x0: number, y0: number, x1: number, y1: number)
	self:_markDirty(x0, y0, x1, y1)
	self.lx0, self.ly0, self.lx1, self.ly1 = x0, y0, x1, y1
end

-- Calls fn(i, weight) for every inside cell within `radius` cells of (u, v), weight 0..1:
-- full out to inner * radius (default half), then a soft edge.
function CarpetSim._disc(self: CarpetSim, u: number, v: number, radius: number, fn: (number, number) -> (), inner: number?, paintOnly: boolean?)
	local full = inner or 0.5
	local w, h = self.w, self.h
	local r = math.max(radius, 1)
	local cx, cy = u * w, v * h
	local x0, x1 = math.max(0, math.floor(cx - r)), math.min(w - 1, math.ceil(cx + r))
	local y0, y1 = math.max(0, math.floor(cy - r)), math.min(h - 1, math.ceil(cy + r))
	if x0 > x1 or y0 > y1 then return end
	for y = y0, y1 do
		local dy = y + 0.5 - cy
		for x = x0, x1 do
			local i = y * w + x
			if buffer.readu8(self.inside, i) == 1 then
				local dx = x + 0.5 - cx
				local weight = falloff(math.sqrt(dx * dx + dy * dy), r, full)
				if weight > 0 then fn(i, weight) end
			end
		end
	end
	if paintOnly then
		self:_markDirty(x0, y0, x1, y1)
	else
		self:_touch(x0, y0, x1, y1)
	end
end

function CarpetSim.setHardness(self: CarpetSim, i: number, hard: number)
	writef(self.hard, i, math.clamp(hard, 0, 0.9))
	local x, y = i % self.w, i // self.w
	self:_markDirty(x, y, x, y)
end

-- loose mud (0..1) at a point of the carpet
function CarpetSim.crustAt(self: CarpetSim, u: number, v: number): number
	return readf(self.crust, math.clamp(math.floor(v * self.h), 0, self.h - 1) * self.w + math.clamp(math.floor(u * self.w), 0, self.w - 1))
end

-- a random point on the carpet, not at its rim
function CarpetSim.randomSpot(self: CarpetSim): Vector2
	for _ = 1, 40 do
		local at = Vector2.new(0.15 + math.random() * 0.7, 0.15 + math.random() * 0.7)
		if CarpetShape.distance(at.X, at.Y, self.seed) < -0.6 then return at end
	end
	return Vector2.new(0.5, 0.5)
end

function CarpetSim.isInside(self: CarpetSim, i: number): boolean
	return buffer.readu8(self.inside, i) == 1
end

function CarpetSim.cell(self: CarpetSim, i: number): (number, number, number, number, number)
	return readf(self.dirt, i), readf(self.hard, i), readf(self.wet, i), readf(self.foam, i), readf(self.grime, i)
end

-- Water exposes the pattern while leaving embedded dirt for the brush.
function CarpetSim.hose(self: CarpetSim, u: number, v: number, dt: number, radius: number?): number
    local removed = 0
    local cfg = Global.hose
    local r = radius or cfg.radius
    self:_disc(u, v, r, function(i, weight)
        if readf(self.wet, i) >= 1 and readf(self.crust, i) <= 0 and readf(self.dirt, i) <= 0.7 then return end -- nothing left to do here
        writef(self.wet, i, math.min(1, readf(self.wet, i) + cfg.wetRate * dt * weight))
        local dirt = readf(self.dirt, i)
        local loose = readf(self.crust, i)
        local pressure = cfg.rinse * dt * (1 - 0.4 * readf(self.hard, i)) * weight
        local eroded = math.min(loose, pressure * 16)
        writef(self.crust, i, loose - eroded)
        removed += eroded
        -- the hose never cleans: embedded dirt only rinses down to 0.7, slower than the clumps erode
        if dirt > 0.7 then
            local resistance = 1 - 0.4 * readf(self.hard, i)
            local remaining = math.max(0.7, dirt - cfg.dirtRinse * dt * resistance * weight)
            writef(self.dirt, i, remaining)
        end
    end, 0.8)
    return removed
end
-- Add or remove one moving patch. The soft footprints overlap on the carpet.
function CarpetSim.stampRunoff(self: CarpetSim, u: number, v: number, radius: number, amount: number)
	self:_disc(u, v, radius, function(i, weight)
		writef(self.runoff, i, math.max(0, readf(self.runoff, i) + amount * weight))
	end, nil, true)
end

-- The stream of the bucket: foam and water rise under it for as long as it runs there.
function CarpetSim.streamSoap(self: CarpetSim, u: number, v: number, radius: number, dt: number)
	local rise = Global.soapRate * dt
	self:_disc(u, v, radius, function(i, weight)
		local foam, wet = readf(self.foam, i), readf(self.wet, i)
		if foam < 0.74 then writef(self.foam, i, math.min(0.74, foam + rise * weight)) end
		if wet < 0.92 then writef(self.wet, i, math.min(0.92, wet + rise * weight)) end
	end, 0.8)
end

-- One shot of soap (foam cannon) spreads from where it was poured to radius cells (progress 0..1) and wets, too (spots the hose missed
-- are taken along). Holes and space outside the rug stay dry.
function CarpetSim.pourSoap(self: CarpetSim, u: number, v: number, radius: number, progress: number)
	self:_disc(u, v, 3 + (radius - 3) * math.clamp(progress, 0, 1), function(i, weight)
		writef(self.foam, i, math.max(readf(self.foam, i), 0.74 * math.min(1, weight * 1.4)))
		writef(self.wet, i, math.max(readf(self.wet, i), 0.92 * weight))
	end, 0.88)
end

-- Loosens dirt into the foam (needs wet; without foam only bareFoam as fast; crusts are slower) and whips up existing foam.
-- The floor machine cleans at full strength out to brush.edge of its radius (what you see is what cleans).
-- Returns the dirt loosened this call and how many crust cells (hard >= 0.5) just came clean ("pops").
function CarpetSim.brush(self: CarpetSim, u: number, v: number, radius: number, dt: number): (number, number)
	local cfg = Global.brush
	local scrubbed = Global.levels.scrubbed
	local total, pops = 0, 0
	self:_disc(u, v, radius, function(i, weight)
		local dirt, foam = readf(self.dirt, i), readf(self.foam, i)
		local soap = cfg.bareFoam + (1 - cfg.bareFoam) * math.min(foam, 1)
		local rate = cfg.power * dt * readf(self.wet, i) * soap * (1 - cfg.hardSlow * readf(self.hard, i)) * weight
		local loosened = math.floor(math.min(dirt, rate) * GRID) / GRID
		if loosened > 0 then
			writef(self.dirt, i, dirt - loosened)
			writef(self.crust, i, math.min(readf(self.crust, i), math.max(0, (dirt - loosened - scrubbed) / (1 - scrubbed))))
			writef(self.grime, i, readf(self.grime, i) + loosened)
			total += loosened
			if dirt > scrubbed and dirt - loosened <= scrubbed and readf(self.hard, i) >= 0.5 then pops += 1 end
		end
		-- the brush drags soapy water along: a corner that hose and soap both missed must not block the step
		writef(self.wet, i, math.min(1, readf(self.wet, i) + cfg.carry * dt * weight))
		if foam > 0 then -- a dry carpet does not foam
			writef(self.foam, i, math.max(foam, math.min(FOAM_MAX, foam + cfg.whip * dt * weight)))
		end
	end, cfg.edge)
	return total, pops
end

-- Squeegee lip swept from (u0, v0) to (u1, v1): a capsule of halfWidth cells (default: the start tool's).
-- Takes all foam and grime, dries to 30 % and strips a share of the dirt scaled by the distance moved.
-- Returns the collected foam volume and grime.
function CarpetSim.squeegee(self: CarpetSim, u0: number, v0: number, u1: number, v1: number, halfWidth: number?): (number, number)
	local cfg = Global.squeegee
	local w, h = self.w, self.h
	local r = halfWidth or Global.reach.squeegee
	local ax, ay = u0 * w, v0 * h
	local dx, dy = u1 * w - ax, v1 * h - ay
	local len2 = dx * dx + dy * dy
	local pass = math.min(1, math.sqrt(len2) / (2 * r)) -- one full pass over a cell strips `strip`
	local x0 = math.max(0, math.floor(math.min(ax, ax + dx) - r))
	local x1 = math.min(w - 1, math.ceil(math.max(ax, ax + dx) + r))
	local y0 = math.max(0, math.floor(math.min(ay, ay + dy) - r))
	local y1 = math.min(h - 1, math.ceil(math.max(ay, ay + dy) + r))
	if x0 > x1 or y0 > y1 then return 0, 0 end
	local volume, grime = 0, 0
	for y = y0, y1 do
		local py = y + 0.5 - ay
		for x = x0, x1 do
			local i = y * w + x
			if buffer.readu8(self.inside, i) == 1 then
				local px = x + 0.5 - ax
				local t = if len2 > 0 then math.clamp((px * dx + py * dy) / len2, 0, 1) else 0
				local ex, ey = px - t * dx, py - t * dy
				if ex * ex + ey * ey <= r * r then
					volume += readf(self.foam, i)
					grime += readf(self.grime, i)
					writef(self.foam, i, 0)
					writef(self.grime, i, 0)
					writef(self.wet, i, readf(self.wet, i) * 0.3)
					if pass > 0 then
						local dirt = readf(self.dirt, i)
						local remaining = math.max(0, dirt - cfg.strip * (1 - cfg.hardStrip * readf(self.hard, i)) * pass)
						writef(self.dirt, i, remaining)
						writef(self.crust, i, math.min(readf(self.crust, i), math.max(0, (remaining - Global.levels.clean) / (1 - Global.levels.clean))))
					end
				end
			end
		end
	end
	self:_touch(x0, y0, x1, y1)
	self.carryFoam += volume
	self.carryGrime += grime
	return volume, grime
end

-- Puts `volume` foam back as a round pile (the wave was let go on the carpet).
-- grime defaults to the share the squeegee carried since the last drop.
function CarpetSim.dropFoam(self: CarpetSim, u: number, v: number, volume: number, grime: number?)
	if volume <= 0 then return end
	local dropGrime = grime or (if self.carryFoam > 0 then volume * self.carryGrime / self.carryFoam else 0)
	self.carryFoam, self.carryGrime = 0, 0
	local radius = math.max(2, math.sqrt(volume / (0.6 * math.pi)))
	local total = 0
	self:_disc(u, v, radius, function(_, weight) total += weight end)
	if total <= 0 then return end
	self:_disc(u, v, radius, function(i, weight)
		writef(self.foam, i, readf(self.foam, i) + volume * weight / total)
		writef(self.grime, i, readf(self.grime, i) + dropGrime * weight / total)
	end)
end

-- Wetness runs into the four neighbours inside the last changed rect (+2 cells).
function CarpetSim.tick(self: CarpetSim, dt: number)
	if self.lx1 < self.lx0 then return end
	local w, h = self.w, self.h
	local k = math.min(0.25, Global.hose.spread * dt) -- <= 0.25 keeps every new value between its neighbours
	local x0, y0 = math.max(0, self.lx0 - 2), math.max(0, self.ly0 - 2)
	local x1, y1 = math.min(w - 1, self.lx1 + 2), math.min(h - 1, self.ly1 + 2)
	local inside, wet, scratch = self.inside, self.wet, self.scratch
	for y = y0, y1 do
		for x = x0, x1 do
			local i = y * w + x
			local value = readf(wet, i)
			if buffer.readu8(inside, i) == 1 then
				local flow = 0
				if x > 0 and buffer.readu8(inside, i - 1) == 1 then flow += readf(wet, i - 1) - value end
				if x < w - 1 and buffer.readu8(inside, i + 1) == 1 then flow += readf(wet, i + 1) - value end
				if y > 0 and buffer.readu8(inside, i - w) == 1 then flow += readf(wet, i - w) - value end
				if y < h - 1 and buffer.readu8(inside, i + w) == 1 then flow += readf(wet, i + w) - value end
				value += k * flow
			end
			writef(scratch, i, value)
		end
	end
	local cx0, cy0, cx1, cy1 = math.huge, math.huge, -1, -1
	for y = y0, y1 do
		for x = x0, x1 do
			local i = y * w + x
			local value = readf(scratch, i)
			if math.abs(value - readf(wet, i)) > 1e-4 then -- tiny drifts are dropped: no endless repaints
				cx0, cy0 = math.min(cx0, x), math.min(cy0, y)
				cx1, cy1 = math.max(cx1, x), math.max(cy1, y)
				writef(wet, i, value)
			end
		end
	end
	if cx1 >= 0 then
		self:_markDirty(cx0, cy0, cx1, cy1)
	else
		self.lx1 = self.lx0 - 1 -- the water has come to rest: sleep until the next tool touches the carpet
	end
end

local function cellMatches(self: CarpetSim, metric: string, i: number): boolean
	if metric == "wet" then
		return readf(self.wet, i) >= 0.5
	elseif metric == "foam" then
		return readf(self.foam, i) >= 0.5
	elseif metric == "scrubbed" then
		return readf(self.dirt, i) <= Global.levels.scrubbed
	elseif metric == "clean" then
		return readf(self.dirt, i) <= Global.levels.clean and readf(self.foam, i) == 0
	end
	error("unknown metric " .. metric)
end

-- Share of the cells inside the shape that meet `metric` ("wet", "foam", "scrubbed", "clean"). Runs over the whole carpet
-- ten times a second, so the metric is looked at once and not in every cell.
function CarpetSim.share(self: CarpetSim, metric: string): number
	local levels, inside = Global.levels, self.inside
	local count, cells = 0, self.w * self.h - 1
	if metric == "wet" or metric == "foam" then
		local field = if metric == "wet" then self.wet else self.foam
		for i = 0, cells do
			if readf(field, i) >= 0.5 and buffer.readu8(inside, i) == 1 then count += 1 end
		end
	elseif metric == "scrubbed" then
		for i = 0, cells do
			if buffer.readu8(inside, i) == 1 and readf(self.dirt, i) <= levels.scrubbed then count += 1 end
		end
	else
		for i = 0, cells do
			if buffer.readu8(inside, i) == 1 and cellMatches(self, metric, i) then count += 1 end
		end
	end
	return if self.insideCount > 0 then count / self.insideCount else 0
end

-- Centres (u, v) of the blocks with the most inside cells that miss the metric, at least minDirty each.
function CarpetSim.missedSpots(self: CarpetSim, block: number, max: number, minDirty: number, metric: string?): { Vector2 }
	local w, h = self.w, self.h
	local found = {}
	for by = 0, h - 1, block do
		for bx = 0, w - 1, block do
			local bw, bh = math.min(block, w - bx), math.min(block, h - by)
			local dirty = 0
			for y = by, by + bh - 1 do
				for x = bx, bx + bw - 1 do
					local i = y * w + x
					if buffer.readu8(self.inside, i) == 1 and not cellMatches(self, metric or "clean", i) then
						dirty += 1
					end
				end
			end
			if dirty >= minDirty then
				table.insert(found, { dirty = dirty, uv = Vector2.new((bx + bw / 2) / w, (by + bh / 2) / h) })
			end
		end
	end
	table.sort(found, function(a, b) return a.dirty > b.dirty end)
	local spots = {}
	for k = 1, math.min(max, #found) do
		spots[k] = found[k].uv
	end
	return spots
end

-- Cells changed since the last call as an inclusive rect (x0, y0, x1, y1), or nil.
function CarpetSim.takeDirtyRect(self: CarpetSim): (number?, number?, number?, number?)
	if self.dx1 < self.dx0 then return nil end
	local x0, y0, x1, y1 = self.dx0, self.dy0, self.dx1, self.dy1
	self.dx0, self.dy0, self.dx1, self.dy1 = math.huge, math.huge, -1, -1
	return x0, y0, x1, y1
end

return CarpetSim
