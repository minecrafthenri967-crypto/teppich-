--!strict
-- CarpetView: the carpet at the station as a cartoon: a thick 3D rug, lumps of mud, puffs of foam and the foam wave.
-- Shows CarpetSim, never changes it. Works without EditableImage/EditableMesh: every lump is one small mesh that swells,
-- shrinks and wobbles on a spring, so each step of the cleaning is something you can see happen.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Tweens = game:GetService("TweenService")
local Shared = ReplicatedStorage.Shared
local Global = require(Shared.Config.Global)
local Catalog = require(Shared.Config.CarpetCatalog)
local CarpetSim = require(Shared.CarpetSim)
local CarpetShape = require(Shared.CarpetShape)
local Sfx = require(script.Parent.Parent.Wipe.Sfx)

local WIDTH, DEPTH = Global.carpet.width, Global.carpet.depth
local THICK = 0.28 -- of the rug models
local UIS = game:GetService("UserInputService")
-- Fewer, slightly wider patches on touch devices. The sim and the tool radius stay identical.
local GAP = if UIS.PreferredInput == Enum.PreferredInput.Touch then 0.74 else 0.58
local ROWS, COLUMNS = 24, 14 -- slices of the rug while it is rolled
local CLOTH = 0.15 -- how fast the roll gets thicker
local WAVE = 9 -- puffs in the foam wave
local PARK = CFrame.new(0, -500, 0)
local MUD, CLAY = Color3.fromRGB(82, 54, 41), Color3.fromRGB(137, 95, 63)
local SOAP = Color3.fromRGB(255, 158, 199) -- the pink of the bucket; the brush whips it up to white foam
local PUDDLE = Color3.fromRGB(118, 80, 47) -- mud after the water: warm chocolate, not black
local FOAM, GRIME = Color3.fromRGB(255, 255, 255), Color3.fromRGB(206, 178, 146)
local STIFF, DAMP = 210, 15 -- the spring: quick, with one visible bounce

local CarpetView = {}
CarpetView.__index = CarpetView
CarpetView.soap = nil :: Color3? -- the golden set has its own soap

-- mud and foam are springs: value moves towards target with velocity
type Lump = {
	u: number, v: number, x: number, y: number, -- sim cell in the middle
	place: CFrame, -- on the rug surface
	turn: number, size: number, edge: number, aspect: number, shade: Color3, thickness: number,
	soak: number, -- 0..1 how much of it stays as a puddle after the water
	mix: number,
	mud: MeshPart, foam: MeshPart?,
	mudValue: number, mudSpeed: number, mudTarget: number, tall: number,
	foamValue: number, foamSpeed: number, foamTarget: number,
	active: boolean,
	seen: { number }, -- dirt, wet, foam, grime and crust at the last look
}

export type CarpetView = typeof(setmetatable({} :: {
	origin: CFrame,
	sim: CarpetSim.CarpetSim,
	folder: Folder,
	rug: Model?,
	rugPart: MeshPart?,
	fullSize: Vector3,
	center: Vector3, -- of the rug mesh, relative to the origin
	rows: { { { part: Part, x: number } } }, -- the rug in slices while it is rolled: flat ones (several per row around holes) ...
	columns: { Part }, -- ... and the roll, one disc per column, as thick as the cloth that is wound up there
	cloth: { { number } }, -- column -> row -> studs of cloth from this row to the front edge
	lumps: { Lump },
	wavePuffs: { MeshPart },
	waveSize: number,
	reveal: number, -- 0..1 how far the rug is unrolled; mud only shows on the unrolled part
	shown: boolean,
	cleared: boolean,
}, CarpetView))

local function mesh(name: string, parent: Instance): MeshPart
	local source = ReplicatedStorage:WaitForChild("ToonModels"):WaitForChild(name) :: Model
	local part = (source.PrimaryPart :: MeshPart):Clone()
	part.TextureID = "" -- plain colour, tinted per lump
	if name == "MudBlob" then part.Material = Enum.Material.Ground end
	part.PivotOffset = CFrame.identity
	part.CastShadow = false
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.CFrame = PARK
	part.Parent = parent
	return part
end

