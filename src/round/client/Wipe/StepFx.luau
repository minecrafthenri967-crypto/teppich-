--!strict
-- StepFx: per-step effects of the carpet flow: water / shampoo fan spray from the gun's nozzle (droplet cone,
-- fan and core beams, splashes over the whole effect disc), mist,
-- foam flakes, squeegee droplets, loop sounds, the step-done flash, star sparkles and the missed-spot rings
-- lying on the carpet surface. All instances are made once in new().
local RunService = game:GetService("RunService")
local Tweens = game:GetService("TweenService")
local Global = require(game.ReplicatedStorage.Shared.Config.Global)
local Sfx = require(script.Parent.Sfx)
local Splat = require(script.Parent.Splat)
local Ui = require(script.Parent.Parent.Hud.Ui)
local Juice = require(script.Parent.Parent.Hud.Juice)

local StepFx = {}
StepFx.__index = StepFx

local PARK = CFrame.new(0, -500, 0)
local RING_SIZE = 1.6 -- studs

local function emitter(parent: Attachment, texture: string, tint: Color3, size: number): ParticleEmitter
	local p = Instance.new("ParticleEmitter")
	p.Texture = "rbxasset://textures/particles/" .. texture .. ".dds"
	p.Color = ColorSequence.new(tint)
	p.Size = NumberSequence.new(size, size * 0.35)
	p.Lifetime = NumberRange.new(0.18, 0.38)
	p.Speed = NumberRange.new(1, 2.4)
	p.SpreadAngle = Vector2.new(65, 65)
	p.Acceleration = Vector3.new(0, -8, 0)
	p.Rotation = NumberRange.new(-180, 180)
	p.Rate = 0
	p.Parent = parent
	return p
end

-- particles over the whole carpet: glints on clean fabric, stars that shoot up, a ring that opens on the floor
local function celebration(carpet: BasePart): (ParticleEmitter, ParticleEmitter, ParticleEmitter)
	local function make(texture: string, direction: Enum.NormalId): ParticleEmitter
		local p = Instance.new("ParticleEmitter")
		p.Texture, p.EmissionDirection, p.Rate, p.LightInfluence = texture, direction, 0, 0
		return p
	end
	local shine = make(Juice.particles.glint, Enum.NormalId.Top)
	shine.LightEmission, shine.ZOffset = 1, 1
	shine.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.35, 0.7, 0.3), NumberSequenceKeypoint.new(1, 0) })
	shine.Lifetime, shine.Speed, shine.Rotation, shine.RotSpeed = NumberRange.new(0.35, 0.8), NumberRange.new(0.5, 2.5), NumberRange.new(0, 90), NumberRange.new(-120, 120)
	local stars = make(Juice.particles.star, Enum.NormalId.Top)
	stars.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.2, 0.8, 0.25), NumberSequenceKeypoint.new(1, 0) })
	stars.Lifetime, stars.Speed, stars.SpreadAngle = NumberRange.new(0.8, 1.3), NumberRange.new(10, 19), Vector2.new(22, 22)
	stars.Acceleration, stars.Rotation, stars.RotSpeed = Vector3.new(0, -32, 0), NumberRange.new(-60, 60), NumberRange.new(-300, 300)
	local middle = Instance.new("Attachment")
	middle.Name = "Mitte"
	middle.Parent = carpet
	local wave = make(Juice.particles.wave, Enum.NormalId.Top)
	wave.Orientation, wave.Speed, wave.Lifetime = Enum.ParticleOrientation.VelocityPerpendicular, NumberRange.new(0.6), NumberRange.new(0.55)
	wave.LightEmission = 0.6
	wave.Size = NumberSequence.new(2, 9.5)
	wave.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(1, 1) })
	shine.Parent, stars.Parent, wave.Parent = carpet, carpet, middle
	return shine, stars, wave
end

