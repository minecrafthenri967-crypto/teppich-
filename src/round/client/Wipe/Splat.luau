--!strict
-- Splat: round 3D drops (water, mud, foam) that fly in an arc and shrink away. One shared pool, no physics.
local RunService = game:GetService("RunService")

local Splat = {}

local COUNT, GRAVITY = 150, -46
local PARK = CFrame.new(0, -500, 0)
type Drop = { part: Part, at: Vector3, velocity: Vector3, size: number, age: number, life: number, floor: number }

local drops: { Drop } = {}
local nextDrop = 1
local alive = 0

local function build()
	local folder = Instance.new("Folder")
	folder.Name = "Splats"
	for i = 1, COUNT do
		local part = Instance.new("Part")
		part.Shape = Enum.PartType.Ball
		part.Material = Enum.Material.SmoothPlastic
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		part.CFrame = PARK
		part.Parent = folder
		drops[i] = { part = part, at = Vector3.zero, velocity = Vector3.zero, size = 0, age = 1, life = 0, floor = 0 }
	end
	folder.Parent = workspace
	RunService.Heartbeat:Connect(function(dt)
		if alive == 0 then return end
		alive = 0
		for _, drop in drops do
			if drop.age >= drop.life then continue end
			alive += 1
			drop.age += dt
			drop.velocity += Vector3.yAxis * GRAVITY * dt
			drop.at += drop.velocity * dt
			if drop.at.Y < drop.floor then -- lands: stays as a flat dot for a moment
				drop.at = Vector3.new(drop.at.X, drop.floor, drop.at.Z)
				drop.velocity = Vector3.zero
			end
			if drop.age >= drop.life then
				drop.part.CFrame = PARK
			else
				local s = drop.size * math.min(1, (1 - drop.age / drop.life) * 2.2)
				drop.part.Size = Vector3.one * math.max(0.05, s)
				drop.part.CFrame = CFrame.new(drop.at)
			end
		end
	end)
end

-- count drops from a point; direction gives the main way, spread (0..1) how far they scatter
function Splat.burst(at: Vector3, direction: Vector3, spread: number, color: Color3, count: number, size: number, speed: number)
	if #drops == 0 then build() end
	for _ = 1, count do
		local drop = drops[nextDrop]
		nextDrop = nextDrop % COUNT + 1
		local angle = math.random() * 2 * math.pi
		local side = Vector3.new(math.cos(angle), 0, math.sin(angle)) * math.random()
		drop.at = at + side * 0.2
		drop.velocity = (direction * (1 - spread) + side * spread + Vector3.yAxis * (0.45 + math.random() * 0.5)) * speed * (0.6 + math.random() * 0.7)
		drop.size = size * (0.6 + math.random() * 0.8)
		drop.age, drop.life = 0, 0.32 + math.random() * 0.28
		drop.floor = at.Y - 0.1
		drop.part.Color = color
	end
	alive = math.max(alive, 1)
end

return Splat