function CarpetView.new(anchor: BasePart, variant: number?, sim: CarpetSim.CarpetSim): CarpetView
	local folder = Instance.new("Folder")
	folder.Name = "CarpetView"
	local origin = anchor.CFrame * CFrame.new(0, -anchor.Size.Y / 2, 0)

	local entry = variant and Catalog[variant]
	local rug: Model?, rugPart: MeshPart? = nil, nil
	if entry then
		local source = ReplicatedStorage:WaitForChild("RugModels"):FindFirstChild(entry.name)
		if source and source:IsA("Model") then
			rug = source:Clone()
			rugPart = (rug :: Model).PrimaryPart :: MeshPart;
			(rug :: Model):PivotTo(origin * CFrame.new(0, THICK / 2, 0));
			(rugPart :: MeshPart).CanQuery = false;
			(rug :: Model).Parent = folder
		end
	end

	local fullSize = if rugPart then rugPart.Size else Vector3.one
	local center = if rugPart then origin:PointToObjectSpace(rugPart.Position) else Vector3.zero
	local rows, columns, cloth = {}, {}, {}
	if entry then
		local deep, wide = fullSize.Z / ROWS, fullSize.X / COLUMNS
		local left, back = center.X - fullSize.X / 2 + WIDTH / 2, center.Z - fullSize.Z / 2 + DEPTH / 2 -- in the picture
		local function slice(name: string, size: Vector3, faces: { Enum.NormalId }, offsetU: number, offsetV: number): Part
			local part = Instance.new("Part")
			part.Name, part.Size, part.Material, part.CFrame = name, size, Enum.Material.SmoothPlastic, PARK
			part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
			for _, face in faces do
				local texture = Instance.new("Texture")
				texture.Texture, texture.Face = entry.texture, face
				texture.StudsPerTileU, texture.StudsPerTileV = WIDTH, DEPTH
				texture.OffsetStudsU, texture.OffsetStudsV = offsetU, offsetV
				texture.Parent = part
			end
			part.Parent = folder
			return part
		end
		-- every stretch of cloth in a row is one slice, so the flat part keeps the outline of the rug; the picture is black outside
		local fine = COLUMNS * 3
		local narrow = fullSize.X / fine
		for r = 1, ROWS do
			rows[r] = {}
			local from: number? = nil
			for k = 1, fine + 1 do
				local inside = k <= fine and CarpetShape.inside((left + (k - 0.5) * narrow) / WIDTH, (back + (r - 0.5) * deep) / DEPTH, sim.seed)
				if inside and not from then
					from = k
				elseif from and not inside then
					local x, width = left + (from - 1) * narrow, (k - from) * narrow
					local part = slice("RugRow", Vector3.new(width, 0.12, deep * 1.02), { Enum.NormalId.Top }, x, back + (r - 1) * deep)
					part.Color = Color3.fromRGB(255, 241, 208)
					table.insert(rows[r], { part = part, x = x + width / 2 - WIDTH / 2 })
					from = nil
				end
			end
		end
		for c = 1, COLUMNS do
			columns[c] = slice("RugRoll", Vector3.one * 0.1, { Enum.NormalId.Top, Enum.NormalId.Bottom, Enum.NormalId.Front, Enum.NormalId.Back }, left + (c - 1) * wide, 0)
			columns[c].Shape, columns[c].Color = Enum.PartType.Cylinder, Color3.fromRGB(255, 241, 208)
			local wound = table.create(ROWS + 1, 0)
			for r = ROWS, 1, -1 do
				local inside = CarpetShape.inside((left + (c - 0.5) * wide) / WIDTH, (back + (r - 0.5) * deep) / DEPTH, sim.seed)
				wound[r] = wound[r + 1] + (if inside then deep else 0)
			end
			cloth[c] = wound
		end
	end

	-- lumps on a jittered grid over the rug's shape
	local lumps: { Lump } = {}
	local random = Random.new(sim.seed)
	local across, along = math.floor(WIDTH / GAP), math.floor(DEPTH / GAP)
	for j = 0, along - 1 do
		for i = 0, across - 1 do
			local x = (i + 0.5 + (if j % 2 == 0 then 0.25 else -0.25)) / across * WIDTH + random:NextNumber(-0.17, 0.17)
			local z = (j + 0.5) / along * DEPTH + random:NextNumber(-0.16, 0.16)
			local u, v = x / WIDTH, z / DEPTH
			local edge = if entry then -CarpetShape.distance(u, v, sim.seed) else 0
			if u > 0 and u < 1 and v > 0 and v < 1 and edge > 0.13 then
				local patch = math.clamp(0.52 + math.noise(x * 0.46, z * 0.46, sim.seed % 997 + 0.5), 0, 1)
				local tint = math.clamp(0.22 + 0.52 * patch + random:NextNumber(-0.19, 0.19), 0, 1)
				table.insert(lumps, {
					u = u, v = v,
					x = math.clamp(math.floor(u * sim.w), 0, sim.w - 1), y = math.clamp(math.floor(v * sim.h), 0, sim.h - 1),
					place = origin * CFrame.new(x - WIDTH / 2, THICK - 0.02, z - DEPTH / 2),
					turn = random:NextNumber(0, math.pi * 2),
					-- The shared noise forms islands. Store the contour clearance in studs, including holes.
					edge = edge, size = GAP * (1.05 + patch * 1.04) * random:NextNumber(0.86, 1.18),
					aspect = random:NextNumber(0.58, 0.94), shade = MUD:Lerp(CLAY, tint),
					soak = math.clamp((patch - 0.42) / 0.16, 0, 1),
					thickness = 0.045 + 0.22 * patch ^ 2 * random:NextNumber(0.45, 1.5),
					mud = mesh("MudBlob", folder), foam = nil, mix = 0,
					mudValue = 0, mudSpeed = 0, mudTarget = 0, tall = 1,
					foamValue = 0, foamSpeed = 0, foamTarget = 0,
					active = false, seen = { -1, 0, 0, 0, 0 },
				})
			end
		end
	end

	local wavePuffs = {}
	for i = 1, WAVE do wavePuffs[i] = mesh("FoamPuff", folder) end

	folder.Parent = workspace
	local self: CarpetView = setmetatable({
		origin = origin, sim = sim, folder = folder, rug = rug, rugPart = rugPart,
		fullSize = fullSize, center = center, rows = rows, columns = columns, cloth = cloth, lumps = lumps, wavePuffs = wavePuffs, waveSize = 0, reveal = 0, shown = false, cleared = false,
	}, CarpetView)
	self:setRoll(0)
	self:show(false)
	return self
