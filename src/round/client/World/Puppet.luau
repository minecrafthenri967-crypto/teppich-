--!strict
-- Puppet: makes a story character act. One looped animation is the base; poses, nodding while speaking and the face
-- are layered on top in PreSimulation, the way Roblox recommends for AnimationConstraint rigs. Local to this client.
local RunService = game:GetService("RunService")

local Puppet = {}
Puppet.__index = Puppet

-- Roblox' own R15 animations: they play in every game without uploading anything
local ANIMATIONS = {
	idle = "rbxassetid://507766388", walk = "rbxassetid://507777826", run = "rbxassetid://507767714",
	wave = "rbxassetid://507770239", cheer = "rbxassetid://507770677", laugh = "rbxassetid://507770818", dance = "rbxassetid://507771019", dance2 = "rbxassetid://507776043", dance3 = "rbxassetid://507777268",
}

-- faces for the moods of the lines (Config/Story, Config/Film): FaceControls that move the left and the right half alike.
-- A mood that is not listed keeps the face the character has at the moment.
type Face = { [string]: number }
local MOVES = { "LipCornerPuller", "LipCornerDown", "LipStretcher", "CheekRaiser", "InnerBrowRaiser", "OuterBrowRaiser", "BrowLowerer" }
local SMILE: Face = { LipCornerPuller = 1, CheekRaiser = 0.5, InnerBrowRaiser = 0.6, OuterBrowRaiser = 0.5 }
local FRIGHT: Face = { LipCornerDown = 0.7, LipStretcher = 0.6, InnerBrowRaiser = 1 }
local FROWN: Face = { LipCornerDown = 1, BrowLowerer = 1 }
local FACES: { [string]: Face } = {
	happy = SMILE, hello = SMILE, warm = SMILE, laugh = SMILE, cheer = SMILE, proud = SMILE, sing = SMILE, giggle = SMILE, relieved = SMILE,
	gasp = FRIGHT, nervous = FRIGHT, sad = FRIGHT, surprise = FRIGHT,
	grumpy = FROWN, suspicious = FROWN,
}

export type Pose = { [string]: CFrame } -- joint name (Neck, Waist, RightShoulder, ...) -> turn on top of the animation
type Fields = {
	model: Model, root: BasePart, lift: number, home: CFrame, joints: { [string]: AnimationConstraint }, animator: Animator?, face: FaceControls?,
	goal: Pose, current: Pose, pace: number, talkUntil: number, mood: string, said: string, look: Face, tracks: { [string]: AnimationTrack }, base: string, faded: boolean, connection: RBXScriptConnection?,
}
export type Puppet = typeof(setmetatable({} :: Fields, Puppet))

local function step(self: Puppet, dt: number)
	local animator = self.animator
	if not animator or animator.EvaluationThrottled then return end -- the animator did not write this frame: adding would pile up
	local now = os.clock()
	local talking = now < self.talkUntil
	for name, joint in self.joints do
		local goal = self.goal[name]
		local turn = self.current[name]
		if not goal and not turn and not (talking and name == "Neck") then continue end
		turn = (turn or CFrame.identity):Lerp(goal or CFrame.identity, 1 - math.exp(-dt * self.pace))
		self.current[name] = turn
		if talking and name == "Neck" then
			turn *= CFrame.Angles(math.sin(now * 15) * 0.07, math.sin(now * 5.3) * 0.08, math.sin(now * 8.1) * 0.06)
		end
		joint.Transform = turn * joint.Transform
	end
	local face = self.face
	if not face then return end
	face.JawDrop = if talking then 0.15 + 0.6 * math.abs(math.sin(now * 13)) else 0
	local wanted = (if talking then FACES[self.said] else nil) or FACES[self.mood]
	for _, name in MOVES do
		local value, goal = self.look[name] or 0, wanted[name] or 0
		if math.abs(goal - value) < 0.01 then continue end
		value += (goal - value) * (1 - math.exp(-dt * 14))
		self.look[name] = value;
		(face :: any)["Left" .. name], (face :: any)["Right" .. name] = value, value
	end
