--!strict
-- Dance: Grandpa and Grandma on the wedding carpet. First a waltz with real steps, a turn under the arm and a rise on every
-- bar; then the light changes and both let loose. Everything follows the beat of the music. Local to this client.
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local Puppet = require(script.Parent.Puppet)
local Juice = require(script.Parent.Parent.Hud.Juice)
local Ui = require(script.Parent.Parent.Hud.Ui)

local V, C, R = Vector3.new, CFrame.new, CFrame.Angles
local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi
local WALTZ_BEATS, PARTY_BEATS = 96.5 / 60, 116.5 / 60 -- beats per second of musicWaltz and musicMain2
local APART = 1.12 -- half the distance between the two

local Dance = {}
type Pose = Puppet.Pose

local function ease(x: number): number
	local u = math.clamp(x, 0, 1)
	return u * u * (3 - 2 * u)
end

---------------------------------------------------------------------------------------------------- waltz

-- one leg steps, the other one carries; swing 0..1..0 over the beat, way: 1 forwards, -1 backwards
local function legs(pose: Pose, left: boolean, swing: number, way: number, dip: number)
	local free, firm = if left then "Left" else "Right", if left then "Right" else "Left"
	pose[free .. "Hip"] = R(rad(26 * way * swing + 10 * dip), 0, 0)
	pose[free .. "Knee"] = R(rad(-34 * swing - 16 * dip), 0, 0)
	pose[firm .. "Hip"] = R(rad(-9 * way * swing + 10 * dip), 0, 0)
	pose[firm .. "Knee"] = R(rad(-16 * dip), 0, 0)
end

-- beat: counted from the start of the waltz. Every eight bars: five of turning, two for the turn under his arm, one to
-- come back together.
function Dance.waltz(opa: Puppet.Puppet, oma: Puppet.Puppet, middle: Vector3, beat: number)
	local whole, part = math.floor(beat), beat % 1
	local step = whole + ease(part * 1.3) -- moves on the beat and rests before the next one
	local count, bar = whole % 3, whole // 3 % 8
	local swing = sin(ease(part * 1.15) * pi)
	-- down on one, up on two and three
	local inBar = (beat % 3) / 3
	local dip, rise = math.max(0, cos(inBar * 2 * pi)), math.max(0, -cos(inBar * 2 * pi))

	local away = step * rad(13) -- both travel around the carpet
	local at = middle + V(cos(away) * 2.9, 0, sin(away) * 1.8)
	local heading = step * rad(60) -- one full turn in two bars
	local out = V(cos(heading), 0, sin(heading))
	local sway = sin((beat / 3) * 2 * pi) * 0.06

	local under = if bar == 5 or bar == 6 then ease((beat % 24 - 15) / 0.8) * (1 - ease((beat % 24 - 20.2) / 0.8)) else 0
	local spin = ease((beat % 24 - 15.8) / 4.4) * 2 * pi * 2 -- two turns under the arm
	if beat % 24 < 15.8 or beat % 24 > 20.2 then spin = 0 end
	local apart = APART + 0.55 * under
	local lift = V(0, 0.12 * rise - 0.1 * dip, 0)

	local lead: Pose, follow: Pose = {}, {}
	-- the joined hands: his left and her right, stretched out to the side; his right hand on her back, hers on his shoulder
	lead.LeftShoulder = R(rad(30), 0, rad(-50)):Lerp(R(rad(168), 0, rad(-4)), under)
	lead.LeftElbow = R(rad(26), 0, 0):Lerp(R(rad(12), 0, 0), under)
	lead.RightShoulder = R(rad(42), rad(20), rad(6)):Lerp(R(rad(-20), 0, rad(26)), under)
	lead.RightElbow = R(rad(52), 0, 0):Lerp(R(rad(70), 0, 0), under)
	follow.RightShoulder = R(rad(30), 0, rad(50)):Lerp(R(rad(172), 0, rad(8)), under)
	follow.RightElbow = R(rad(26), 0, 0):Lerp(R(rad(8), 0, 0), under)
	follow.LeftShoulder = R(rad(62), rad(-14), rad(-4)):Lerp(R(rad(8), 0, rad(-52)), under)
	follow.LeftElbow = R(rad(30), 0, 0):Lerp(R(rad(20), 0, 0), under)
	lead.Neck, follow.Neck = R(rad(-6), rad(14), rad(4)), R(rad(4), rad(16), rad(-7))
	lead.Waist, follow.Waist = R(0, 0, sway), R(rad(5) * (1 - under), 0, -sway)
	local left = whole % 2 == 0
	legs(lead, left, swing, if count == 0 then 1 else 0.45, dip)
	legs(follow, not left, swing, if count == 0 then -1 else -0.45, dip)
	opa:pose(lead, 26)
	oma:pose(follow, 26)
	opa:stand(CFrame.lookAt(at - out * apart + lift, at + lift) * R(0, 0, sway))
	oma:stand(CFrame.lookAt(at + out * apart + lift, at + lift) * R(0, spin, -sway))
