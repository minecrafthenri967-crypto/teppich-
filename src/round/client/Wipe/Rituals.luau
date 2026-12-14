--!strict
-- Unroll / roll-up of the carpet: a fabric roll moves over the carpet in sync with the renderer's reveal.
-- GUI X runs along the carpet's -Z (see WipeController uvOf), so reveal fraction f sits at local Z = (0.5 - f) * Size.Z.
local RunService = game:GetService("RunService")
local Tweens = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Sfx = require(script.Parent.Sfx)

local Rituals = {}

type Revealer = { setReveal: (any, number) -> () }

local ROLL_MIN, ROLL_MAX = 0.25, 0.65 -- roll diameter: empty core vs. the whole carpet rolled up

local function makeRoll(carpet: BasePart): Part
	local roll = Instance.new("Part")
	roll.Shape = Enum.PartType.Cylinder
	roll.Material = Enum.Material.Fabric
	roll.Color = Color3.fromRGB(241, 194, 110)
	roll.Anchored = true
	roll.CanCollide = false
	roll.CanQuery = false
	roll.CastShadow = false
	roll.Parent = workspace
	return roll
end

-- fraction 0 = rolled up at the +Z edge, 1 = fully unrolled (roll gone past the -Z edge)
local function place(roll: Part, carpet: BasePart, fraction: number)
	local d = ROLL_MAX - (ROLL_MAX - ROLL_MIN) * fraction
	roll.Size = Vector3.new(carpet.Size.X, d, d)
	roll.CFrame = carpet.CFrame * CFrame.new(0, carpet.Size.Y / 2 + d / 2, (0.5 - fraction) * carpet.Size.Z)
end

local function run(carpet: BasePart, renderer: Revealer, seconds: number, from: number, to: number): Part
	local roll = makeRoll(carpet)
	local t0 = os.clock()
	while true do
		local t = math.min(1, (os.clock() - t0) / math.max(seconds, 0.01))
		local f = from + (to - from) * t
		renderer:setReveal(f)
		place(roll, carpet, f)
		if t >= 1 then break end
		RunService.Heartbeat:Wait()
	end
	return roll
end

function Rituals.unroll(carpet: BasePart, renderer: Revealer, seconds: number)
	Sfx.play("unroll")
	run(carpet, renderer, seconds, 0, 1):Destroy()
end

-- yields for the roll-up only; the flight onto the pile runs on its own
function Rituals.rollUp(carpet: BasePart, renderer: Revealer, drop: BasePart, seconds: number)
	Sfx.play("rollUp")
	local roll = run(carpet, renderer, seconds, 1, 0)
	local flash = Instance.new("Highlight")
	flash.FillColor = Color3.new(1, 1, 1)
	flash.OutlineTransparency = 1
	flash.Parent = roll
	Tweens:Create(flash, TweenInfo.new(0.2), {FillTransparency = 1}):Play()
	Tweens:Create(roll, TweenInfo.new(0.55), {CFrame = drop.CFrame * CFrame.Angles(math.pi, 0, 0)}):Play()
	Debris:AddItem(roll, 0.55)
end

return Rituals
