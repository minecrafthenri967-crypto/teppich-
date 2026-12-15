--!strict
-- FoamProps: the 3D things lying on the carpet (spec 10f), all pooled (no instances per frame):
--   foam blobs (Global.props.foamMax): shampoo puts them down, the machine whips them up and greys them,
--     the squeegee lip swallows them into the wave; a wave let go on the carpet stays as a big pile
--   the squeegee wave: grows with the collected foam, falls over the edge, slides into the nearest drain
--   dirt clumps (Global.props.clumps): sit on the highest crust, the water jet blasts them off, they fade
-- The sim holds the real amounts; these props only show them.
local RunService = game:GetService("RunService")
local Tweens = game:GetService("TweenService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Global = require(Shared.Config.Global)
local CarpetSim = require(Shared.CarpetSim)
local CarpetMesh = require(script.Parent.CarpetMesh)
local Sfx = require(script.Parent.Parent.Wipe.Sfx)

local FoamProps = {}
FoamProps.__index = FoamProps

local CFG = Global.props
local PARK = CFrame.new(0, -500, 0)
local FOAM_WHITE = Color3.fromRGB(250, 250, 246)
local FOAM_GRIMY = Color3.fromRGB(150, 128, 104)
local DIRT_COLOR = Color3.fromRGB(78, 60, 40)
local BLOB_MAX = 0.9 -- studs, a whipped blob
local DUMPS = 3
local CELL = Global.carpet.width / Global.carpet.simW -- studs per sim cell

type Blob = { parts: { Part }, angle: number, size: number, grime: number, pos: Vector3, alive: boolean }
type Clump = { part: Part, state: "off" | "rest" | "flying" | "fading", t: number }

export type FoamProps = typeof(setmetatable(
	{} :: {
		mesh: CarpetMesh.CarpetMesh,
		folder: Folder,
		blobs: { Blob },
		nextBlob: number,
		lastSpawn: number,
		wavePart: Part,
		dumps: { Part },
		nextDump: number,
		drains: { Part },
		clumps: { Clump },
		floorY: number,
		connection: RBXScriptConnection,
	},
	FoamProps
))

local function prop(name: string, color: Color3, material: Enum.Material, sphere: boolean, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Color = color
	p.Material = material
	p.CFrame = PARK
	if sphere then -- a SpecialMesh sphere follows the part size, so blobs can be squashed
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.Sphere
		m.Parent = p
	end
	p.Parent = parent
	return p
end

function FoamProps.new(mesh: CarpetMesh.CarpetMesh): FoamProps
	local folder = Instance.new("Folder")
	folder.Name = "CarpetProps"
	local blobs = table.create(CFG.foamMax)
	for k = 1, CFG.foamMax do
		local parts = table.create(4)
		for index = 1, 4 do
			parts[index] = prop("FoamLobe", FOAM_WHITE, Enum.Material.SmoothPlastic, true, folder)
		end
		blobs[k] = { parts = parts, angle = 0, size = 0, grime = 0, pos = Vector3.zero, alive = false }
	end
	local dumps = {}
	for k = 1, DUMPS do
		dumps[k] = prop("Dump", FOAM_WHITE, Enum.Material.SmoothPlastic, true, folder)
	end
	local clumps = table.create(CFG.clumps)
	for k = 1, CFG.clumps do
		clumps[k] = { part = prop("Clump", DIRT_COLOR, Enum.Material.Ground, false, folder), state = "off", t = 0 }
	end
	-- drains: one grate per long side half, just off the carpet's front and back edge
	local origin = mesh.origin
	local drains = {}
	local W, D = Global.carpet.width, Global.carpet.depth
	for _, at in { Vector3.new(-W / 4, 0, -D / 2 - 1.3), Vector3.new(W / 4, 0, -D / 2 - 1.3), Vector3.new(-W / 4, 0, D / 2 + 1.3), Vector3.new(W / 4, 0, D / 2 + 1.3) } do
		local drain = prop("Drain", Color3.fromRGB(58, 60, 66), Enum.Material.DiamondPlate, false, folder)
		drain.Size = Vector3.new(1.6, 0.04, 0.9)
		drain.CFrame = origin * CFrame.new(at + Vector3.new(0, 0.02, 0))
		local hole = Instance.new("Attachment")
		hole.Name = "Splash"
		hole.Parent = drain
		local splash = Instance.new("ParticleEmitter")
		splash.Texture = "rbxasset://textures/particles/smoke_main.dds"
		splash.Color = ColorSequence.new(Color3.fromRGB(220, 236, 255))
		splash.Size = NumberSequence.new(0.35, 0.05)
		splash.Lifetime = NumberRange.new(0.25, 0.5)
		splash.Speed = NumberRange.new(3, 6)
		splash.SpreadAngle = Vector2.new(50, 50)
		splash.EmissionDirection = Enum.NormalId.Top
		splash.Acceleration = Vector3.new(0, -25, 0)
		splash.Rate = 0
		splash.Parent = hole
		table.insert(drains, drain)
	end
	local wavePart = prop("Wave", FOAM_WHITE, Enum.Material.SmoothPlastic, true, folder)
	folder.Parent = workspace
	local self = setmetatable({
		mesh = mesh,
		folder = folder,
		blobs = blobs,
		nextBlob = 1,
		lastSpawn = 0,
		wavePart = wavePart,
		dumps = dumps,
		nextDump = 1,
		drains = drains,
		clumps = clumps,
		floorY = origin.Position.Y,
		connection = nil :: any,
	}, FoamProps)
	self.connection = RunService.Heartbeat:Connect(function() self:_stepClumps() end)
	return self
end

-- Overlapping low lobes give each patch a broken, bubbly outline.
local LOBES = {
	{ offset = Vector3.new(0, 0.06, 0), size = Vector3.new(0.94, 0.23, 0.70) },
	{ offset = Vector3.new(-0.31, 0.05, 0.12), size = Vector3.new(0.55, 0.19, 0.58) },
	{ offset = Vector3.new(0.23, 0.07, 0.23), size = Vector3.new(0.60, 0.25, 0.49) },
	{ offset = Vector3.new(0.15, 0.045, -0.28), size = Vector3.new(0.50, 0.17, 0.48) },
}

local function placeBlob(blob: Blob)
	local pose = CFrame.new(blob.pos) * CFrame.Angles(0, blob.angle, 0)
	local tint = FOAM_WHITE:Lerp(FOAM_GRIMY, blob.grime)
	for index, part in blob.parts do
		local lobe = LOBES[index]
		part.Size = lobe.size * blob.size
		part.CFrame = pose * CFrame.new(lobe.offset * blob.size)
		part.Color = tint
	end
end
-- a free blob, else the oldest one is recycled
function FoamProps._takeBlob(self: FoamProps): Blob
	local blobs = self.blobs
	for _ = 1, #blobs do
		local blob = blobs[self.nextBlob]
		self.nextBlob = self.nextBlob % #blobs + 1
		if not blob.alive then return blob end
	end
	local blob = blobs[self.nextBlob]
	self.nextBlob = self.nextBlob % #blobs + 1
	return blob
end

-- Shampoo: a blob near worldPos (throttled), size ~ studs.
function FoamProps.spawnAt(self: FoamProps, worldPos: Vector3, size: number)
	local now = os.clock()
	if now - self.lastSpawn < 0.045 then return end
	self.lastSpawn = now
	local blob = self:_takeBlob()
	local angle, r = math.random() * 2 * math.pi, math.random() * size * 0.7
	blob.pos = worldPos + Vector3.new(math.cos(angle) * r, 0, math.sin(angle) * r)
		local uv = self.mesh:uvAt(blob.pos)
	if not uv then
		blob.pos = worldPos
		uv = self.mesh:uvAt(worldPos)
	end
	if uv then
		blob.pos = self.mesh:worldAt(uv.X, uv.Y) + Vector3.yAxis * self.mesh:liftAt(uv.X, uv.Y)
	end
	blob.angle = math.random() * 2 * math.pi
	blob.size = size * (0.65 + 0.40 * math.random())
	blob.grime = 0
	blob.alive = true
	placeBlob(blob)
end

-- Machine: blobs within radius (studs) grow by amount (studs) and take on the grime share.
function FoamProps.grow(self: FoamProps, worldPos: Vector3, radius: number, amount: number, grime01: number)
	for _, blob in self.blobs do
		if blob.alive then
			local d = Vector3.new(blob.pos.X - worldPos.X, 0, blob.pos.Z - worldPos.Z).Magnitude
			if d <= radius then
				blob.size = math.min(BLOB_MAX, blob.size + amount)
				blob.grime += (math.clamp(grime01, 0, 1) - blob.grime) * 0.2
				placeBlob(blob)
			end
		end
	end
end

-- Squeegee lip at worldPos: blobs and resting clumps on it vanish into the wave. Returns the swallowed blob count.
function FoamProps.absorb(self: FoamProps, worldPos: Vector3, bladeDir: Vector3, halfWidthStuds: number): number
	local forward = Vector3.yAxis:Cross(bladeDir)
	local function onLip(p: Vector3): boolean
		local rel = Vector3.new(p.X - worldPos.X, 0, p.Z - worldPos.Z)
		local across = rel:Dot(forward)
		return math.abs(rel:Dot(bladeDir)) <= halfWidthStuds and across >= -0.4 and across <= 0.9
	end
	local count = 0
	for _, blob in self.blobs do
		if blob.alive and onLip(blob.pos) then
			blob.alive = false
			for _, part in blob.parts do part.CFrame = PARK end
			count += 1
		end
	end
	for _, clump in self.clumps do
		if clump.state == "rest" and onLip(clump.part.Position) then
			clump.state = "off"
			clump.part.CFrame = PARK
		end
	end
	return count
end

local function waveSize(volume: number): number
	return math.clamp(0.12 + math.sqrt(volume) * CFG.waveHeight, 0.12, CFG.waveMax)
end

local function waveCFrame(worldPos: Vector3, bladeDir: Vector3, h: number): CFrame
	local forward = Vector3.yAxis:Cross(bladeDir)
	return CFrame.fromMatrix(worldPos + forward * (h * 0.55) + Vector3.yAxis * (h * 0.3), bladeDir, Vector3.yAxis)
end

-- The wave in front of the lip; volume 0 hides it. grime01: grime share of the collected foam.
function FoamProps.wave(self: FoamProps, worldPos: Vector3, bladeDir: Vector3, volume: number, grime01: number?)
	local part = self.wavePart
	if volume <= 0 then
		part.CFrame = PARK
		return
	end
	local h = waveSize(volume)
	local length = 2 * Global.squeegee.halfWidth * CELL * 1.05
	local wobble = 1 + 0.04 * math.sin(os.clock() * 13)
	part.Size = Vector3.new(length, h * wobble, h * 1.4)
	part.CFrame = waveCFrame(worldPos, bladeDir, h)
	part.Color = FOAM_WHITE:Lerp(FOAM_GRIMY, math.clamp(grime01 or 0, 0, 1))
end

-- The wave falls over the edge at worldPos, slides to the nearest drain and splashes in.
function FoamProps.dump(self: FoamProps, worldPos: Vector3, volume: number)
	local wave = self.wavePart
	local part = self.dumps[self.nextDump]
	self.nextDump = self.nextDump % #self.dumps + 1
	part.Size = if wave.Position.Y > -100 then wave.Size else Vector3.new(1.5, waveSize(volume), waveSize(volume) * 1.4)
	part.Color = wave.Color
	part.CFrame = if wave.Position.Y > -100 then wave.CFrame else CFrame.new(worldPos)
	wave.CFrame = PARK
	local drain, best = self.drains[1], math.huge
	for _, d in self.drains do
		local dist = (d.Position - worldPos).Magnitude
		if dist < best then drain, best = d, dist end
	end
	local floorY = self.floorY + part.Size.Y * 0.3
	local landed = CFrame.new(part.Position.X, floorY, part.Position.Z) * part.CFrame.Rotation
	task.spawn(function()
		local fall = Tweens:Create(part, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = landed })
		fall:Play()
		fall.Completed:Wait()
		Sfx.play("squeegee", 0.5, 0.55)
		local target = CFrame.new(drain.Position.X, floorY, drain.Position.Z) * part.CFrame.Rotation
		local seconds = math.max(0.25, (target.Position - landed.Position).Magnitude / CFG.drainSpeed)
		local slide = Tweens:Create(part, TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.In), {
			CFrame = target,
			Size = part.Size * Vector3.new(0.35, 0.3, 0.35),
		})
		slide:Play()
		slide.Completed:Wait()
		local splash = drain:FindFirstChild("Splash")
		local emitter = splash and splash:FindFirstChildOfClass("ParticleEmitter")
		if emitter then emitter:Emit(24) end
		Sfx.play("squeegee", 0.7, 1.4)
		part.CFrame = PARK
	end)