end

---------------------------------------------------------------------------------------------------- party

local CHEER: Pose = { RightShoulder = R(rad(165), 0, rad(22)), LeftShoulder = R(rad(165), 0, rad(-22)), Neck = R(rad(12), 0, 0) }
local POINT: Pose = { RightShoulder = R(rad(150), 0, rad(48)), LeftShoulder = R(rad(-18), 0, rad(-40)), LeftElbow = R(rad(80), 0, rad(30)), Neck = R(rad(10), rad(-24), 0) }

-- Sixteen beats, again and again: two moves together, his solo, her solo, then both jump. front: where the audience is
function Dance.party(opa: Puppet.Puppet, oma: Puppet.Puppet, middle: Vector3, front: Vector3, beat: number)
	local phrase, inPhrase = beat // 4 % 5, beat % 4
	local side = front:Cross(Vector3.yAxis)
	local hop = math.abs(sin(beat * pi))
	local function put(who: Puppet.Puppet, x: number, forward: number, up: number, turn: number)
		local at = middle + side * x + front * forward + V(0, up, 0)
		who:stand(CFrame.lookAt(at, at + front) * R(0, turn, 0))
	end
	local gap = 2.1
	if phrase == 0 then
		opa:loop("dance", 1.1); oma:loop("dance", 1.1)
		opa:pose({}); oma:pose({})
		put(opa, -gap, 0, hop * 0.1, 0); put(oma, gap, 0, hop * 0.1, 0)
	elseif phrase == 1 then -- they change places
		local s = ease(inPhrase / 3.4)
		opa:loop("dance2", 1.1); oma:loop("dance2", 1.1)
		put(opa, -gap + 2 * gap * s, sin(s * pi) * 1.5, hop * 0.1, s * 2 * pi)
		put(oma, gap - 2 * gap * s, -sin(s * pi) * 1.5, hop * 0.1, -s * 2 * pi)
	elseif phrase == 2 then -- Grandpa spins in front, Grandma claps along
		opa:loop("idle"); oma:loop("dance3", 1.1)
		opa:pose(if inPhrase < 3 then CHEER else POINT, 14); oma:pose({})
		put(opa, gap * 0.4, 1.4, 0, ease(inPhrase / 3) * 6 * pi)
		put(oma, -gap, -0.6, hop * 0.12, -0.35)
	elseif phrase == 3 then
		opa:loop("dance3", 1.1); oma:loop("idle")
		opa:pose({}); oma:pose(if inPhrase < 3 then CHEER else POINT, 14)
		put(opa, gap, -0.6, hop * 0.12, 0.35)
		put(oma, -gap * 0.4, 1.4, 0, -ease(inPhrase / 3) * 6 * pi)
	else
		local jump = hop * 1.3
		local pose = table.clone(CHEER) :: Pose
		legs(pose, true, 0, 1, 1 - hop)
		opa:loop("idle"); oma:loop("idle")
		opa:pose(pose, 24); oma:pose(pose, 24)
		put(opa, -gap * 0.75, 0.4, jump, 0.12); put(oma, gap * 0.75, 0.4, jump, -0.12)
	end
end

---------------------------------------------------------------------------------------------------- light