end

---------------------------------------------------------------------------------------------------- geometry

function CarpetView.worldAt(self: CarpetView, u: number, v: number): Vector3
	return self.origin:PointToWorldSpace(Vector3.new((u - 0.5) * WIDTH, THICK, (v - 0.5) * DEPTH))
end

-- u, v of a world point, or nil beside the rug's rectangle
function CarpetView.uvAt(self: CarpetView, p: Vector3): Vector2?
	local q = self.origin:PointToObjectSpace(p)
	local u, v = q.X / WIDTH + 0.5, q.Z / DEPTH + 0.5
	return if u >= 0 and u <= 1 and v >= 0 and v <= 1 then Vector2.new(u, v) else nil
end

---------------------------------------------------------------------------------------------------- the rug itself

-- Grandma's carpet carries its picture as a decal, the others in their surface
local function hide(part: MeshPart, hidden: boolean)
	part.LocalTransparencyModifier = if hidden then 1 else 0
	local picture = part:FindFirstChildOfClass("Decal")
	if picture then picture.LocalTransparencyModifier = part.LocalTransparencyModifier end
end

function CarpetView.show(self: CarpetView, on: boolean)
	self.shown = on
	if not on then
		if self.rugPart then hide(self.rugPart, true) end
		for _, row in self.rows do
			for _, one in row do one.part.CFrame = PARK end
		end
		for _, part in self.columns do part.CFrame = PARK end
		for _, lump in self.lumps do
			lump.mud.CFrame = PARK
			if lump.foam then lump.foam.CFrame = PARK end
			lump.active = false
			lump.seen[1] = -1
			lump.mudValue, lump.mudTarget, lump.mudSpeed = 0, 0, 0
			lump.foamValue, lump.foamTarget, lump.foamSpeed = 0, 0, 0
		end
		self:wave(Vector3.zero, Vector3.xAxis, 0, 0)
	end
end

