--!strict
-- CarpetMesh: the carpet as a bendable EditableMesh slab (top, underside, pile edge) over the station's
-- `Carpet` anchor. Rolls up on a real spiral, dents under the machine, ripples where water hits, and
-- carries the dirt as a real 3D crust (top raised by crustMax * crust * smoothstep(dirt), see setCrust).
-- Fallback (no EditableMesh, or Global.debugForceFlatCarpet): the anchor part itself is the surface,
-- textured through a SurfaceGui; setRoll clips it, dent and ripple do nothing.
-- Local space: x along the carpet width (u), z along its depth (v), y = 0 on the floor.
local AssetService = game:GetService("AssetService")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Global = require(Shared.Config.Global)
local CarpetShape = require(Shared.CarpetShape)
local CarpetSim = require(Shared.CarpetSim)

local CarpetMesh = {}
CarpetMesh.__index = CarpetMesh

local CFG = Global.carpet
local WIDTH, DEPTH, THICK = CFG.width, CFG.depth, CFG.thickness
local CORE = 0.15 -- radius of the innermost turn of the roll (studs)
local RIPPLE_SECONDS = 0.4
local RIPPLE_HEIGHT = 0.05
local RIPPLE_REACH = 2.5 -- studs; the wave is cut off softly beyond this
local MAX_RIPPLES = 4
-- underside and pile edge sample this texel block; CarpetPaint fills it with the backing colour
local BACKING_UV = Vector2.new(4 / CFG.imageW, 4 / CFG.imageH)
local FALLBACK_COLOR = Color3.fromRGB(74, 62, 52)

type Ripple = { x: number, z: number, age: number }

export type CarpetMesh = typeof(setmetatable(
	{} :: {
		anchor: BasePart,
		seed: number,
		origin: CFrame, -- local space -> world (anchor, moved down to the floor)
		-- mesh mode
		mesh: EditableMesh?,
		meshPart: MeshPart?,
		ids: { number }, -- vertex ids: top layer (vx/vz/vs order), then bottom layer (bx/bz/bs order)
		vx: { number },
		vz: { number },
		vs: { number }, -- distance from the v = 0 edge (studs), the roll parameter
		vu: { number }, -- texture u, v per vertex
		vv: { number },
		gridVertex: { [number]: number }, -- mesh-grid index (r * cols + c) -> vertex index
		crustOf: { number }, -- 0..1 crust mask per vertex
		lift: { number }, -- current crust height per vertex (studs)
		sim: CarpetSim.CarpetSim?,
		gc0: number, gr0: number, gc1: number, gr1: number, -- mesh-grid rect waiting for a partial vertex pass
		count: number, -- top vertices
		bx: { number }, -- bottom vertices (coarse underside + pile-edge foot)
		bz: { number },
		bs: { number },
		bottomCount: number,
		positions: { Vector3 },
		connection: RBXScriptConnection?,
		-- fallback mode
		gui: SurfaceGui?,
		clip: Frame?,
		base: ImageLabel?,
		-- shared state
		roll: number,
		dentU: number?, dentV: number?, dentRadius: number, dentDepth: number,
		ripples: { Ripple },
		dirty: boolean, -- full vertex pass (roll)
	},
	CarpetMesh
))

-- moves a point outside the shape onto its edge (signed-distance Newton steps)
local function projectToEdge(u: number, v: number, seed: number): (number, number)
	local e = 0.01
	for _ = 1, 4 do
		local d = CarpetShape.distance(u, v, seed)
		if math.abs(d) < 1e-3 then break end
		local gx = (CarpetShape.distance(u + e / WIDTH, v, seed) - d) / e
		local gz = (CarpetShape.distance(u, v + e / DEPTH, seed) - d) / e
		local g2 = gx * gx + gz * gz
		if g2 < 1e-9 then break end
		u -= d * gx / g2 / WIDTH
		v -= d * gz / g2 / DEPTH
	end
	return math.clamp(u, 0, 1), math.clamp(v, 0, 1)