-- evening light with coloured spots that walk around the carpet; returns update(beat) and off()
local function disco(stage: Instance, middle: Vector3): ((number) -> (), () -> ())
	local folder = Instance.new("Folder")
	folder.Name = "LocalDisco"
	local COLORS = Ui.party
	local function ball(size: number, at: Vector3, color: Color3, material: Enum.Material): Part
		local p = Instance.new("Part")
		p.Shape, p.Size, p.Position, p.Color, p.Material = Enum.PartType.Ball, Vector3.one * size, at, color, material
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Parent = folder
		return p
	end
	local mirror = ball(3, middle + V(0, 13, 0), Color3.fromRGB(215, 225, 255), Enum.Material.Foil)
	mirror.Reflectance = 0.5
	local spots: { { from: Attachment, to: Attachment, spot: Part } } = {}
	for i, color in COLORS do
		local pool = ball(1, middle, color, Enum.Material.Neon) -- a round patch of light on the carpet
		pool.Shape, pool.Size, pool.Transparency = Enum.PartType.Cylinder, V(0.05, 3.2, 3.2), 0.55
		local from, to = Instance.new("Attachment"), Instance.new("Attachment")
		from.Parent, to.Parent = mirror, pool
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = from, to
		beam.Width0, beam.Width1, beam.FaceCamera, beam.Segments = 0.25, 3, true, 1
		beam.Color, beam.LightEmission, beam.LightInfluence = ColorSequence.new(color), 1, 0
		beam.Transparency = NumberSequence.new(0.55, 0.88)
		beam.Parent = pool
		spots[i] = { from = from, to = to, spot = pool }
	end
	folder.Parent = workspace
	local night = Instance.new("ColorCorrectionEffect")
	night.Name = "DiscoNight"
	night.Parent = Lighting
	TweenService:Create(night, TweenInfo.new(0.6), { Brightness = -0.13, Contrast = 0.12, Saturation = 0.15 }):Play()
	local lamps: { { part: BasePart, color: Color3 } } = {}
	for _, d in stage:GetChildren() do
		if d.Name == "PillarLight" and d:IsA("BasePart") then table.insert(lamps, { part = d, color = d.Color }) end
	end
	return function(beat: number)
		mirror.CFrame = C(mirror.Position) * R(0, beat * 0.4, 0)
		for i, one in spots do
			local a = beat * 0.32 + i / #spots * 2 * pi
			local reach = 4.6 + 2.2 * sin(beat * 0.55 + i * 1.7)
			one.spot.CFrame = C(middle + V(cos(a) * reach * 1.15, 0.08, sin(a) * reach * 0.85)) * R(0, 0, pi / 2)
		end
		for i, lamp in lamps do
			lamp.part.Color = COLORS[(i + math.floor(beat)) % #COLORS + 1] -- the lamps chase each other around the stage
		end
	end, function()
		folder:Destroy()
		TweenService:Create(night, TweenInfo.new(0.6), { Brightness = 0, Contrast = 0, Saturation = 0 }):Play()
		task.delay(0.7, function() night:Destroy() end)
		for _, lamp in lamps do lamp.part.Color = lamp.color end
	end
end

---------------------------------------------------------------------------------------------------- the couple

local running: RBXScriptConnection? = nil
local lightsOff: (() -> ())? = nil

function Dance.stop()
	if running then running:Disconnect() end
	if lightsOff then lightsOff() end
	running, lightsOff = nil, nil
end

function Dance.isRunning(): boolean
	return running ~= nil
end

-- yields nothing; the couple waltzes until stop() or startParty()
function Dance.startWaltz(opa: Puppet.Puppet, oma: Puppet.Puppet, middle: Vector3)
	Dance.stop()
	opa:loop("idle")
	oma:loop("idle")
	local began = os.clock()
	running = RunService.Heartbeat:Connect(function() Dance.waltz(opa, oma, middle, (os.clock() - began) * WALTZ_BEATS) end)
end

function Dance.startParty(opa: Puppet.Puppet, oma: Puppet.Puppet, stage: Instance, middle: Vector3, front: Vector3)
	Dance.stop()
	local light, off = disco(stage, middle)
	lightsOff = off
	local began, lastJump = os.clock(), -1
	running = RunService.Heartbeat:Connect(function()
		local beat = (os.clock() - began) * PARTY_BEATS
		Dance.party(opa, oma, middle, front, beat)
		light(beat)
		local round = beat // 20
		if beat // 4 % 5 == 4 and round ~= lastJump and round < 2 and not GuiService.ReducedMotionEnabled then -- confetti for the first jumps, not all evening
			lastJump = round
			Juice.confetti(70)
		end
	end)
end

return Dance