-- 0 = a roll at the back edge, 1 = flat. The roll travels over the rug; every part of it is as thick as the rug is long
-- there, so a round carpet makes a spindle and only a rectangle a straight roll.
function CarpetView.setRoll(self: CarpetView, f: number)
	self.reveal = f
	local part = self.rugPart
	if not part then return end
	hide(part, f < 1)
	local full = self.fullSize
	local deep, wide = full.Z / ROWS, full.X / COLUMNS
	local back = self.center.Z - full.Z / 2
	local flat = if f >= 1 then 0 else math.floor(f * ROWS)
	for r, row in self.rows do
		for _, one in row do -- turned: the top of a part shows a picture upside down
			one.part.CFrame = if r <= flat then self.origin * CFrame.new(one.x, 0.07, back + (r - 0.5) * deep) * CFrame.Angles(0, math.pi, 0) else PARK
		end
	end
	local thickest = 0
	for _, wound in self.cloth do thickest = math.max(thickest, wound[flat + 1]) end
	local axis = 0.12 + math.sqrt(CLOTH * thickest / math.pi)
	local at = self.origin * CFrame.new(0, axis, back + flat * deep + axis * 0.5)
	for c, disc in self.columns do
		local length = self.cloth[c][flat + 1]
		if f >= 1 or length <= 0 then
			disc.CFrame = PARK
			continue
		end
		local diameter = 2 * (0.1 + math.sqrt(CLOTH * length / math.pi))
		disc.Size = Vector3.new(wide * 1.01, diameter, diameter)
		disc.CFrame = at * CFrame.new(self.center.X + (c - (COLUMNS + 1) / 2) * wide, 0, 0) * CFrame.Angles(f * full.Z / 0.7, 0, 0)
	end
end

local function animate(self: CarpetView, seconds: number, from: number, to: number)
	local start = os.clock()
	repeat
		local t = math.min(1, (os.clock() - start) / math.max(seconds, 0.01))
		local before = self.reveal
		self:setRoll(from + (to - from) * (t * t * (3 - 2 * t)))
		if to > from then self:revealBand(before) end
		task.wait()
	until t >= 1
end

-- Rolls the carpet out; the mud plops up behind the roll. Yields.
function CarpetView.unroll(self: CarpetView, seconds: number)
	self.cleared = false
	self:show(true)
	self:setRoll(0)
	Sfx.play("unroll", 0.8)
	animate(self, seconds, 0, 1)
	-- the rug settles with a little bounce
	local part = self.rugPart
	if part then
		part.Size = self.fullSize * Vector3.new(1.012, 1.12, 1.012)
		Tweens:Create(part, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = self.fullSize }):Play()
	end
end

function CarpetView.rollUp(self: CarpetView, seconds: number)
	-- The score is locked already. A few permissible missed cells must not float above the roll.
	self:clearResidue()
	Sfx.play("rollUp", 0.9)
	animate(self, seconds, 1, 0)
	self:show(false)
end

---------------------------------------------------------------------------------------------------- mud and foam

function CarpetView.clearResidue(self: CarpetView)
	if self.cleared then return end
	self.cleared = true
	self:wave(Vector3.zero, Vector3.xAxis, 0, 0)
	for _, lump in self.lumps do
		lump.mudTarget, lump.foamTarget = 0, 0
		lump.mudSpeed, lump.foamSpeed = 0, 0
		lump.active = lump.mudValue > 0 or lump.foamValue > 0
	end
end

-- The roll follows the actual bounds of this design, not the whole rectangular hit area.
local function revealed(self: CarpetView, lump: Lump, fraction: number): boolean
	return fraction >= 1 or (fraction > 0 and (lump.v - 0.5) * DEPTH <= self.center.Z + (fraction - 0.5) * self.fullSize.Z)
end