end

-- The wave was let go on the carpet: a big blob stays at worldPos.
function FoamProps.pile(self: FoamProps, worldPos: Vector3, volume: number, grime01: number?)
	self.wavePart.CFrame = PARK
	if volume <= 0 then return end
	local blob = self:_takeBlob()
	blob.pos = worldPos
	blob.size = math.clamp(0.4 + math.sqrt(volume) * CFG.pileSize, 0.4, 2.2)
	blob.grime = math.clamp(grime01 or 0, 0, 1)
	blob.alive = true
	placeBlob(blob)
end

-- Loose clumps on the hardest (highest crust) cells, spaced apart.
function FoamProps.spawnClumps(self: FoamProps, mesh: CarpetMesh.CarpetMesh, sim: CarpetSim.CarpetSim)
	local candidates = {}
	for i = 0, sim.w * sim.h - 1, 2 do
		if sim:isInside(i) then
			local _, hard = sim:cell(i)
			table.insert(candidates, { i = i, hard = hard })
		end
	end
	table.sort(candidates, function(a, b) return a.hard > b.hard end)
	local picked: { Vector2 } = {}
	local minGap2 = 7 * 7
	for _, c in candidates do
		if #picked >= #self.clumps then break end
		local x, y = c.i % sim.w, c.i // sim.w
		local free = true
		for _, p in picked do
			if (p.X - x) ^ 2 + (p.Y - y) ^ 2 < minGap2 then free = false break end
		end
		if free then table.insert(picked, Vector2.new(x, y)) end
	end
	for k, clump in self.clumps do
		local cell = picked[k]
		local part = clump.part
		part.Anchored = true
		part.CanCollide = false
		part.Transparency = 0
		if cell then
			local u, v = (cell.X + 0.5) / sim.w, (cell.Y + 0.5) / sim.h
			local s = 0.24 + 0.22 * math.random()
			part.Size = Vector3.new(s, s * 0.35, s * (0.8 + 0.4 * math.random()))
			part.Color = DIRT_COLOR:Lerp(Color3.fromRGB(110, 92, 58), math.random() * 0.6)
			local top = mesh:worldAt(u, v) + Vector3.yAxis * (mesh:liftAt(u, v) + s * 0.25)
			part.CFrame = CFrame.new(top) * CFrame.Angles(math.random() * 0.6, math.random() * 6.3, math.random() * 0.6)
			clump.state = "rest"
		else
			part.CFrame = PARK
			clump.state = "off"
		end
	end
