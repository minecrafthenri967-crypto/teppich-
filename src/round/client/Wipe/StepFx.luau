--!strict
-- StepFx: per-step effects of the carpet flow: water / shampoo fan spray from the gun's nozzle (droplet cone,
-- fan and core beams, splashes over the whole effect disc), mist,
-- foam flakes, squeegee droplets, loop sounds, the step-done flash, star sparkles and the missed-spot rings
-- lying on the carpet surface. All instances are made once in new().
local RunService = game:GetService("RunService")
local Tweens = game:GetService("TweenService")
local Global = require(game.ReplicatedStorage.Shared.Config.Global)
local Sfx = require(script.Parent.Sfx)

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

type State = {
	jetBody: { Part }, carpet: BasePart, hit: Attachment, jet: Beam, fan: Beam, spout: Attachment, droplets: ParticleEmitter,
	mist: ParticleEmitter, flakes: ParticleEmitter, drops: ParticleEmitter, mudDrops: ParticleEmitter, sparkle: ParticleEmitter,
	spray: AudioPlayer, scrub: AudioPlayer,
	rings: { Part }, ringTweens: { Tween }, flash: Highlight, heartbeat: RBXScriptConnection?,
	lastEmit: number, lastMove: number, previous: Vector3?, stroking: boolean,
}
export type StepFx = typeof(setmetatable({} :: State, StepFx))

function StepFx.new(carpet: BasePart): StepFx
	local jetBody = {}
	for i = 1, 7 do
		local segment = Instance.new("Part")
		segment.Name = "RoundWaterJet"
		segment.Shape = Enum.PartType.Cylinder
		segment.Anchored = true
		segment.CanCollide, segment.CanQuery, segment.CanTouch = false, false, false
		segment.CastShadow = false
		segment.Color = Color3.fromRGB(222, 244, 255)
		segment.Material = Enum.Material.Neon
		segment.Transparency = if i == 4 then 0.15 else 0.30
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
	jet.Width0, jet.Width1 = 0.12, 0.5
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
	droplets.Size = NumberSequence.new(0.1, 0.32)
	droplets.Transparency = NumberSequence.new(0.1, 0.65)
	droplets.Speed = NumberRange.new(34, 38)
	droplets.Lifetime = NumberRange.new(0.2)
	droplets.EmissionDirection = Enum.NormalId.Front
	droplets.LightEmission = 0.3
	droplets.Rate = 0
	droplets.Parent = spout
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
	local self: StepFx = setmetatable({
		jetBody = jetBody,
		carpet = carpet, hit = hit, jet = jet, fan = fan, spout = spout, droplets = droplets,
		mist = emitter(hit, "smoke_main", Color3.fromRGB(190, 232, 255), 0.45),
		flakes = emitter(hit, "smoke_main", Color3.fromRGB(255, 253, 242), 0.18),
		drops = emitter(hit, "smoke_main", Color3.fromRGB(117, 77, 42), 0.10),
		mudDrops = emitter(hit, "smoke_main", Color3.fromRGB(103, 65, 36), 0.22),
		sparkle = emitter(hit, "sparkles_main", Color3.fromRGB(255, 214, 83), 0.36),
		spray = Sfx.loop("spray", 0.8), scrub = Sfx.loop("scrubLoop", 0.75),
		rings = rings, ringTweens = ringTweens, flash = flash, heartbeat = nil, previous = nil,
		lastEmit = -math.huge, lastMove = -math.huge, stroking = false,
	}, StepFx)
	self.heartbeat = RunService.Heartbeat:Connect(function()
		if os.clock() - self.lastMove > 0.12 and self.scrub.IsPlaying then self.scrub:Stop() end
	end)
	return self
end

-- Button let go / walked away: loops stop, the jet goes off.
function StepFx.release(self: StepFx)
	self.spray:Stop()
	self.scrub:Stop()
	self.jet.Enabled = false
	for _, segment in self.jetBody do segment.CFrame = PARK end
	self.fan.Enabled = false
	self.droplets.Rate = 0
	self.previous = nil
	self.stroking = false
end

function StepFx.press(self: StepFx, stepId: string)
	self:release()
	if stepId == "hose" then self.spray:Play() end
end

