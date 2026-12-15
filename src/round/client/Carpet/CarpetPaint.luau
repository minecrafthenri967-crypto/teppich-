--!strict
--!native
-- CarpetPaint: draws the CarpetSim into one EditableImage, per pixel, with the cell values bilinearly
-- blended (no tiles, no circles): clean/dirt textures by dirt, wet darkens and glints on the bright fibres and lumps, foam texture tinted
-- by its grime, floor-machine swirl rings in the foam; a thin dirt film lets the pattern show, crust lumps cover it.
-- flush() redraws only what changed, budgeted per frame; flush(true) draws everything now (after new/reset).
-- attach(mesh) also feeds the 3D crust (CarpetMesh:setCrust / crustChanged).
-- Fallback (no EditableImage, or Global.debugForceFlatCarpet): one GUI tile per 4x4 cells on the flat carpet.
local AssetService = game:GetService("AssetService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Global = require(Shared.Config.Global)
local CarpetSim = require(Shared.CarpetSim)

local CarpetPaint = {}
CarpetPaint.__index = CarpetPaint

local CFG = Global.carpet
local BACKING = { 74, 62, 52 } -- underside and pile edge (CarpetMesh samples the 8x8 corner block)
local BACKING_BLOCK = 8
local FOAM_GRIMY = { 90, 61, 36 } -- foam tint when it holds only grime (brown-grey)
local GRIME_TINT = 2.2 -- a third of grime in the foam already looks fully dirty
local WORKED_THIN = 0.6 -- where the machine passed, the foam is spread this much thinner: the pattern shows through
local TILE_CELLS = 4

type Mesh = {
	setTexture: (any, EditableImage) -> (),
	surface: (any) -> Frame,
	setCrust: (any, CarpetSim.CarpetSim, buffer, number, number) -> (),
	crustChanged: (any, number, number, number, number) -> (),
}

export type CarpetPaint = typeof(setmetatable(
	{} :: {
		sim: CarpetSim.CarpetSim,
		w: number, -- image pixels
		h: number,
		sw: number, -- sim cells
		sh: number,
		scale: number, -- pixels per cell
		img: EditableImage?,
		clean: buffer,
		dirt: buffer,
		foam: buffer,
		swirlBuf: buffer, -- u8 per pixel, 0..255 ring strength
		workedBuf: buffer, -- u8 per pixel, 255 where the floor machine passed (thin swirled foam)
		crust: buffer, -- u8 per pixel, 0 flat dirt film .. 255 raised lump
		mesh: Mesh?,
		nearest: { number }, -- cell -> itself, or the nearest inside cell for cells outside the shape
		-- per-cell look values (A dirt mix, G clean multiplier, K dirt multiplier, FA foam opacity, FT foam grime share)
		cA: { number }, cK: { number }, cG: { number }, cFA: { number }, cFT: { number }, cW: { number },
		colCell: { number }, colFrac: { number }, rowCell: { number }, rowFrac: { number },
		spanX0: { number }, -- per pixel row (1-based): dirty pixel span waiting for a redraw
		spanX1: { number },
		cursor: number, -- next row the budgeted flush looks at
		fullPending: boolean, -- tile fallback: redraw all tiles
		lastSwirl: Vector2?,
		-- tile fallback
		tiles: { Frame }?,
	},
	CarpetPaint
))

-- Loads an owner-owned image and returns its RGBA pixels resampled to w x h.
local function loadPixels(id: string, w: number, h: number): buffer?
	local ok, source = pcall(function()
		return AssetService:CreateEditableImageAsync(Content.fromUri(id))
	end)
	if not ok or not source then
		warn("CarpetPaint: could not load", id, source)
		return nil
	end
	local done, pixels = pcall(function()
		if source.Size == Vector2.new(w, h) then
			return source:ReadPixelsBuffer(Vector2.zero, source.Size)
		end
		local sized = AssetService:CreateEditableImage({ Size = Vector2.new(w, h) })
		sized:DrawImageTransformed(Vector2.zero, Vector2.new(w / source.Size.X, h / source.Size.Y), 0, source, {
			CombineType = Enum.ImageCombineType.Overwrite,
			PivotPoint = Vector2.zero,
		})
		local out = sized:ReadPixelsBuffer(Vector2.zero, sized.Size)
		sized:Destroy()
		return out
	end)
	source:Destroy()
	if not done then
		warn("CarpetPaint: could not read", id, pixels)
		return nil
	end
	return pixels
end

local function smoothstep(e0: number, e1: number, x: number): number
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end

function CarpetPaint.new(sim: CarpetSim.CarpetSim, cleanImageId: string, dirtImageId: string, foamImageId: string): CarpetPaint
	local w, h = CFG.imageW, CFG.imageH
	local sw, sh = sim.w, sim.h
	local self = setmetatable({
		sim = sim,
		w = w, h = h, sw = sw, sh = sh,
		scale = w / sw,
		img = nil,
		clean = buffer.create(0), dirt = buffer.create(0), foam = buffer.create(0),
		swirlBuf = buffer.create(w * h),
		workedBuf = buffer.create(w * h),
		crust = buffer.create(0),
		mesh = nil,
		nearest = {},
		cA = table.create(sw * sh, 0), cK = table.create(sw * sh, 1), cG = table.create(sw * sh, 0),
		cFA = table.create(sw * sh, 0), cFT = table.create(sw * sh, 0), cW = table.create(sw * sh, 0),
		colCell = {}, colFrac = {}, rowCell = {}, rowFrac = {},
		spanX0 = table.create(h, 0), spanX1 = table.create(h, w - 1), cursor = 0, fullPending = true,
		lastSwirl = nil,
		tiles = nil,
	}, CarpetPaint)

	local clean = if Global.debugForceFlatCarpet then nil else loadPixels(cleanImageId, w, h)
	local dirt = clean and loadPixels(dirtImageId, w, h)
	local foam = dirt and loadPixels(foamImageId, w, h)
	local ok, img = false, nil :: EditableImage?
	if clean and dirt and foam then
		ok, img = pcall(function()
			return AssetService:CreateEditableImage({ Size = Vector2.new(w, h) })
		end)
	end
	if not ok or not img or not clean or not dirt or not foam then
		return self -- tile fallback, drawn once attach() gives it a surface
	end
	self.img, self.clean, self.dirt, self.foam = img, clean, dirt, foam

	-- bilinear lookup per pixel column/row: left/top cell and the blend toward the next one
	local s = self.scale
	for px = 0, w - 1 do
		local c = (px + 0.5) / s - 0.5
		local i = math.clamp(math.floor(c), 0, sw - 2)
		self.colCell[px + 1] = i
		self.colFrac[px + 1] = math.clamp(c - i, 0, 1)
	end
	for py = 0, h - 1 do
		local c = (py + 0.5) / s - 0.5
		local i = math.clamp(math.floor(c), 0, sh - 2)
		self.rowCell[py + 1] = i
		self.rowFrac[py + 1] = math.clamp(c - i, 0, 1)
	end

	-- outside cells borrow the look of the nearest inside cell, so the edge has no clean or dirty halo
	local nearest = self.nearest
	local insideCells = {}
	for i = 0, sw * sh - 1 do
		if sim:isInside(i) then
			nearest[i] = i
			table.insert(insideCells, i)
		end
	end
	local frontier = insideCells
	while #frontier > 0 do -- breadth-first over the 4 neighbours
		local nextFrontier = {}
		for _, i in frontier do
			local x, y = i % sw, i // sw
			for _, j in { if x > 0 then i - 1 else -1, if x < sw - 1 then i + 1 else -1, if y > 0 then i - sw else -1, if y < sh - 1 then i + sw else -1 } do
				if j >= 0 and nearest[j] == nil then
					nearest[j] = nearest[i]
					table.insert(nextFrontier, j)
				end
			end
		end
		frontier = nextFrontier
	end

	-- crust mask (0 flat film .. 1 raised lump) from the dirt texture: the lumps are yellow-brown or mossy,
	-- the film is grey. Score = yellowness (r + g) / 2 - b, box-blurred, mapped between its 55th and 88th
	-- percentile. Drives the dirt opacity, the mesh crust height and the hardness.
	local crust = buffer.create(w * h)
	local score = table.create(w * h, 0)
	for i = 0, w * h - 1 do
		local p = i * 4
		score[i + 1] = (buffer.readu8(dirt, p) + buffer.readu8(dirt, p + 1)) / 2 - buffer.readu8(dirt, p + 2)
	end
	local blurred = table.create(w * h, 0)
	local R = 2
	for y = 0, h - 1 do -- horizontal
		for x = 0, w - 1 do
			local sum = 0
			for k = math.max(0, x - R), math.min(w - 1, x + R) do sum += score[y * w + k + 1] end
			blurred[y * w + x + 1] = sum / (math.min(w - 1, x + R) - math.max(0, x - R) + 1)
		end
	end
	for x = 0, w - 1 do -- vertical
		for y = 0, h - 1 do
			local sum = 0
			for k = math.max(0, y - R), math.min(h - 1, y + R) do sum += blurred[k * w + x + 1] end
			score[y * w + x + 1] = sum / (math.min(h - 1, y + R) - math.max(0, y - R) + 1)
		end
	end
	local samples = {}
	for i = 1, w * h, 13 do table.insert(samples, score[i]) end
	table.sort(samples)
	local lo, hi = samples[math.floor(#samples * 0.55)], samples[math.floor(#samples * 0.88)]
	for i = 0, w * h - 1 do
		buffer.writeu8(crust, i, smoothstep(lo, hi, score[i + 1]) * 255 // 1)
	end
	self.crust = crust
	-- hardness = crust: raised lumps are hard (up to 0.9), the film keeps the sim's soft base (<= 0.2)
	for i = 0, sw * sh - 1 do
		local x0, y0 = (i % sw) * s, (i // sw) * s
		local sum = 0
		for y = y0, y0 + s - 1 do
			for x = x0, x0 + s - 1 do
				sum += buffer.readu8(crust, y * w + x)
			end
		end
		local _, current = sim:cell(i)
		sim:setHardness(i, math.max(math.min(current, 0.2), 0.9 * sum / (s * s * 255)))
	end
	return self
end

function CarpetPaint.image(self: CarpetPaint): EditableImage?
	return self.img
end

-- Puts the paint on the carpet: the EditableImage as the mesh texture plus the 3D crust, or GUI tiles in
-- the fallback. Afterwards flush() also tells the mesh which cells changed (crust height follows the dirt).
function CarpetPaint.attach(self: CarpetPaint, mesh: Mesh)
	if self.img then
		mesh:setTexture(self.img)
		mesh:setCrust(self.sim, self.crust, self.w, self.h)
		self.mesh = mesh
		return
	end
	local surface = mesh:surface()
	local cols, rows = self.sw // TILE_CELLS, self.sh // TILE_CELLS
	local tiles = {}
	for ty = 0, rows - 1 do
		for tx = 0, cols - 1 do
			local tile = Instance.new("Frame")
			tile.BorderSizePixel = 0
			tile.Position = UDim2.fromScale(tx / cols, ty / rows)
			tile.Size = UDim2.fromScale(1 / cols, 1 / rows)
			tile.Parent = surface
			tiles[ty * cols + tx + 1] = tile
		end
	end
	self.tiles = tiles
	self:_pending(0, 0, self.w - 1, self.h - 1)
	self.fullPending = true
	self:flush()
end

-- marks pixels for a redraw (inclusive, clamped by the callers)
function CarpetPaint._pending(self: CarpetPaint, x0: number, y0: number, x1: number, y1: number)
	local spanX0, spanX1 = self.spanX0, self.spanX1
	for y = y0 + 1, y1 + 1 do
		if x0 < spanX0[y] then spanX0[y] = x0 end
		if x1 > spanX1[y] then spanX1[y] = x1 end
	end
end

-- Floor-machine rings: concentric circles stamped at (u, v), a new stamp after moving ~0.6 radius.
function CarpetPaint.swirl(self: CarpetPaint, u: number, v: number, radiusCells: number)
	if not self.img then return end
	local last = self.lastSwirl
	if last and ((last.X - u) * self.sw) ^ 2 + ((last.Y - v) * self.sh) ^ 2 < (0.6 * radiusCells) ^ 2 then return end
	self.lastSwirl = Vector2.new(u, v)
	local w, h = self.w, self.h
	local radius = radiusCells * self.scale
	local spacing = math.max(4, radius / 4)
	local cx, cy = u * w, v * h
	local x0, x1 = math.max(0, math.floor(cx - radius)), math.min(w - 1, math.ceil(cx + radius))
	local y0, y1 = math.max(0, math.floor(cy - radius)), math.min(h - 1, math.ceil(cy + radius))
	if x0 > x1 or y0 > y1 then return end
	-- ring strength and stamp cover by distance, in quarter pixels
	local ringLut, coverLut = {}, {}
	for k = 0, math.ceil(radius * 4) do
		local d = k / 4
		ringLut[k + 1] = (0.5 + 0.5 * math.cos(2 * math.pi * d / spacing)) ^ 4 * 255
		coverLut[k + 1] = smoothstep(radius, radius * 0.8, d) -- the newest stamp lies on top, soft rim
	end
	local r2 = radius * radius
	local swirlBuf, workedBuf = self.swirlBuf, self.workedBuf
	for y = y0, y1 do
		local dy = y + 0.5 - cy
		for x = x0, x1 do
			local dx = x + 0.5 - cx
			local d2 = dx * dx + dy * dy
			if d2 < r2 then
				local k = math.sqrt(d2) * 4 // 1 + 1
				local old = buffer.readu8(swirlBuf, y * w + x)
				buffer.writeu8(swirlBuf, y * w + x, (old + (ringLut[k] - old) * coverLut[k] + 0.5) // 1)
				buffer.writeu8(workedBuf, y * w + x, math.max(buffer.readu8(workedBuf, y * w + x), coverLut[k] * 255 // 1))
			end
		end
	end
	self:_pending(x0, y0, x1, y1)
end

-- Redraws what changed (sim cells, swirl). At most Global.carpet.paintBudget pixels per call, rows
-- round-robin so a big machine never stalls a frame; flush(true) draws everything now.
function CarpetPaint.flush(self: CarpetPaint, everything: boolean?)
	local sim = self.sim
	local cx0, cy0, cx1, cy1 = sim:takeDirtyRect()
	if self.tiles then
		if cx0 then self:_flushTiles(cx0 :: number, cy0 :: number, cx1 :: number, cy1 :: number) end
		if self.fullPending then
			self.fullPending = false
			self:_flushTiles(0, 0, self.sw - 1, self.sh - 1)
		end
		return
	end
	if not self.img then return end
	local w, h, s = self.w, self.h, self.scale
	if cx0 and self.mesh then
		self.mesh:crustChanged(cx0 :: number, cy0 :: number, cx1 :: number, cy1 :: number)
	end
	if cx0 then
		-- a cell reaches the pixels up to 1.5 cells around its centre (bilinear)
		self:_pending(
			math.max(0, ((cx0 :: number) - 1) * s), math.max(0, ((cy0 :: number) - 1) * s),
			math.min(w - 1, ((cx1 :: number) + 2) * s - 1), math.min(h - 1, ((cy1 :: number) + 2) * s - 1)
		)
	end
	local budget = if everything then math.huge else Global.carpet.paintBudget
	local spanX0, spanX1 = self.spanX0, self.spanX1
	local spent, scanned, y = 0, 0, self.cursor
	while scanned < h and spent < budget do
		if spanX1[y + 1] >= spanX0[y + 1] then
			-- a band of dirty rows below y, as tall as the budget allows (at least one row)
			local x0, x1 = spanX0[y + 1], spanX1[y + 1]
			local b = y
			spanX0[y + 1], spanX1[y + 1] = math.huge, -1
			while b + 1 < h and spanX1[b + 2] >= spanX0[b + 2] do
				local nx0, nx1 = math.min(x0, spanX0[b + 2]), math.max(x1, spanX1[b + 2])
				if spent + (b + 2 - y) * (nx1 - nx0 + 1) > budget then break end
				x0, x1, b = nx0, nx1, b + 1
				spanX0[b + 1], spanX1[b + 1] = math.huge, -1
			end
			self:_render(x0, y, x1, b)
			spent += (b - y + 1) * (x1 - x0 + 1)
			scanned += b - y + 1
			y = b + 1
		else
			scanned += 1
			y += 1
		end
		if y >= h then y = 0 end
	end
	self.cursor = y
end

-- Draws the pixel rect (inclusive) from the current sim values.
function CarpetPaint._render(self: CarpetPaint, px0: number, py0: number, px1: number, py1: number)
	local img = self.img :: EditableImage
	local sim, w, sw = self.sim, self.w, self.sw
	-- 1) look values for the cells these pixels blend, wetness folded in:
	--    A dirt mix, CK clean multiplier, DK dirt multiplier, FA foam opacity, FT grime share of the foam
	local colCell, colFrac, rowCell, rowFrac = self.colCell, self.colFrac, self.rowCell, self.rowFrac
	local kx0, kx1 = colCell[px0 + 1], colCell[px1 + 1] + 1
	local ky0, ky1 = rowCell[py0 + 1], rowCell[py1 + 1] + 1
	local nearest = self.nearest
	local cA, cK, cG, cFA, cFT, cW = self.cA, self.cK, self.cG, self.cFA, self.cFT, self.cW
	for y = ky0, ky1 do
		for x = kx0, kx1 do
			local i = y * sw + x
			local dirt, hard, wet, foam, grime = sim:cell(nearest[i])
			local d = math.clamp(dirt, 0, 1)
			local loose = buffer.readf32(sim.crust, nearest[i] * 4)
			cA[i + 1] = d * (0.7 + 0.3 * loose)
			cG[i + 1] = 1 - 0.3 * wet -- wet carpet is darker
			cK[i + 1] = 0.48 * (1 - 0.45 * wet) * (1 - 0.2 * hard) -- wet and crusty dirt even more (the glint is added per pixel)
			cW[i + 1] = wet
			cFA[i + 1] = math.min(foam, 1)
			cFT[i + 1] = if foam + grime > 0 then grime / (foam + grime) else 0
		end
	end

	-- 2) pixels: per pixel row the cell values are blended vertically once, then horizontally per pixel
	local rw, rh = px1 - px0 + 1, py1 - py0 + 1
	local out = buffer.create(rw * rh * 4)
	local clean, dirtTex, foamTex, swirlBuf, crust, workedBuf = self.clean, self.dirt, self.foam, self.swirlBuf, self.crust, self.workedBuf
	local gr, gg, gb = FOAM_GRIMY[1] / 255, FOAM_GRIMY[2] / 255, FOAM_GRIMY[3] / 255
	local vA, vCK, vDK, vFA, vFT, vW = {}, {}, {}, {}, {}, {}
	local o = 0
	for py = py0, py1 do
		local fy = rowFrac[py + 1]
		local top = rowCell[py + 1] * sw + 1 -- 1-based index of the upper-left cell's row
		for x = kx0, kx1 do
			local i0 = top + x
			local i1 = i0 + sw
			vA[x] = cA[i0] + (cA[i1] - cA[i0]) * fy
			vCK[x] = cG[i0] + (cG[i1] - cG[i0]) * fy
			vDK[x] = cK[i0] + (cK[i1] - cK[i0]) * fy
			vFA[x] = cFA[i0] + (cFA[i1] - cFA[i0]) * fy
			vFT[x] = cFT[i0] + (cFT[i1] - cFT[i0]) * fy
			vW[x] = cW[i0] + (cW[i1] - cW[i0]) * fy
		end
		local p = (py * w + px0) * 4
		local q = py * w + px0
		for px = px0, px1 do
			local fx = colFrac[px + 1]
			local x = colCell[px + 1]
			local x1 = x + 1
			-- dirt opacity: a thin film lets the pattern show through, thick lumps cover it
			local mixD = (vA[x] + (vA[x1] - vA[x]) * fx) * (0.96 + 0.04 * buffer.readu8(crust, q) / 255)
			local ck = vCK[x] + (vCK[x1] - vCK[x]) * fx
			local ring = buffer.readu8(swirlBuf, q) / 255
			local dk = (vDK[x] + (vDK[x1] - vDK[x]) * fx) * (1 - 0.12 * ring)
			local cr, cg, cb = buffer.readu8(clean, p) * ck, buffer.readu8(clean, p + 1) * ck, buffer.readu8(clean, p + 2) * ck
			local r = cr + (buffer.readu8(dirtTex, p) * dk - cr) * mixD
			local g = cg + (buffer.readu8(dirtTex, p + 1) * dk - cg) * mixD
			local b = cb + (buffer.readu8(dirtTex, p + 2) * dk - cb) * mixD
			local wet = vW[x] + (vW[x1] - vW[x]) * fx
			if wet > 0.01 then
				-- wet glint: the bright fibres and the tops of the lumps catch the light
				local cl = buffer.readu8(clean, p) + buffer.readu8(clean, p + 1) + buffer.readu8(clean, p + 2)
				local dl = buffer.readu8(dirtTex, p) + buffer.readu8(dirtTex, p + 1) + buffer.readu8(dirtTex, p + 2)
				local lum = (cl + (dl - cl) * mixD) / 3
				local glint = wet * (3 + 0.12 * math.max(0, lum - 110))
				r += glint
				g += glint
				b += glint * 1.08
			end
			local worked = buffer.readu8(workedBuf, q) / 255
			local foamA = vFA[x] + (vFA[x1] - vFA[x]) * fx
			if foamA > 0.002 then
				local grain = buffer.readu8(foamTex, p + 3) / 255
				local streak = 0.66 + 0.22 * grain + 0.12 * ring
				local alpha = foamA * (0.85 + (streak - 0.85) * worked)
				local grimy = math.min(1, GRIME_TINT * (vFT[x] + (vFT[x1] - vFT[x]) * fx))
				local shade = 0.94 + 0.06 * ring
				local milk = worked * (0.84 + 0.08 * grain + 0.08 * ring)
				local soapR, soapG, soapB = 42 + 203 * milk, 212 + 34 * milk, 24 + 214 * milk
				r += ((soapR + (gr * 255 - soapR) * grimy * 0.26) * shade - r) * alpha
				g += ((soapG + (gg * 255 - soapG) * grimy * 0.26) * shade - g) * alpha
				b += ((soapB + (gb * 255 - soapB) * grimy * 0.26) * shade - b) * alpha
			end
			buffer.writeu32(out, o, math.min(r // 1, 255) + math.min(g // 1, 255) * 256 + math.min(b // 1, 255) * 65536 + 4278190080)
			o += 4
			p += 4
			q += 1
		end
	end
	-- underside / pile-edge colour block in the corner (always outside the shape)
	if px0 < BACKING_BLOCK and py0 < BACKING_BLOCK then
		local backing = BACKING[1] + BACKING[2] * 256 + BACKING[3] * 65536 + 4278190080
		for py = py0, math.min(py1, BACKING_BLOCK - 1) do
			for px = px0, math.min(px1, BACKING_BLOCK - 1) do
				buffer.writeu32(out, ((py - py0) * rw + px - px0) * 4, backing)
			end
		end
	end
	img:WritePixelsBuffer(Vector2.new(px0, py0), Vector2.new(rw, rh), out)
end

-- fallback: tile colour from the averages of its 4x4 cells
function CarpetPaint._flushTiles(self: CarpetPaint, x0: number, y0: number, x1: number, y1: number)
	local tiles = self.tiles
	if not tiles then return end
	local sim, sw = self.sim, self.sw
	local cols = sw // TILE_CELLS
	for ty = y0 // TILE_CELLS, math.min(y1 // TILE_CELLS, self.sh // TILE_CELLS - 1) do
		for tx = x0 // TILE_CELLS, math.min(x1 // TILE_CELLS, cols - 1) do
			local dirt, wet, foam, grime, n = 0, 0, 0, 0, 0
			for y = ty * TILE_CELLS, ty * TILE_CELLS + TILE_CELLS - 1 do
				for x = tx * TILE_CELLS, tx * TILE_CELLS + TILE_CELLS - 1 do
					local i = y * sw + x
					if sim:isInside(i) then
						local d, _, wt, f, g = sim:cell(i)
						dirt += d
						wet += wt
						foam += f
						grime += g
						n += 1
					end
				end
			end
			local tile = tiles[ty * cols + tx + 1]
			if n == 0 then
				tile.BackgroundTransparency = 1
			else
				dirt, wet, foam, grime = dirt / n, wet / n, foam / n, grime / n
				local dirtLook = smoothstep(0, 1, dirt)
				local foamLook = math.min(foam, 1)
				local k = 1 - 0.35 * wet
				local dirtColor = Color3.fromRGB(79 * k, 51 * k, 30 * k)
				local share = if foam + grime > 0 then grime / (foam + grime) else 0
				local foamColor = Color3.fromRGB(42, 212, 24):Lerp(Color3.fromRGB(FOAM_GRIMY[1], FOAM_GRIMY[2], FOAM_GRIMY[3]), share)
				tile.BackgroundColor3 = dirtColor:Lerp(foamColor, foamLook)
				tile.BackgroundTransparency = 1 - math.max(dirtLook, foamLook)
			end
		end
	end
end

-- After sim:reset(): clears the swirl rings and redraws everything.
function CarpetPaint.reset(self: CarpetPaint)
	buffer.fill(self.swirlBuf, 0, 0)
	buffer.fill(self.workedBuf, 0, 0)
	self.lastSwirl = nil
	self:_pending(0, 0, self.w - 1, self.h - 1)
	self.fullPending = true
end

function CarpetPaint.destroy(self: CarpetPaint)
	if self.img then
		self.img:Destroy()
		self.img = nil
	end
	if self.tiles then
		for _, tile in self.tiles do tile:Destroy() end
		self.tiles = nil
	end
end

return CarpetPaint
