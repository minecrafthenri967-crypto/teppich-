--!strict
local RunService = game:GetService("RunService")
local Tweens = game:GetService("TweenService")
local Global = require(game.ReplicatedStorage.Shared.Config.Global)
local Sfx = require(script.Parent.Sfx)

local StepFx = {}
StepFx.__index = StepFx

local function attachment(carpet: BasePart, name: string): Attachment
	local a = Instance.new("Attachment")
	a.Name = name
	a.Parent = carpet
	return a
end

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

local function beam(parent: Attachment, width0: number, width1: number, color: Color3): Beam
	local b = Instance.new("Beam")
	b.FaceCamera = true
	b.Width0 = width0
	b.Width1 = width1
	b.Color = ColorSequence.new(color)
	b.Transparency = NumberSequence.new(0.18)
	b.Enabled = false
	b.Parent = parent
	return b
end

type State = {
	carpet: BasePart, hit: Attachment, left: Attachment, right: Attachment,
	jet: Beam, wave: Beam, mist: ParticleEmitter, flakes: ParticleEmitter,
	drops: ParticleEmitter, sparkle: ParticleEmitter, spray: AudioPlayer, scrub: AudioPlayer,
	rings: {ImageLabel}, flash: Highlight, heartbeat: RBXScriptConnection?,
	lastEmit: number, lastMove: number, previous: Vector3?, direction: Vector3,
}
export type StepFx = typeof(setmetatable({} :: State, StepFx))

function StepFx.new(carpet: BasePart): StepFx
	local hit = attachment(carpet, "WipeHit")
	local left = attachment(carpet, "FoamLeft")
	local right = attachment(carpet, "FoamRight")
	local jet = beam(hit, 0.05, 0.24, Color3.fromRGB(142, 223, 255))
	jet.Attachment1 = hit
	local wave = beam(hit, 0.12, 0.12, Color3.fromRGB(182, 149, 109))
	wave.Attachment0 = left
	wave.Attachment1 = right
	local flash = Instance.new("Highlight")
	flash.FillColor = Color3.new(1, 1, 1)
	flash.FillTransparency = 1
	flash.OutlineTransparency = 1
	flash.Parent = carpet
	local self: StepFx = setmetatable({
		carpet = carpet, hit = hit, left = left, right = right, jet = jet, wave = wave,
		mist = emitter(hit, "smoke_main", Color3.fromRGB(172, 224, 255), 0.22),
		flakes = emitter(hit, "smoke_main", Color3.fromRGB(255, 253, 242), 0.18),
		drops = emitter(hit, "smoke_main", Color3.fromRGB(117, 77, 42), 0.10),
		sparkle = emitter(hit, "sparkles_main", Color3.fromRGB(255, 214, 83), 0.36),
		spray = Sfx.loop("spray", 0.8), scrub = Sfx.loop("scrubLoop", 0.75),
		rings = {}, flash = flash, heartbeat = nil, previous = nil,
		lastEmit = -math.huge, lastMove = -math.huge, direction = carpet.CFrame.LookVector,
	}, StepFx)
	self.heartbeat = RunService.Heartbeat:Connect(function()
		if os.clock() - self.lastMove > 0.12 then
			if self.scrub.IsPlaying then self.scrub:Stop() end
			self.wave.Enabled = false
		end
	end)
	return self
end

function StepFx.release(self: StepFx)
	self.spray:Stop()
	self.scrub:Stop()
	self.jet.Enabled = false
	self.wave.Enabled = false
	self.previous = nil
end

function StepFx.press(self: StepFx, stepId: string)
	self:release()
	if stepId == "spray" then self.spray:Play() end
end

function StepFx.stroke(self: StepFx, stepId: string, hit: Vector3, moving: boolean, nozzle: Attachment?)
	local up = self.carpet.CFrame.UpVector
	local delta = hit - (self.previous or hit)
	local moved = moving and delta.Magnitude > 0.001
	local now = os.clock()
	if moved then
		self.lastMove = now
		self.direction = delta.Unit
	end
	local p: ParticleEmitter
	if stepId == "spray" then
		self.hit.WorldPosition = hit + up * 0.03
		self.jet.Attachment0 = nozzle
		self.jet.Enabled = nozzle ~= nil
		p = self.mist
	elseif stepId == "scrub" then
		self.hit.WorldPosition = hit + up * 0.16
		if moved and not self.scrub.IsPlaying then self.scrub:Play() end
		p = self.flakes
	else
		if not self.previous or not moving then Sfx.play("squeegee", 0.8) end
		local halfWidth = (Global.steps[3].radius or 1) * (self.carpet.Size.X + self.carpet.Size.Z) / (2 * Global.gridSize)
		local lip = hit + self.direction * 0.08 + up * 0.09
		local side = self.direction:Cross(up) * halfWidth
		self.left.WorldPosition = lip - side
		self.right.WorldPosition = lip + side
		self.hit.WorldPosition = lip + side * (math.random() * 2 - 1)
		self.wave.Enabled = moved
		p = self.drops
	end
	self.previous = hit
	if now - self.lastEmit >= 0.05 then
		self.lastEmit = now
		p:Emit(2)
	end
end

function StepFx.stepDone(self: StepFx, _stepId: string)
	Sfx.play("stepDone")
	self.flash.FillTransparency = 0.48
	Tweens:Create(self.flash, TweenInfo.new(0.18), {FillTransparency = 1}):Play()
end

function StepFx.star(self: StepFx, n: number)
	Sfx.play("star", 1, 1 + 0.12 * n)
	self.sparkle:Emit(8)
end

function StepFx.showMissed(self: StepFx, uvs: {Vector2})
	for _, ring in self.rings do ring:Destroy() end
	table.clear(self.rings)
	local surface = self.carpet:FindFirstChild("WipeSurface")
	if not surface then return end
	for _, uv in uvs do
		local ring = Instance.new("ImageLabel")
		ring.BackgroundTransparency = 1
		ring.Image = Global.uiImages.missRing
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Position = UDim2.fromScale(uv.X, uv.Y)
		ring.Size = UDim2.fromOffset(80, 80)
		ring.ZIndex = 5
		ring.Parent = surface
		Tweens:Create(ring, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{Size = UDim2.fromOffset(98, 98), ImageTransparency = 0.32}):Play()
		table.insert(self.rings, ring)
	end
end

function StepFx.destroy(self: StepFx)
	if self.heartbeat then self.heartbeat:Disconnect() end
	self:release()
	self:showMissed({})
	for _, instance in {self.hit, self.left, self.right, self.flash, self.spray, self.scrub} do instance:Destroy() end
end

return StepFx