-- One working frame at the tool head `hit` (on the carpet surface). nozzle: the gun's nozzle for the spray;
-- radius: studs the spray covers around hit (the sim's effect radius) or the scrubber disc's radius;
-- load (brush): 0..1 how much dirt is coming loose right now (sound pitch, splatter amount and colour).
function StepFx.stroke(self: StepFx, stepId: string, hit: Vector3, nozzle: Attachment?, radius: number?, load: number?)
	local delta = hit - (self.previous or hit)
	local moved = self.previous ~= nil and delta.Magnitude > 0.001
	local now = os.clock()
	if moved then self.lastMove = now end
	self.hit.WorldPosition = hit + Vector3.yAxis * 0.03
	local p: ParticleEmitter
	if stepId == "hose" or stepId == "shampoo" then
		local shampoo = stepId == "shampoo"
		local color = ColorSequence.new(if shampoo then Color3.fromRGB(255, 255, 250) else Color3.fromRGB(150, 222, 255))
		local r = radius or 1
		self.jet.Color, self.fan.Color, self.droplets.Color = color, color, color
		self.fan.Width1 = 2 * r
		self.jet.Width1 = 0.16 * r
		self.jet.Attachment0, self.fan.Attachment0 = nozzle, nozzle
		self.jet.Enabled = nozzle ~= nil
		self.fan.Enabled = nozzle ~= nil and stepId ~= "hose"
		if nozzle then
			local from = nozzle.WorldPosition
			local distance = (hit - from).Magnitude
			if distance > 0.05 then
				local axis = (hit - from):Cross(Vector3.yAxis)
				local side = if axis.Magnitude > 0.001 then axis.Unit else Vector3.xAxis
				for i, segment in self.jetBody do
					local offset = (i - 4) / 3
					local width = if i == 4 then 0.075 else 0.043
					local tip = from + side * offset * 0.035
					local target = hit + side * offset * math.max(0, r - width / 2)
					segment.Size = Vector3.new((target - tip).Magnitude, width, width)
					segment.CFrame = CFrame.lookAt(tip:Lerp(target, 0.5), target) * CFrame.Angles(0, math.pi / 2, 0)
				end
			end
			if distance > 0.05 then
				self.spout.WorldCFrame = CFrame.lookAt(from, hit)
				local half = math.deg(math.atan(r / distance))
				self.droplets.SpreadAngle = Vector2.new(half, half)
				self.droplets.Lifetime = NumberRange.new(distance / 36)
				self.droplets.Rate = 95
			end
		end
		if not self.spray.IsPlaying then self.spray:Play() end
		p = if shampoo then self.flakes else self.mist
		-- splashes all over the covered disc
		if now - self.lastEmit >= 0.04 then
			self.lastEmit = now
			p:Emit(2)
			for _ = 1, 4 do
				local angle, d = math.random() * 2 * math.pi, r * math.sqrt(math.random())
				self.hit.WorldPosition = hit + Vector3.new(math.cos(angle) * d, 0.05, math.sin(angle) * d)
				p:Emit(1)
			end
			self.hit.WorldPosition = hit + Vector3.yAxis * 0.03
		end
		self.stroking = true
		self.previous = hit
		return
	elseif stepId == "brush" then
		local l = math.clamp(load or 0, 0, 1)
		if moved and not self.scrub.IsPlaying then self.scrub:Play() end
		self.scrub.PlaybackSpeed = 0.85 + 0.5 * l -- the motor strains on thick dirt
		self.scrub.Volume = 0.55 + 0.45 * l
		-- foam bits fly off the rim, browner and more of them while dirt comes loose
		if now - self.lastEmit >= 0.04 then
			self.lastEmit = now
			local r = radius or 1
			self.flakes.Color = ColorSequence.new(Color3.fromRGB(250, 248, 240):Lerp(Color3.fromRGB(150, 122, 90), l))
			for _ = 1, 2 + math.floor(4 * l) do
				local angle = math.random() * 2 * math.pi
				self.hit.WorldPosition = hit + Vector3.new(math.cos(angle) * r, 0.15, math.sin(angle) * r)
				self.flakes:Emit(1)
			end
		end
		self.stroking = true
		self.previous = hit
		return
	else
		if not self.stroking then Sfx.play("squeegee", 0.8) end
		p = self.drops
	end
	self.stroking = true
	self.previous = hit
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
	self.previous = nil
end

-- A crust spot broke loose under the machine: a small dirt burst and a short squelch.
-- Dislodged mud follows the jet, then falls under gravity. Reuse the pooled drop emitter.
function StepFx.mud(self: StepFx, at: Vector3, direction: Vector3)
    local flat = Vector3.new(direction.X, 0, direction.Z)
    if flat.Magnitude < 0.001 then return end
    self.hit.WorldCFrame = CFrame.lookAt(at + Vector3.yAxis * 0.04, at + flat.Unit + Vector3.yAxis * 0.3)
    local mud = self.mudDrops
    mud.Lifetime = NumberRange.new(0.25, 0.45)
    mud.SpreadAngle = Vector2.new(45, 70)
    mud.Drag = 3
    mud.EmissionDirection = Enum.NormalId.Front
    mud.Speed = NumberRange.new(13, 26)
    mud.Acceleration = Vector3.new(0, -65, 0)
    mud:Emit(19)
end

function StepFx.pop(self: StepFx, at: Vector3)
	self.hit.WorldPosition = at + Vector3.yAxis * 0.2
	self.drops:Emit(14)
	Sfx.play("squeegee", 0.45, 1.8 + math.random() * 0.3)
end

function StepFx.stepDone(self: StepFx, _stepId: string, surface: BasePart?)
	Sfx.play("stepDone")
	self.flash.Adornee = surface
	self.flash.FillTransparency = 0.48
	Tweens:Create(self.flash, TweenInfo.new(0.18), { FillTransparency = 1 }):Play()
end

function StepFx.star(self: StepFx, n: number)
	Sfx.play("star", 1, 1 + 0.12 * n)
	self.sparkle:Emit(8)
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
	for _, instance in { self.hit, self.spout, self.flash, self.spray, self.scrub } do instance:Destroy() end
end

return StepFx
