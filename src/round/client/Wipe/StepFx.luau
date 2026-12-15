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
	carpet: BasePart, hit: Attachment, jet: Beam, fan: Beam, spout: Attachment, droplets: ParticleEmitter,
	mist: ParticleEmitter, flakes: ParticleEmitter, drops: ParticleEmitter, sparkle: ParticleEmitter,
	spray: AudioPlayer, scrub: AudioPlayer,
	rings: { Part }, ringTweens: { Tween }, flash: Highlight, heartbeat: RBXScriptConnection?,
	lastEmit: number, lastMove: number, previous: Vector3?, stroking: boolean,
}
export type StepFx = typeof(setmetatable({} :: State, StepFx))

function StepFx.new(carpet: BasePart): StepFx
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
		carpet = carpet, hit = hit, jet = jet, fan = fan, spout = spout, droplets = droplets,
		mist = emitter(hit, "smoke_main", Color3.fromRGB(190, 232, 255), 0.45),
		flakes = emitter(hit, "smoke_main", Color3.fromRGB(255, 253, 242), 0.18),
		drops = emitter(hit, "smoke_main", Color3.fromRGB(117, 77, 42), 0.10),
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
	self.fan.Enabled = false
	self.droplets.Rate = 0
	self.previous = nil
	self.stroking = false
end

function StepFx.press(self: StepFx, stepId: string)
	self:release()
	if stepId == "hose" or stepId == "shampoo" then self.spray:Play() end
end

-- One working frame at the tool head `hit` (on the carpet surface). nozzle: the gun's nozzle for the spray;
-- radius: studs the spray covers around hit (the sim's effect radius).
function StepFx.stroke(self: StepFx, stepId: string, hit: Vector3, nozzle: Attachment?, radius: number?)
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
		self.jet.Width1 = 0.45 * r
		self.jet.Attachment0, self.fan.Attachment0 = nozzle, nozzle
		self.jet.Enabled, self.fan.Enabled = nozzle ~= nil, nozzle ~= nil
		if nozzle then
			local from = nozzle.WorldPosition
			local distance = (hit - from).Magnitude
			if distance > 0.05 then
				self.spout.WorldCFrame = CFrame.lookAt(from, hit)
				local half = math.deg(math.atan(r / distance))
				self.droplets.SpreadAngle = Vector2.new(half, half)
				self.droplets.Lifetime = NumberRange.new(distance / 36)
				self.droplets.Rate = 260
			end
		end
		if not self.spray.IsPlaying then self.spray:Play() end
		p = if shampoo then self.flakes else self.mist
		-- splashes all over the covered disc
		if now - self.lastEmit >= 0.04 then
			self.lastEmit = now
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
		self.hit.WorldPosition = hit + Vector3.yAxis * 0.2
		if moved and not self.scrub.IsPlaying then self.scrub:Play() end
		p = self.flakes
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
	self.fan.Enabled = false
	self.droplets.Rate = 0
	self.previous = nil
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
	self:release()
	self:showMissed({})
	for _, ring in self.rings do ring:Destroy() end
	for _, instance in { self.hit, self.spout, self.flash, self.spray, self.scrub } do instance:Destroy() end
end

return StepFx
