--!strict
-- Unroll / roll-up of the carpet: CarpetMesh bends around a real roll at the v = 0 edge (local -Z);
-- after the roll-up the roll flies onto the pile (Hall.PileDrop).
local RunService = game:GetService("RunService")
local Tweens = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Global = require(game.ReplicatedStorage.Shared.Config.Global)
local Sfx = require(script.Parent.Sfx)

local Rituals = {}

type Mesh = { setRoll: (any, number) -> (), part: (any) -> BasePart, origin: CFrame }

local CFG = Global.carpet
local ROLL_RADIUS = math.sqrt(0.15 ^ 2 + CFG.depth * CFG.thickness / math.pi) + CFG.thickness -- CarpetMesh spiral, fully rolled

local function run(mesh: Mesh, seconds: number, from: number, to: number)
	local t0 = os.clock()
	while true do
		local t = math.min(1, (os.clock() - t0) / math.max(seconds, 0.01))
		mesh:setRoll(from + (to - from) * (t * t * (3 - 2 * t)))
		if t >= 1 then break end
		RunService.Heartbeat:Wait()
	end
end

-- Shows the carpet again (after a roll-up hid it) and unrolls it. Yields.
function Rituals.unroll(mesh: Mesh, seconds: number)
	mesh:setRoll(0)
	mesh:part().LocalTransparencyModifier = 0
	Sfx.play("unroll")
	run(mesh, seconds, 0, 1)
end

-- Rolls the carpet up (yields), then a roll flies onto the pile while the carpet stays hidden.
function Rituals.rollUp(mesh: Mesh, drop: BasePart, seconds: number)
	Sfx.play("rollUp")
	run(mesh, seconds, 1, 0)
	local roll = Instance.new("Part")
	roll.Shape = Enum.PartType.Cylinder
	roll.Material = Enum.Material.Fabric
	roll.Color = Color3.fromRGB(74, 62, 52)
	roll.Anchored = true
	roll.CanCollide = false
	roll.CanQuery = false
	roll.CastShadow = false
	roll.Size = Vector3.new(CFG.width, 2 * ROLL_RADIUS, 2 * ROLL_RADIUS)
	roll.CFrame = mesh.origin * CFrame.new(0, ROLL_RADIUS, -CFG.depth / 2)
	roll.Parent = workspace
	mesh:part().LocalTransparencyModifier = 1
	local flash = Instance.new("Highlight")
	flash.FillColor = Color3.new(1, 1, 1)
	flash.OutlineTransparency = 1
	flash.Parent = roll
	Tweens:Create(flash, TweenInfo.new(0.2), { FillTransparency = 1 }):Play()
	Tweens:Create(roll, TweenInfo.new(0.55), { CFrame = drop.CFrame * CFrame.Angles(math.pi, 0, 0) }):Play()
	Debris:AddItem(roll, 0.55)
end

return Rituals