end

-- the rig must stand in the world with an anchored root; "home" is where it stands now
function Puppet.new(model: Model): Puppet
	local root = model:WaitForChild("HumanoidRootPart") :: BasePart
	local humanoid = model:WaitForChild("Humanoid") :: Humanoid
	local joints = {}
	for _, d in model:GetDescendants() do
		if d:IsA("AnimationConstraint") then joints[d.Name] = d end
	end
	local self: Puppet = setmetatable({
		model = model, root = root, lift = humanoid.HipHeight + root.Size.Y / 2, home = root.CFrame, joints = joints,
		animator = humanoid:FindFirstChildOfClass("Animator"), face = model:FindFirstChildWhichIsA("FaceControls", true),
		goal = {}, current = {}, pace = 12, talkUntil = 0, mood = "happy", said = "", look = {}, tracks = {}, base = "", faded = false,
	}, Puppet)
	self.connection = RunService.PreSimulation:Connect(function(dt) step(self, dt) end)
	self:loop("idle")
	return self
end

local function track(self: Puppet, name: string): AnimationTrack?
	local known = self.tracks[name]
	if known then return known end
	local animator = self.animator
	if not animator then return nil end
	local animation = Instance.new("Animation")
	animation.AnimationId = (ANIMATIONS :: any)[name]
	local ok, loaded = pcall(animator.LoadAnimation, animator, animation)
	if not ok then return nil end
	self.tracks[name] = loaded
	return loaded
end

-- the base movement: idle, walk, run or one of the dances
function Puppet.loop(self: Puppet, name: string, speed: number?)
	local new = track(self, name)
	if self.base ~= name then
		local old = self.tracks[self.base]
		if old then old:Stop(0.2) end
		self.base = name
		if new then
			new.Looped = true
			new.Priority = Enum.AnimationPriority.Idle
			new:Play(0.2)
		end
	end
	if new then new:AdjustSpeed(speed or 1) end
end

-- a gesture on top of the base movement: wave, cheer or laugh
function Puppet.gesture(self: Puppet, name: string)
	local new = track(self, name)
	if not new then return end
	new.Looped = false
	new.Priority = Enum.AnimationPriority.Action
	new:Play(0.15)
	task.delay(3, function() new:Stop(0.4) end)
end

-- turns joints away from the animation; joints that are left out go back to it. pace: how fast (1/s)
function Puppet.pose(self: Puppet, pose: Pose, pace: number?)
	self.goal, self.pace = pose, pace or 12
end

-- feet = the point on the ground, turned the way the character looks
function Puppet.stand(self: Puppet, feet: CFrame)
	self.root.CFrame = feet * CFrame.new(0, self.lift, 0)
end

-- mood: of the line that is shown; it stays in the face for these seconds
function Puppet.talk(self: Puppet, seconds: number, mood: string?)
	self.talkUntil, self.said = os.clock() + seconds, mood or ""
end

-- the face between the lines; one of FACES
function Puppet.feel(self: Puppet, mood: string)
	assert(FACES[mood], "Puppet.feel: this mood has no face")
	self.mood = mood
end

-- Nobody bumps into people here, so in first person the view can end up inside somebody: then he is only a shadow.
-- Returns whether he is; view: position of the camera, nil in a film
function Puppet.fade(self: Puppet, view: Vector3?): boolean
	local near = view ~= nil and ((self.root.Position - view) * Vector3.new(1, 0.5, 1)).Magnitude < 4
	if near ~= self.faded then
		self.faded = near
		for _, d in self.model:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then d.LocalTransparencyModifier = if near then 0.85 else 0 end
		end
	end
	return near
end

function Puppet.destroy(self: Puppet)
	if self.connection then self.connection:Disconnect() end
	self.model:Destroy()
end

-- back to the place and the manners of the normal game
function Puppet.goHome(self: Puppet)
	self.talkUntil = 0
	self:feel("happy")
	self:pose({})
	self:loop("idle")
	self.root.CFrame = self.home
end

return Puppet