end

-- Water (or the machine) hits worldPos: resting clumps within radius (studs) fly off along dir.
function FoamProps.blast(self: FoamProps, worldPos: Vector3, dir: Vector3, radius: number?, power: number?)
	local r, speed = radius or 0.8, power or 14
	local flat = Vector3.new(dir.X, 0, dir.Z)
	flat = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zAxis
	for _, clump in self.clumps do
		if clump.state == "rest" then
			local p = clump.part.Position
			if Vector3.new(p.X - worldPos.X, 0, p.Z - worldPos.Z).Magnitude <= r then
				local part = clump.part
				clump.state = "flying"
				clump.t = os.clock()
				part.Anchored = false
				part.CanCollide = true
				part.CustomPhysicalProperties = PhysicalProperties.new(1.3, 0.6, 0.15)
				part.AssemblyLinearVelocity = flat * speed * (0.7 + 0.6 * math.random())
					+ Vector3.yAxis * speed * (0.4 + 0.3 * math.random())
					+ flat:Cross(Vector3.yAxis) * speed * (math.random() - 0.5) * 0.6
				part.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 30
			end
		end
	end
end

function FoamProps._stepClumps(self: FoamProps)
	local now = os.clock()
	for _, clump in self.clumps do
		if clump.state == "flying" and now - clump.t >= CFG.clumpFadeAfter then
			clump.state = "fading"
			Tweens:Create(clump.part, TweenInfo.new(0.4), { Transparency = 1 }):Play()
		elseif clump.state == "fading" and now - clump.t >= CFG.clumpFadeAfter + 0.4 then
			clump.state = "off"
			clump.part.Anchored = true
			clump.part.CanCollide = false
			clump.part.CFrame = PARK
		end
	end
end

-- Everything off the carpet (blobs, wave, clumps; the drains stay).
function FoamProps.clear(self: FoamProps)
	for _, blob in self.blobs do
		blob.alive = false
		for _, part in blob.parts do part.CFrame = PARK end
	end
	self.wavePart.CFrame = PARK
	for _, clump in self.clumps do
		clump.state = "off"
		clump.part.Anchored = true
		clump.part.CanCollide = false
		clump.part.CFrame = PARK
	end
end

function FoamProps.destroy(self: FoamProps)
	self.connection:Disconnect()
	self.folder:Destroy()
end

return FoamProps