end

local function build(self: CarpetMesh): boolean
	local cols, rows = CFG.meshCols, CFG.meshRows
	local seed = self.seed
	local inside: { [number]: boolean } = {}
	for r = 0, rows - 1 do
		for c = 0, cols - 1 do
			inside[r * cols + c] = CarpetShape.inside(c / (cols - 1), r / (rows - 1), seed)
		end
	end
	-- a quad is kept when any corner is inside; its outside corners move onto the edge
	local quads: { number } = {}
	local used: { [number]: boolean } = {}
	for r = 0, rows - 2 do
		for c = 0, cols - 2 do
			local a = r * cols + c
			if inside[a] or inside[a + 1] or inside[a + cols] or inside[a + cols + 1] then
				table.insert(quads, a)
				used[a], used[a + 1], used[a + cols], used[a + cols + 1] = true, true, true, true
			end
		end
	end

	local ok, mesh = pcall(function() return AssetService:CreateEditableMesh() end)
	if not ok or not mesh then
		warn("CarpetMesh: EditableMesh unavailable, using the flat fallback:", mesh)
		return false
	end
	local built, err = pcall(function()
		-- top: the fine grid (crust needs the resolution); underside: every 2nd grid line (hidden on the
		-- floor, seen only on the roll), which keeps the mesh under EditableMesh's 20k triangle limit
		local vx, vz, vs = self.vx, self.vz, self.vs
		local bx, bz, bs = self.bx, self.bz, self.bs
		local tops, bottoms = {}, {}
		local function edgeUV(g: number): (number, number)
			local u, v = (g % cols) / (cols - 1), (g // cols) / (rows - 1)
			if not inside[g] then u, v = projectToEdge(u, v, seed) end
			return u, v
		end
		local function addBottom(u: number, v: number): number
			local x, z = (u - 0.5) * WIDTH, (v - 0.5) * DEPTH
			local id = mesh:AddVertex(Vector3.new(x, 0, z))
			table.insert(bx, x)
			table.insert(bz, z)
			table.insert(bs, v * DEPTH)
			table.insert(bottoms, id)
			return id
		end
		local topOf: { [number]: number } = {}
		local uvOf: { [number]: number } = {}
		local pos: { [number]: Vector3 } = {} -- grid index -> flat top position
		for g = 0, cols * rows - 1 do
			if used[g] then
				local u, v = edgeUV(g)
				local x, z = (u - 0.5) * WIDTH, (v - 0.5) * DEPTH
				topOf[g] = mesh:AddVertex(Vector3.new(x, THICK, z))
				uvOf[g] = mesh:AddUV(Vector2.new(u, v))
				pos[g] = Vector3.new(x, THICK, z)
				table.insert(vx, x)
				table.insert(vz, z)
				table.insert(vs, v * DEPTH)
				table.insert(self.vu, u)
				table.insert(self.vv, v)
				self.gridVertex[g] = #vx
				table.insert(tops, topOf[g])
			end
		end
		local backing = mesh:AddUV(BACKING_UV)
		-- edges used by one top triangle are the outline; value = the triangle's third corner
		local edges: { [number]: { number } } = {}
		local function addEdge(a: number, b: number, third: number)
			local key = math.min(a, b) * 65536 + math.max(a, b)
			if edges[key] then
				edges[key] = nil :: any -- shared by two triangles: inner edge
			else
				edges[key] = { a, b, third }
			end
		end
		local function triangle(a: number, b: number, c: number)
			-- counter-clockwise seen from above: (b - a) x (c - a) points up
			local top = mesh:AddTriangle(topOf[a], topOf[b], topOf[c])
			mesh:SetFaceUVs(top, { uvOf[a], uvOf[b], uvOf[c] })
			addEdge(a, b, c)
			addEdge(b, c, a)
			addEdge(c, a, b)
		end
		for _, a in quads do
			local b, c, d = a + cols, a + cols + 1, a + 1 -- (x-, z+), (x+, z+), (x+, z-)
			triangle(a, b, c)
			triangle(a, c, d)
		end
		-- underside: coarse quads (2 x 2 grid cells) covering every kept fine quad, facing down
		local coarseOf: { [number]: number } = {}
		local function coarse(g: number): number
			if not coarseOf[g] then
				local u, v = edgeUV(g)
				coarseOf[g] = addBottom(u, v)
			end
			return coarseOf[g]
		end
		for r = 0, rows - 2, 2 do
			for c = 0, cols - 2, 2 do
				local a = r * cols + c
				local kept = false
				for dr = 0, math.min(1, rows - 2 - r) do
					for dc = 0, math.min(1, cols - 2 - c) do
						local q = a + dr * cols + dc
						if inside[q] or inside[q + 1] or inside[q + cols] or inside[q + cols + 1] then kept = true end
					end
				end
				if kept then
					local c2, r2 = math.min(c + 2, cols - 1), math.min(r + 2, rows - 1)
					local va, vb = coarse(a), coarse(r2 * cols + c)
					local vc, vd = coarse(r2 * cols + c2), coarse(r * cols + c2)
					for _, tri in { { va, vc, vb }, { va, vd, vc } } do
						local face = mesh:AddTriangle(tri[1], tri[2], tri[3])
						mesh:SetFaceUVs(face, { backing, backing, backing })
					end
				end
			end
		end
		-- pile edge: a strip down from every outline edge, facing out, own normals for a crisp edge
		local skirtOf: { [number]: number } = {}
		for _, edge in edges do
			local a, b, third = edge[1], edge[2], edge[3]
			for _, g in { a, b } do
				if not skirtOf[g] then skirtOf[g] = addBottom(edgeUV(g)) end
			end
			local out = (pos[a] + pos[b]) / 2 - pos[third]
			local ta, tb, ba, bb = topOf[a], topOf[b], skirtOf[a], skirtOf[b]
			local pa, pb = pos[a], pos[b]
			local down = Vector3.new(0, -THICK, 0)
			if down:Cross(pb + down - pa):Dot(out) < 0 then -- front of (ta, ba, bb) must face out
				ta, tb, ba, bb = tb, ta, bb, ba
			end
			local normal = mesh:AddNormal()
			for _, tri in { { ta, ba, bb }, { ta, bb, tb } } do
				local face = mesh:AddTriangle(tri[1], tri[2], tri[3])
				mesh:SetFaceUVs(face, { backing, backing, backing })
				mesh:SetFaceNormals(face, { normal, normal, normal })
			end
		end
		mesh:RemoveUnused()
		self.count, self.bottomCount = #tops, #bottoms
		self.ids = table.move(bottoms, 1, #bottoms, #tops + 1, tops)
		self.positions = table.create(#self.ids, Vector3.zero)
		self.crustOf = table.create(self.count, 0)
		self.lift = table.create(self.count, 0)

		local part = AssetService:CreateMeshPartAsync(Content.fromObject(mesh), {
			CollisionFidelity = Enum.CollisionFidelity.Box,
		})
		part.Name = "CarpetSurface"
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = true
		part.Material = Enum.Material.Fabric
		part.Color = Color3.new(1, 1, 1)
		part.CFrame = self.origin
		part.Parent = self.anchor.Parent
		self.meshPart = part
	end)
	if not built then
		warn("CarpetMesh: building the mesh failed, using the flat fallback:", err)
		mesh:Destroy()
		return false
	end
	self.mesh = mesh
	return true
end

local function buildFallback(self: CarpetMesh)
	local anchor = self.anchor
	anchor.Transparency = 0
	anchor.Color = FALLBACK_COLOR
	local gui = Instance.new("SurfaceGui")
	gui.Name = "CarpetFallback"
	gui.Face = Enum.NormalId.Top -- GUI x runs along part +X (u), GUI y along part +Z (v)
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(CFG.imageW, CFG.imageH)
	gui.LightInfluence = 1
	gui.Active = false
	local clip = Instance.new("Frame")
	clip.Name = "Clip"
	clip.Size = UDim2.fromScale(1, 1)
	clip.BackgroundTransparency = 1
	clip.ClipsDescendants = true
	clip.Parent = gui
	local base = Instance.new("ImageLabel")
	base.Name = "Base"
	base.Size = UDim2.fromScale(1, 1)
	base.BackgroundTransparency = 1
	base.Image = Global.images.carpetClean
	base.Parent = clip
	gui.Parent = anchor
	self.gui, self.clip, self.base = gui, clip, base
end

function CarpetMesh.new(anchor: BasePart, seed: number): CarpetMesh
	local self = setmetatable({
		anchor = anchor,
		seed = seed,
		origin = anchor.CFrame * CFrame.new(0, -anchor.Size.Y / 2, 0),
		ids = {},
		vx = {},
		vz = {},
		vs = {},
		vu = {},
		vv = {},
		gridVertex = {},
		crustOf = {},
		lift = {},
		sim = nil,
		gc0 = math.huge, gr0 = math.huge, gc1 = -1, gr1 = -1,
		count = 0,
		bx = {},
		bz = {},
		bs = {},
		bottomCount = 0,
		positions = {},
		roll = 1,
		dentU = nil, dentV = nil, dentRadius = 0, dentDepth = 0,
		ripples = {},
		dirty = false,
	}, CarpetMesh)
	if Global.debugForceFlatCarpet or not build(self) then
		buildFallback(self)
	else
		self.connection = RunService.Heartbeat:Connect(function(dt)
			self:_step(dt)
		end)
	end
	return self
end

function CarpetMesh.isFallback(self: CarpetMesh): boolean
	return self.mesh == nil
end

-- The part rays should hit: the MeshPart `CarpetSurface`, or the anchor in the fallback.
function CarpetMesh.part(self: CarpetMesh): BasePart
	return self.meshPart or self.anchor
end

function CarpetMesh.setTexture(self: CarpetMesh, image: EditableImage)
	if self.meshPart then
		self.meshPart.TextureContent = Content.fromObject(image)
	elseif self.base then
		self.base.ImageContent = Content.fromObject(image)
	end
end

-- A frame over the carpet top for GUI tiles (CarpetPaint without EditableImage). Switches to the flat fallback.
function CarpetMesh.surface(self: CarpetMesh): Frame
	if self.mesh then
		self:_dropMesh()
		buildFallback(self)
		self:setRoll(self.roll)
	end
	return self.base :: any
end

-- 0 = fully rolled up (at the v = 0 edge), 1 = flat.
function CarpetMesh.setRoll(self: CarpetMesh, fraction: number)
	local f = math.clamp(fraction, 0, 1)
	if self.clip and self.base then
		self.roll = f
		self.clip.Visible = f > 0
		if f > 0 then
			self.clip.Size = UDim2.fromScale(1, f)
			self.base.Size = UDim2.fromScale(1, 1 / f)
		end
		return
	end
	if f ~= self.roll then
		self.roll = f
		self.dirty = true
	end
end

-- marks the vertices whose grid position lies in the u/v box for the next (partial) vertex pass
function CarpetMesh._markUV(self: CarpetMesh, u0: number, v0: number, u1: number, v1: number)
	local cols, rows = CFG.meshCols, CFG.meshRows
	self.gc0 = math.min(self.gc0, math.max(0, math.floor(u0 * (cols - 1)) - 1))
	self.gr0 = math.min(self.gr0, math.max(0, math.floor(v0 * (rows - 1)) - 1))
	self.gc1 = math.max(self.gc1, math.min(cols - 1, math.ceil(u1 * (cols - 1)) + 1))
	self.gr1 = math.max(self.gr1, math.min(rows - 1, math.ceil(v1 * (rows - 1)) + 1))
end

-- Soft dip under the machine, set every frame; dent(nil) clears it.
function CarpetMesh.dent(self: CarpetMesh, u: number?, v: number?, radiusStuds: number?, depth: number?)
	if not self.mesh then return end
	local radius, d = radiusStuds or 1, depth or 0.04
	if u == self.dentU and v == self.dentV and (u == nil or (radius == self.dentRadius and d == self.dentDepth)) then return end
	if self.dentU and self.dentV then -- the old dip must flatten again
		local ru, rv = self.dentRadius / WIDTH, self.dentRadius / DEPTH
		self:_markUV(self.dentU - ru, self.dentV - rv, self.dentU + ru, self.dentV + rv)
	end
	if u == nil or v == nil then
		self.dentU, self.dentV = nil, nil
		return
	end
	self.dentU, self.dentV, self.dentRadius, self.dentDepth = u, v, radius, d
	self:_markUV(u - radius / WIDTH, v - radius / DEPTH, u + radius / WIDTH, v + radius / DEPTH)
end

-- Short damped wave around (u, v), gone after 0.4 s.
function CarpetMesh.ripple(self: CarpetMesh, u: number, v: number)
	if not self.mesh then return end
	if #self.ripples >= MAX_RIPPLES then
		local old = table.remove(self.ripples, 1) :: Ripple
		self:_markRipple(old)
	end
	table.insert(self.ripples, { x = (u - 0.5) * WIDTH, z = (v - 0.5) * DEPTH, age = 0 })
end

function CarpetMesh._markRipple(self: CarpetMesh, ripple: Ripple)
	local u, v = ripple.x / WIDTH + 0.5, ripple.z / DEPTH + 0.5
	self:_markUV(u - RIPPLE_REACH / WIDTH, v - RIPPLE_REACH / DEPTH, u + RIPPLE_REACH / WIDTH, v + RIPPLE_REACH / DEPTH)
end

-- 3D dirt crust: the top surface stands up by crustMax * crust(u, v) * smoothstep(dirt).
-- crust: u8 per pixel (w x h) from CarpetPaint, 0 flat film .. 255 raised lump.
function CarpetMesh.setCrust(self: CarpetMesh, sim: CarpetSim.CarpetSim, crust: buffer, w: number, h: number)
	if not self.mesh then return end
	self.sim = sim
	local crustOf = self.crustOf
	for k = 1, self.count do
		local px = math.clamp(math.floor(self.vu[k] * w), 0, w - 1)
		local py = math.clamp(math.floor(self.vv[k] * h), 0, h - 1)
		crustOf[k] = buffer.readu8(crust, py * w + px) / 255
	end
	self:crustChanged(0, 0, sim.w - 1, sim.h - 1)
end

-- Sim cells (inclusive rect) whose dirt changed: their crust sinks or rises on the next vertex pass.
function CarpetMesh.crustChanged(self: CarpetMesh, x0: number, y0: number, x1: number, y1: number)
	local sim = self.sim
	if not sim or not self.mesh then return end
	-- a cell's value reaches 1.5 cells around its centre through the bilinear blend
	local u0, v0 = (x0 - 0.5) / sim.w, (y0 - 0.5) / sim.h
	local u1, v1 = (x1 + 1.5) / sim.w, (y1 + 1.5) / sim.h
	local cols, rows = CFG.meshCols, CFG.meshRows
	local c0, c1 = math.max(0, math.floor(u0 * (cols - 1)) - 1), math.min(cols - 1, math.ceil(u1 * (cols - 1)) + 1) -- +-1: edge vertices were moved onto the outline
	local r0, r1 = math.max(0, math.floor(v0 * (rows - 1)) - 1), math.min(rows - 1, math.ceil(v1 * (rows - 1)) + 1)
	local sw, sh, dirt = sim.w, sim.h, sim.crust
	local crustMax = CFG.crustMax
	local gridVertex, crustOf, lift, vu, vv = self.gridVertex, self.crustOf, self.lift, self.vu, self.vv
	for r = r0, r1 do
		for c = c0, c1 do
			local k = gridVertex[r * cols + c]
			if k then
				-- bilinear dirt at the vertex
				local cx = math.clamp(vu[k] * sw - 0.5, 0, sw - 1.001)
				local cy = math.clamp(vv[k] * sh - 0.5, 0, sh - 1.001)
				local ix, iy = cx // 1, cy // 1
				local fx, fy = cx - ix, cy - iy
				local i = iy * sw + ix
				local d00, d10 = buffer.readf32(dirt, i * 4), buffer.readf32(dirt, (i + 1) * 4)
				local d01, d11 = buffer.readf32(dirt, (i + sw) * 4), buffer.readf32(dirt, (i + sw + 1) * 4)
				local d = math.clamp((d00 + (d10 - d00) * fx) * (1 - fy) + (d01 + (d11 - d01) * fx) * fy, 0, 1)
				local crustLeft = d
				-- Direct height loss makes erosion visible from the first moment of contact.
				lift[k] = crustMax * crustOf[k] * crustLeft
			end
		end
	end
	self.gc0, self.gr0 = math.min(self.gc0, c0), math.min(self.gr0, r0)
	self.gc1, self.gr1 = math.max(self.gc1, c1), math.max(self.gr1, r1)
end

-- Carpet u, v under a world position (flat carpet), or nil when it is off the carpet's shape.
function CarpetMesh.uvAt(self: CarpetMesh, worldPos: Vector3): Vector2?
	local p = self.origin:PointToObjectSpace(worldPos)
	local u, v = p.X / WIDTH + 0.5, p.Z / DEPTH + 0.5
	if u < 0 or u > 1 or v < 0 or v > 1 or not CarpetShape.inside(u, v, self.seed) then return nil end
	return Vector2.new(u, v)
end

-- World position of the flat top surface (without crust) at (u, v).
function CarpetMesh.worldAt(self: CarpetMesh, u: number, v: number): Vector3
	return self.origin:PointToWorldSpace(Vector3.new((u - 0.5) * WIDTH, THICK, (v - 0.5) * DEPTH))
end

-- Current crust height (studs above worldAt) at (u, v): the nearest top vertex, 0 in the fallback.
function CarpetMesh.liftAt(self: CarpetMesh, u: number, v: number): number
	local cols, rows = CFG.meshCols, CFG.meshRows
	local k = self.gridVertex[math.round(math.clamp(v, 0, 1) * (rows - 1)) * cols + math.round(math.clamp(u, 0, 1) * (cols - 1))]
	return if k then self.lift[k] or 0 else 0
end

function CarpetMesh._step(self: CarpetMesh, dt: number)
	local ripples = self.ripples
	for k = #ripples, 1, -1 do
		local ripple = ripples[k]
		ripple.age += dt
		self:_markRipple(ripple) -- moving, or one last pass to settle flat
		if ripple.age > RIPPLE_SECONDS then table.remove(ripples, k) end
	end
	if not self.mesh then return end
	if self.dirty or self.roll < 1 and self.gc1 >= self.gc0 then
		self:_apply() -- roll changed (or something moved while rolled): every vertex
	elseif self.gc1 >= self.gc0 then
		self:_applyRect(self.gc0, self.gr0, self.gc1, self.gr1)
	end
	self.dirty = false
	self.gc0, self.gr0, self.gc1, self.gr1 = math.huge, math.huge, -1, -1
end

-- height offsets of a flat top vertex: ripple wave (up/down) and dent dip
function CarpetMesh._flatOffsets(self: CarpetMesh, x: number, z: number): (number, number)
	local lift = 0
	for _, ripple in self.ripples do
		local dx, dz = x - ripple.x, z - ripple.z
		local d = math.sqrt(dx * dx + dz * dz)
		if d < RIPPLE_REACH then
			local t = ripple.age
			local fade = math.max(0, 1 - t / RIPPLE_SECONDS) * math.exp(-d * 0.8) * (1 - d / RIPPLE_REACH)
			lift += RIPPLE_HEIGHT * fade * math.sin(t * 40 - d * 6)
		end
	end
	local dip = 0
	local dentU, dentV = self.dentU, self.dentV
	if dentU and dentV then
		local dx, dz = x - (dentU - 0.5) * WIDTH, z - (dentV - 0.5) * DEPTH
		local d = math.sqrt(dx * dx + dz * dz)
		if d < self.dentRadius then
			local q = 1 - d / self.dentRadius
			dip = self.dentDepth * q * q * (3 - 2 * q)
		end
	end
	return lift, dip
end

-- Vertex pass over the mesh-grid rect only (flat carpet, top layer): crust, dent, ripple.
function CarpetMesh._applyRect(self: CarpetMesh, c0: number, r0: number, c1: number, r1: number)
	local mesh = self.mesh
	if not mesh then return end
	local cols = CFG.meshCols
	local gridVertex, ids, vx, vz, lift = self.gridVertex, self.ids, self.vx, self.vz, self.lift
	local setIds, setPositions = {}, {}
	for r = r0, r1 do
		for c = c0, c1 do
			local k = gridVertex[r * cols + c]
			if k then
				local x, z = vx[k], vz[k]
				local wave, dip = self:_flatOffsets(x, z)
				table.insert(setIds, ids[k])
				table.insert(setPositions, Vector3.new(x, THICK + lift[k] + wave - dip, z))
			end
		end
	end
	if #setIds > 0 then mesh:BatchSetValues(setIds, setPositions) end
end

-- position on the roll of a point `s` studs along the depth, `offset` studs in from the underside
local function onRoll(x: number, s: number, front: number, outer: number, offset: number): Vector3
	-- arc length e from the contact point; the radius shrinks THICK per turn
	local e = s - front
	local r = math.sqrt(math.max(CORE * CORE, outer * outer - THICK * e / math.pi))
	local angle = 2 * math.pi * (outer - r) / THICK
	return Vector3.new(x, outer - (r - offset) * math.cos(angle), front - DEPTH / 2 + (r - offset) * math.sin(angle))
end

-- One pass over every vertex (batched): roll, plus crust/dent/ripple on the flat part.
function CarpetMesh._apply(self: CarpetMesh)
	local mesh = self.mesh
	if not mesh then return end
	local n = self.count
	local positions, lift = self.positions, self.lift
	local front = self.roll * DEPTH
	local outer = math.sqrt(CORE * CORE + (DEPTH - front) * THICK / math.pi) -- spiral from CORE out, THICK per turn
	local vx, vz, vs = self.vx, self.vz, self.vs
	for k = 1, n do
		local x, s = vx[k], vs[k]
		if s <= front then
			local z = vz[k]
			local wave, dip = self:_flatOffsets(x, z)
			positions[k] = Vector3.new(x, THICK + lift[k] + wave - dip, z)
		else
			positions[k] = onRoll(x, s, front, outer, THICK) -- crust is pressed flat on the roll
		end
	end
	local bx, bz, bs = self.bx, self.bz, self.bs
	for k = 1, self.bottomCount do
		local x, s = bx[k], bs[k]
		positions[n + k] = if s <= front then Vector3.new(x, 0, bz[k]) else onRoll(x, s, front, outer, 0)
	end
	mesh:BatchSetValues(self.ids, positions)
end


function CarpetMesh._dropMesh(self: CarpetMesh)
	if self.connection then
		self.connection:Disconnect()
		self.connection = nil
	end
	if self.meshPart then
		self.meshPart:Destroy()
		self.meshPart = nil
	end
	if self.mesh then
		self.mesh:Destroy()
		self.mesh = nil
	end
end

function CarpetMesh.destroy(self: CarpetMesh)
	self:_dropMesh()
	if self.gui then
		self.gui:Destroy()
		self.gui = nil
		self.anchor.Transparency = 1
	end
end

return CarpetMesh