type State = {
	shine: ParticleEmitter, stars: ParticleEmitter, wave: ParticleEmitter,
	jetBody: { Part }, carpet: BasePart, hit: Attachment, jet: Beam, fan: Beam, spout: Attachment, droplets: ParticleEmitter,
	mist: ParticleEmitter, splash: ParticleEmitter, flakes: ParticleEmitter, drops: ParticleEmitter, mudDrops: ParticleEmitter, sparkle: ParticleEmitter,
	spray: AudioPlayer, scrub: AudioPlayer, slide: AudioPlayer, pour: AudioPlayer,
	rings: { Part }, ringTweens: { Tween }, flash: Highlight, heartbeat: RBXScriptConnection?,
	lastEmit: number, lastBrushStroke: number, lastSlide: number, lastSoap: number, stroking: boolean, tone: number,
}
export type StepFx = typeof(setmetatable({} :: State, StepFx))

function StepFx.new(carpet: BasePart): StepFx
	local jetBody = {}
	for i = 1, 5 do
		local segment = Instance.new("Part")
		segment.Name = "RoundWaterJet"
		segment.Shape = Enum.PartType.Cylinder
		segment.Anchored = true
		segment.CanCollide, segment.CanQuery, segment.CanTouch = false, false, false
		segment.CastShadow = false
		segment.Color = if i == 1 then Color3.fromRGB(237, 252, 255) else Color3.fromRGB(70, 200, 255)
		segment.Material = Enum.Material.SmoothPlastic
		segment.Transparency = if i == 1 then 0.1 else 0.45
		segment.CFrame = PARK
		segment.Parent = carpet
		table.insert(jetBody, segment)
	end
	local hit = Instance.new("Attachment")
	hit.Name = "WipeHit"
	hit.Parent = carpet
	-- core: the dense middle of the spray; fan: the full sheet, as wide as the effect disc where it lands
	local jet = Instance.new("Beam")
	jet.FaceCamera = true
	jet.Width0, jet.Width1 = 0.3, 0.9
	jet.Transparency = NumberSequence.new(0.1, 0.3)
	jet.LightEmission = 0.35
	jet.Enabled = false
	jet.Attachment1 = hit
	jet.Parent = hit
	local fan = Instance.new("Beam")
	fan.FaceCamera = true
	fan.Width0, fan.Width1 = 0.2, 2
	fan.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(0.7, 0.45), NumberSequenceKeypoint.new(1, 0.6),
	})
	fan.LightEmission = 0.25
	fan.Enabled = false
	fan.Attachment1 = hit
	fan.Parent = hit
	-- droplets: a cone from the nozzle whose spread covers exactly the effect disc (set per frame)
	local spout = Instance.new("Attachment")
	spout.Name = "JetSpout"
	spout.Parent = carpet
	local droplets = Instance.new("ParticleEmitter")
	droplets.Texture = "rbxasset://textures/particles/smoke_main.dds"
	droplets.Size = NumberSequence.new(0.12, 0.3)
	droplets.Transparency = NumberSequence.new(0.21, 0.82)
	droplets.Speed = NumberRange.new(54, 60)
	droplets.Lifetime = NumberRange.new(0.2)
	droplets.EmissionDirection = Enum.NormalId.Front
	droplets.LightEmission = 0.3
	droplets.Rate = 0
	droplets.Parent = spout
	local splash = emitter(hit, "sparkles_main", Color3.fromRGB(205, 239, 255), 0.13)
	splash.EmissionDirection = Enum.NormalId.Top
	splash.Speed = NumberRange.new(4, 9)
	splash.Acceleration = Vector3.new(0, -38, 0)
	splash.Lifetime = NumberRange.new(0.13, 0.24)
	splash.Transparency = NumberSequence.new(0.12, 1)
	local flash = Instance.new("Highlight")
	flash.FillColor = Color3.new(1, 1, 1)
	flash.FillTransparency = 1
	flash.OutlineTransparency = 1
	flash.DepthMode = Enum.HighlightDepthMode.Occluded
	flash.Parent = carpet
	local rings, ringTweens = {}, {}
	for k = 1, Global.missedMax do
		local ring = Instance.new("Part")
		ring.Name = "MissedRing"
		ring.Anchored = true
		ring.CanCollide = false
		ring.CanQuery = false
		ring.CanTouch = false
		ring.CastShadow = false
		ring.Transparency = 1
		ring.Size = Vector3.new(RING_SIZE, 0.02, RING_SIZE)
		ring.CFrame = PARK
		local face = Instance.new("SurfaceGui") -- the UI image id only loads as an image label, not as a Decal
		face.Face = Enum.NormalId.Top
		face.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		face.PixelsPerStud = 64
		face.LightInfluence = 1
		local image = Instance.new("ImageLabel")
		image.BackgroundTransparency = 1
		image.Size = UDim2.fromScale(1, 1)
		image.Image = Global.uiImages.missRing
		image.Parent = face
		face.Parent = ring
		ring.Parent = workspace
		rings[k] = ring
		ringTweens[k] = Tweens:Create(ring, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ Size = Vector3.new(RING_SIZE * 1.22, 0.02, RING_SIZE * 1.22) })
	end
	local shine, stars, wave = celebration(carpet)
	local self: StepFx = setmetatable({
		shine = shine, stars = stars, wave = wave,
		jetBody = jetBody,
		carpet = carpet, hit = hit, jet = jet, fan = fan, spout = spout, droplets = droplets,
		mist = emitter(hit, "smoke_main", Color3.fromRGB(190, 232, 255), 0.27),
		splash = splash,
		flakes = emitter(hit, "smoke_main", Color3.fromRGB(255, 253, 242), 0.18),
		drops = emitter(hit, "smoke_main", Color3.fromRGB(117, 77, 42), 0.10),
		mudDrops = emitter(hit, "smoke_main", Color3.fromRGB(103, 65, 36), 0.22),
		sparkle = emitter(hit, "sparkles_main", Color3.fromRGB(255, 244, 190), 0.8),
		spray = Sfx.loop("spray", 0.8), scrub = Sfx.loop("scrubLoop", 0.75), slide = Sfx.loop("squeegeeLoop", 0.55), pour = Sfx.loop("soapPour", 0.85),
		rings = rings, ringTweens = ringTweens, flash = flash, heartbeat = nil,
		lastEmit = -math.huge, lastBrushStroke = -math.huge, lastSlide = -math.huge, lastSoap = -math.huge, stroking = false, tone = 1,
	}, StepFx)
	self.sparkle.ZOffset = 1.5
	self.sparkle.Texture, self.sparkle.LightEmission, self.sparkle.LightInfluence = Juice.particles.glint, 1, 0
	self.heartbeat = RunService.Heartbeat:Connect(function()
		if os.clock() - self.lastBrushStroke > 0.12 and self.scrub.IsPlaying then self.scrub:Stop() end
		if os.clock() - self.lastSoap > 0.15 and self.pour.IsPlaying then self.pour:Stop() end
		if os.clock() - self.lastSlide > 0.12 and self.slide.IsPlaying then self.slide:Stop() end
	end)
	return self