local function look(self: CarpetView, lump: Lump)
	if not self.shown or not revealed(self, lump, self.reveal) then return end
	local sim = self.sim
	local dirt, wet, foam, grime, crust, count = 0, 0, 0, 0, 0, 0
	for dy = -2, 2, 2 do
		for dx = -2, 2, 2 do
			local i = math.clamp(lump.y + dy, 0, sim.h - 1) * sim.w + math.clamp(lump.x + dx, 0, sim.w - 1)
			if not sim:isInside(i) then continue end
			local d, _, w, f, g = sim:cell(i)
			dirt += d
			wet += w
			foam += f
			grime += g
			crust += buffer.readf32(sim.crust, i * 4)
			count += 1
		end
	end
	if count == 0 then return end
	dirt, wet, foam, grime, crust = dirt / count, wet / count, foam / count, grime / count, crust / count
	-- the tools mark their whole reach as changed; most lumps in it are exactly as they were
	local seen = lump.seen
	if math.abs(dirt - seen[1]) + math.abs(wet - seen[2]) + math.abs(foam - seen[3]) + math.abs(grime - seen[4]) + math.abs(crust - seen[5]) < 0.01 then return end
	seen[1], seen[2], seen[3], seen[4], seen[5] = dirt, wet, foam, grime, crust
	-- Erosion flattens a lump at once. What has soaked in stays where the mud was thick: flat splats of one colour that
	-- run together to puddles, with the design between them, until the brush lifts them. (See-through ones showed facets.)
	local loose = math.clamp(crust * (1 - 0.85 * wet), 0, 1)
	local stain = math.clamp((dirt - Global.levels.clean) / 0.58, 0, 1)
	local washed = (1 - loose) * math.clamp(wet * 1.3, 0, 1)
	local target = stain * (1 - washed * (1 - lump.soak)) * (1 - math.clamp(foam * 1.65, 0, 1))
	if target < lump.mudTarget then lump.mudValue = math.min(lump.mudValue, target + 0.12) end
	lump.mudTarget = target
	lump.tall = 0.028 + (0.14 + loose) * lump.thickness -- never two splats at the same height: they would flicker
	lump.mud.Color = lump.shade:Lerp(PUDDLE, washed)
	lump.mud.Reflectance = 0.012 * wet
	-- Liquid spreads flat. Grime in suspension is the first contact with the rotating pad.
	lump.foamTarget = if foam > 0.055 then math.min(1.12, (foam / 0.74) ^ 0.45) else 0
	lump.mix = math.clamp(grime * 4.5 + math.max(0, foam - 0.75) * 2.8, 0, 1)
	if lump.foamTarget > 0 then
		local soap = lump.foam or mesh("FoamPuff", self.folder)
		lump.foam = soap
		local lather = FOAM:Lerp(GRIME, math.clamp(grime * 0.35, 0, 0.36))
		soap.Color = (CarpetView.soap or SOAP):Lerp(lather, lump.mix)
		soap.Reflectance = 0.06 * (1 - lump.mix)
	end
	lump.active = true
end

function CarpetView.revealBand(self: CarpetView, before: number)
	for _, lump in self.lumps do
		if not revealed(self, lump, before) and revealed(self, lump, self.reveal) then look(self, lump) end
	end
end

-- call every frame; everything = true re-reads the whole carpet
function CarpetView.refresh(self: CarpetView, everything: boolean?)
	local x0, y0, x1, y1 = self.sim:takeDirtyRect()
	if everything then
		for _, lump in self.lumps do look(self, lump) end
	elseif x0 and y0 and x1 and y1 then
		for _, lump in self.lumps do
			if lump.x >= x0 - 3 and lump.x <= x1 + 3 and lump.y >= y0 - 3 and lump.y <= y1 + 3 then look(self, lump) end
		end
	end
end

local parts: { BasePart }, frames: { CFrame } = {}, {}
function CarpetView.update(self: CarpetView, dt: number)
	if not self.shown then return end
	if self.reveal == 1 and not self.cleared then self:refresh() end
	local step = math.min(dt, 1 / 30)
	table.clear(parts)
	table.clear(frames)
	for _, lump in self.lumps do
		if not lump.active then continue end
		lump.mudSpeed += ((lump.mudTarget - lump.mudValue) * STIFF - lump.mudSpeed * DAMP) * step
		lump.mudValue += lump.mudSpeed * step
		lump.foamSpeed += ((lump.foamTarget - lump.foamValue) * STIFF - lump.foamSpeed * DAMP) * step
		lump.foamValue += lump.foamSpeed * step
		if math.abs(lump.mudSpeed) + math.abs(lump.foamSpeed) < 0.02
			and math.abs(lump.mudTarget - lump.mudValue) + math.abs(lump.foamTarget - lump.foamValue) < 0.01 then
			lump.active = false
			lump.mudValue, lump.foamValue, lump.mudSpeed, lump.foamSpeed = lump.mudTarget, lump.foamTarget, 0, 0
		end
		local turn = CFrame.Angles(0, lump.turn, 0)
		local mud = lump.mudValue
		if mud > 0.035 then
			local wide = math.min(mud * lump.size, 1.94 * lump.edge)
			local high = math.max(0.035, lump.tall * math.min(1.08, mud * 2))
			lump.mud.Size = Vector3.new(wide, high, wide * lump.aspect)
			table.insert(parts, lump.mud)
			table.insert(frames, lump.place * turn * CFrame.new(0, high / 2, 0))
		elseif lump.mud.Position.Y > -100 then
			table.insert(parts, lump.mud)
			table.insert(frames, PARK)
		end
		local foam, soap = lump.foamValue, lump.foam
		if not soap then continue end
		if foam > 0.035 then
			local wide = math.min(foam * (1.54 * GAP + 0.31 * lump.size), 1.98 * lump.edge)
			local high = math.clamp(foam * (0.074 + lump.mix * (0.105 + lump.thickness * 0.52)), 0.038, math.max(0.04, wide * 0.32))
			soap.Size = Vector3.new(wide, high, wide * (0.64 + 0.32 * lump.aspect))
			table.insert(parts, soap)
			table.insert(frames, lump.place * turn * CFrame.new(0, high / 2 + 0.024, 0))
		elseif soap.Position.Y > -100 then
			table.insert(parts, soap)
			table.insert(frames, PARK)
		end
	end
	if #parts > 0 then workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged) end
