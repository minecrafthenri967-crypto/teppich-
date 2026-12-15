--!strict
-- StepFx: per-step effects of the carpet flow: water / shampoo jet (Beam from the gun's nozzle), mist,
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
	carpet: BasePart, hit: Attachment, jet: Beam,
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
	local jet = Instance.new("Beam")
	jet.FaceCamera = true
	jet.Width0, jet.Width1 = 0.06, 0.3
	jet.Color = ColorSequence.new(Color3.fromRGB(142, 223, 255))
	jet.Transparency = NumberSequence.new(0.18)
	jet.LightEmission = 0.3
	jet.Enabled = false
	jet.Attachment1 = hit
	jet.Parent = hit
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
		carpet = carpet, hit = hit, jet = jet,
		mist = emitter(hit, "smoke_main", Color3.fromRGB(172, 224, 255), 0.22),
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
	self.previous = nil
	self.stroking = false
end

function StepFx.press(self: StepFx, stepId: string)
	self:release()
	if stepId == "hose" or stepId == "shampoo" then self.spray:Play() end
end

-- One working frame at the tool head `hit` (on the carpet surface). nozzle: the gun's nozzle for the jet.
function StepFx.stroke(self: StepFx, stepId: string, hit: Vector3, nozzle: Attachment?)
	local delta = hit - (self.previous or hit)
	local moved = self.previous ~= nil and delta.Magnitude > 0.001
	local now = os.clock()
	if moved then self.lastMove = now end
	self.hit.WorldPosition = hit + Vector3.yAxis * 0.03
	local p: ParticleEmitter
	if stepId == "hose" or stepId == "shampoo" then
		local shampoo = stepId == "shampoo"
		self.jet.Color = ColorSequence.new(if shampoo then Color3.fromRGB(255, 255, 250) else Color3.fromRGB(142, 223, 255))
		self.jet.Width1 = if shampoo then 0.45 else 0.3
		self.jet.Attachment0 = nozzle
		self.jet.Enabled = nozzle ~= nil
		if not self.spray.IsPlaying then self.spray:Play() end
		p = if shampoo then self.flakes else self.mist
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
	for _, instance in { self.hit, self.flash, self.spray, self.scrub } do instance:Destroy() end
end

return StepFx