end

-- every machine sounds different: small brushes high, the big machine deep
local TONES: { [string]: number } = { handBrush = 1.3, deckBrush = 1.12, powerBrush = 0.96, polisher = 0.82, rideOn = 0.66 }
function StepFx.setTool(self: StepFx, id: string)
	self.tone = TONES[id] or 1
end

-- something lay under the mud: it jumps out of the carpet, glitters and is gone after a moment
function StepFx.found(_self: StepFx, at: Vector3, id: string)
	Splat.burst(at + Vector3.yAxis * 0.2, Vector3.zero, 1, Color3.fromRGB(118, 72, 40), 18, 0.36, 15)
	Sfx.play("rareFound", 0.55, 1.15)
	local spot = Instance.new("Attachment")
	spot.WorldPosition = at
	spot.Parent = workspace.Terrain
	local glitter = emitter(spot, "sparkles_main", Color3.fromRGB(255, 214, 83), 0.5)
	glitter.Texture, glitter.LightEmission, glitter.LightInfluence = Juice.particles.glint, 1, 0
	glitter.Size, glitter.Speed = NumberSequence.new(1.1, 0), NumberRange.new(4, 9)
	glitter:Emit(30)
	local board = Instance.new("BillboardGui")
	board.Name = "Fundstueck"
	board.Adornee = spot
	board.Size = UDim2.fromScale(2.6, 2.6)
	board.LightInfluence = 0
	local icon = Ui.icon(board, id, UDim2.new(), 0)
	icon.Size = UDim2.fromScale(1, 1)
	board.Parent = spot
	Tweens:Create(board, TweenInfo.new(0.55, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { StudsOffsetWorldSpace = Vector3.new(0, 2.4, 0) }):Play()
	task.delay(2.2, function()
		Tweens:Create(icon, TweenInfo.new(0.35), { ImageTransparency = 1 }):Play()
		task.wait(0.4)
		spot:Destroy()
	end)
end

-- Button let go / walked away: loops stop, the jet goes off.
function StepFx.release(self: StepFx)
	self.spray:Stop()
	self.scrub:Stop()
	self.slide:Stop()
	self.pour:Stop()
	self.jet.Enabled = false
	for _, segment in self.jetBody do segment.CFrame = PARK end
	self.fan.Enabled = false
	self.droplets.Rate = 0
	self.stroking = false
end

function StepFx.press(self: StepFx, stepId: string)
	self:release()
	if stepId == "hose" then self.spray:Play() end
end

-- One working frame at the tool head `hit` (on the carpet surface). nozzle: the gun's nozzle for the spray;
-- radius: studs the spray covers around hit (the sim's effect radius) or the scrubber disc's radius;
-- load: 0..1 how much dirt is coming loose under the spray or brush.
function StepFx.stroke(self: StepFx, stepId: string, hit: Vector3, nozzle: Attachment?, radius: number?, load: number?)
	local now = os.clock()
	self.hit.WorldPosition = hit + Vector3.yAxis * 0.03
	local p: ParticleEmitter
	if stepId == "hose" or stepId == "shampoo" then
		local shampoo = stepId == "shampoo"
		local impact = math.clamp(load or 0, 0, 1)
		local color = ColorSequence.new(if shampoo then Color3.fromRGB(255, 255, 250) else Color3.fromRGB(150, 222, 255))
		local r = radius or 1
		self.jet.Color, self.fan.Color, self.droplets.Color = color, color, color
		self.fan.Width1 = 2 * r
		self.jet.Width1 = 0.34 * r
		self.jet.Attachment0, self.fan.Attachment0 = nozzle, nozzle
		self.jet.Enabled = nozzle ~= nil and not shampoo
		self.fan.Enabled = nozzle ~= nil and stepId ~= "hose"
		if nozzle then
			local from = nozzle.WorldPosition
			local distance = (hit - from).Magnitude
			if distance > 0.05 then
				-- Keep a round core. Fine streams disperse around it into the circular impact.
				local pulse = 0.76 + 0.09 * math.sin(now * 24)
				for i, segment in self.jetBody do
					local angle = (i - 2) * math.pi / 2 + now * 3.2
					local out = if i == 1 then Vector3.zero else Vector3.new(math.cos(angle), 0, math.sin(angle))
					local width = if i == 1 then 0.24 + 0.05 * math.sin(now * 50) else 0.1
					local tip = from + out * 0.035
					local target = hit + out * r * pulse
					segment.Size = Vector3.new((target - tip).Magnitude, width, width)
					segment.CFrame = CFrame.lookAt(tip:Lerp(target, 0.5), target) * CFrame.Angles(0, math.pi / 2, 0)
				end
				self.spout.WorldCFrame = CFrame.lookAt(from, hit)
				local half = math.deg(math.atan(r / distance))
				self.droplets.SpreadAngle = Vector2.new(half, half)
				self.droplets.Lifetime = NumberRange.new(distance / 60)
				self.droplets.Rate = 80 + 40 * impact
			else
				self:idle()
			end
		end
		if not self.spray.IsPlaying then self.spray:Play() end
		self.spray.Volume = 0.65 + 0.22 * impact
		self.spray.PlaybackSpeed = 1.02 - 0.10 * impact
		p = if shampoo then self.flakes else self.mist
		-- splashes all over the covered disc
		if now - self.lastEmit >= 0.04 then
			self.lastEmit = now
			self.hit.WorldCFrame = CFrame.new(hit + Vector3.yAxis * 0.03)
			p:Emit(1)
			self.splash:Emit(4 + math.floor(4 * impact))
			if impact > 0.12 then self.sparkle:Emit(1) end -- something clean appears
			local back = nozzle and (nozzle.WorldPosition - hit) * Vector3.new(1, 0, 1) or Vector3.zero
			Splat.burst(hit + Vector3.yAxis * 0.1, if back.Magnitude > 0.1 then -back.Unit else Vector3.zero,
				0.72 + impact * 0.25, if shampoo then Color3.fromRGB(255, 236, 248) else Color3.fromRGB(120, 214, 255), 3 + math.floor(4 * impact), 0.17, 12 + 5 * impact)
			for _ = 1, 2 do
				local angle, d = math.random() * 2 * math.pi, r * math.sqrt(math.random())
				self.hit.WorldPosition = hit + Vector3.new(math.cos(angle) * d, 0.05, math.sin(angle) * d)
				p:Emit(1)
			end
			self.hit.WorldPosition = hit + Vector3.yAxis * 0.03
		end
		self.stroking = true
		return
	elseif stepId == "brush" then
		local l = math.clamp(load or 0, 0, 1)
		self.lastBrushStroke = now
		if not self.scrub.IsPlaying then self.scrub:Play() end
		self.scrub.PlaybackSpeed = (1.08 - 0.23 * l) * self.tone
		self.scrub.Volume = 0.48 + 0.32 * l
		-- foam bits fly off the rim, browner and more of them while dirt comes loose
		if l > 0.08 and now - self.lastEmit >= 0.065 then
			self.lastEmit = now
			local r = radius or 1
			local color = Color3.fromRGB(255, 255, 255):Lerp(Color3.fromRGB(190, 150, 110), l)
			for _ = 1, 1 + math.floor(2 * l) do
				local angle = math.random() * 2 * math.pi
				local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
				Splat.burst(hit + out * r + Vector3.yAxis * 0.2, out, 0.35, color, 2, 0.32, 11)
			end
		end
		self.stroking = true
		return
	else
		if not self.stroking then Sfx.play("squeegee", 0.8) end
		self.lastSlide = now
		if not self.slide.IsPlaying then self.slide:Play() end
		p = self.drops
		-- the clean strip behind the blade glitters
		if now - self.lastEmit >= 0.05 then
			for _ = 1, 3 do
				self.hit.WorldPosition = hit + Vector3.new((math.random() - 0.5) * 4, 0.2, (math.random() - 0.5) * 4)
				self.sparkle:Emit(1)
			end
			self.hit.WorldPosition = hit + Vector3.yAxis * 0.03
		end
	end
	self.stroking = true
	if now - self.lastEmit >= 0.05 then
		self.lastEmit = now
		p:Emit(2)
	end
end

-- The jet points at nothing (head off the carpet or out of reach): stop the effects, keep the loop state.
function StepFx.idle(self: StepFx)
	self.jet.Enabled = false
	for _, segment in self.jetBody do segment.CFrame = PARK end
	self.fan.Enabled = false
	self.droplets.Rate = 0
end

-- A crust spot broke loose under the machine: a small dirt burst and a short squelch.
-- Dislodged mud follows the jet, then falls under gravity. Reuse the pooled drop emitter.
function StepFx.mud(_self: StepFx, at: Vector3, direction: Vector3, amount: number)
	local flat = direction * Vector3.new(1, 0, 1)
	Splat.burst(at + Vector3.yAxis * 0.15, if flat.Magnitude > 0.01 then flat.Unit else Vector3.zero, 0.55, Color3.fromRGB(118, 72, 40), math.clamp(math.floor(math.sqrt(amount) * 0.9 + 1), 2, 8), 0.28, 16)
end

function StepFx.soapSplash(self: StepFx, at: Vector3)
	local now = os.clock()
	self.lastSoap = now
	if not self.pour.IsPlaying then self.pour:Play() end
	if now - self.lastEmit < 0.07 then return end
	self.lastEmit = now
	Splat.burst(at + Vector3.yAxis * 0.3, Vector3.zero, 1, Color3.fromRGB(255, 176, 210), 7, 0.27, 11)
end

-- the foam cannon goes off: the whole carpet disappears in foam
function StepFx.cannon(_self: StepFx, middle: Vector3)
	Sfx.play("foamPlop", 1, 0.6)
	Sfx.play("carpetThud", 0.9, 1.2)
	Juice.kick(7)
	for i = 0, 7 do
		local out = Vector3.new(math.cos(i * math.pi / 4), 0, math.sin(i * math.pi / 4))
		Splat.burst(middle + out * 1.5 + Vector3.yAxis * 0.4, out, 0.8, Color3.fromRGB(255, 214, 232), 6, 0.55, 20)
	end
end

function StepFx.pop(_self: StepFx, at: Vector3)
	Splat.burst(at + Vector3.yAxis * 0.2, Vector3.zero, 1, Color3.fromRGB(134, 84, 48), 14, 0.4, 14)
	Sfx.play("mudPop", 0.55)
end

local WAVES: { [string]: Color3 } = { hose = Color3.fromRGB(120, 214, 255), shampoo = Color3.fromRGB(255, 176, 210), brush = Color3.fromRGB(150, 235, 220), squeegee = Color3.fromRGB(255, 208, 106) }
function StepFx.stepDone(self: StepFx, stepId: string, surface: Instance?)
	Sfx.play("stepDone")
	self.wave.Color = ColorSequence.new(WAVES[stepId])
	self.wave:Emit(1)
	self.shine:Emit(20)
	self.flash.Adornee = surface
	self.flash.FillTransparency = 0.48
	Tweens:Create(self.flash, TweenInfo.new(0.18), { FillTransparency = 1 }):Play()
end

function StepFx.star(self: StepFx, n: number)
	Sfx.play("star", 0.6, 1 + 0.12 * n)
	self.stars:Emit(4 * n)
end

-- the finished carpet glitters until it is rolled up
function StepFx.glitter(self: StepFx, on: boolean)
	self.shine.Rate = if on then 22 else 0
end

-- Pulsing rings lying on the carpet surface at these world points (empty: hide all).
function StepFx.showMissed(self: StepFx, points: { Vector3 })
	for k, ring in self.rings do
		local point = points[k]
		if point then
			ring.CFrame = CFrame.new(point + Vector3.yAxis * 0.03)
			self.ringTweens[k]:Play()
		else
			self.ringTweens[k]:Cancel()
			ring.CFrame = PARK
		end
	end
end

function StepFx.destroy(self: StepFx)
	if self.heartbeat then self.heartbeat:Disconnect() end
	for _, segment in self.jetBody do segment:Destroy() end
	self:release()
	self:showMissed({})
	for _, ring in self.rings do ring:Destroy() end
	for _, instance in { self.hit, self.spout, self.flash, self.shine, self.stars, self.wave.Parent :: Instance, self.spray, self.scrub, self.slide, self.pour } do instance:Destroy() end
end

return StepFx