end

-- a tool touches the carpet here: lumps within the radius jump and (for the brush) swirl along
function CarpetView.shake(self: CarpetView, at: Vector3, radius: number, strength: number, swirl: number?)
	local spin = swirl or 0
	for _, lump in self.lumps do
		local d = lump.place.Position - at
		if d.X * d.X + d.Z * d.Z <= radius * radius then
			if lump.mudTarget > 0 then lump.mudSpeed += (math.random() - 0.35) * strength end
			if lump.foamTarget > 0 then lump.foamSpeed += (math.random() - 0.35) * strength end
			lump.turn += spin
			lump.active = true
		end
	end
end

---------------------------------------------------------------------------------------------------- the foam wave

-- Puffs that pile up in front of the squeegee (half: half its width in studs); volume 0 hides them.
function CarpetView.wave(self: CarpetView, at: Vector3, blade: Vector3, half: number, volume: number, grime: number)
	if volume <= 0 then
		if self.waveSize > 0 then
			for _, puff in self.wavePuffs do puff.CFrame = PARK end
		end
		self.waveSize = 0
		return
	end
	local forward = Vector3.yAxis:Cross(blade)
	local size = math.clamp(0.27 + math.sqrt(volume) * 0.026, 0.27, 1.04)
	self.waveSize = size
	local color = FOAM:Lerp(GRIME, math.clamp(grime * 1.1, 0, 0.8))
	local now = os.clock()
	for i, puff in self.wavePuffs do
		local across = ((i - 1) / (WAVE - 1) - 0.5) * 2
		local s = size * (1.05 - 0.4 * across * across) * (1 + 0.1 * math.sin(now * 11 + i * 1.7))
		puff.Size = Vector3.new(s * 1.19, s * 0.55, s * 1.12)
		puff.Color = color
		puff.CFrame = CFrame.new(at + blade * across * half * 0.95 + forward * (0.35 + s * 0.3) + Vector3.yAxis * (s * 0.25))
			* CFrame.Angles(0, i * 1.3 + now * 1.5, 0)
	end
end

-- The wave goes over the edge: the puffs tumble down, slide off and pop.
function CarpetView.dump(self: CarpetView, blade: Vector3)
	local forward = Vector3.yAxis:Cross(blade)
	if self.waveSize <= 0 then return end
	self.waveSize = 0
	Sfx.play("foamPlop", 0.8)
	for i, puff in self.wavePuffs do
		local copy = puff:Clone()
		copy.Parent = self.folder
		puff.CFrame = PARK
		local land = Vector3.new(copy.Position.X, self.origin.Y + copy.Size.Y * 0.3, copy.Position.Z) + forward * (0.9 + math.random() * 1.1)
		local fall = Tweens:Create(copy, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.new(land) * copy.CFrame.Rotation })
		fall:Play()
		task.delay(0.24 + i * 0.045, function()
			local pop = Tweens:Create(copy, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Size = copy.Size * 0.05, CFrame = CFrame.new(land - Vector3.yAxis * 0.2) })
			pop:Play()
			pop.Completed:Wait()
			copy:Destroy()
		end)
	end
end

function CarpetView.destroy(self: CarpetView)
	self.folder:Destroy()
end

return CarpetView
