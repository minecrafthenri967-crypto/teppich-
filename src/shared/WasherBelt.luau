--!strict
-- WasherBelt: the carpet washer's belt as pure geometry, shared by the server (carpet, bubbles) and the clients (slats).
-- Everything is in the machine's own frame (the same numbers the Blender model was built with): Vector2(y, z), y towards
-- the back of the machine, z up, in studs. The washer model carries an invisible part "BeltFrame" at the model's origin
-- whose axes are (X = width, Y = up, Z = front), so a frame-local point is (across, z, -y). The model may be scaled
-- (Model:ScaleTo): every function that places something takes that scale and multiplies all lengths by it.
local TweenService = game:GetService("TweenService")

local WasherBelt = {}

-- closed loop of the slat centre line: infeed slope, flat run, around the end roller, back under the bed
local LOOP = {
	Vector2.new(-9.0, 1.82), -- foot of the infeed slope
	Vector2.new(-5.0, 2.62), -- top of the slope, start of the flat run
	Vector2.new(1.7, 2.62), -- end of the flat run
	Vector2.new(1.7, 1.9), -- around the end roller
	Vector2.new(-9.0, 1.25), -- return run under the bed
}

-- the models in Workspace.IndustrialHallArea, in the order they are bought
WasherBelt.machines = { "CarpetWasher", "CarpetWasher2", "CarpetWasher3" }
WasherBelt.slatCount = 18
WasherBelt.slatSize = Vector3.new(15.2, 0.2, 0.8) -- across, thickness, along the belt
WasherBelt.speed = 1.0 -- studs per second: the carpet takes ~13 s from the infeed to the chute, a whole cycle ~16 s
WasherBelt.brushSpin = 3 -- rad/s, both rows
WasherBelt.carpetSize = Vector3.new(9, 0.12, 6) -- across, thickness, along the belt
WasherBelt.cleanLine = 1.6 -- machine y of the second brush row: a strip whose centre passes it is washed

-- the carpet's centre: laid on the infeed, over the flat run, across the tub, down the chute where it stays lying
-- (the last point keeps the carpet's leading edge on the chute, ~0.1 short of its end)
WasherBelt.carpetPath = {
	Vector2.new(-7.0, 2.38),
	Vector2.new(-5.0, 2.78),
	Vector2.new(1.7, 2.78),
	Vector2.new(2.6, 3.15), -- over the tub wall
	Vector2.new(5.5, 3.62),
}

local segmentLength: { number } = {}
local loopLength = 0
for i = 1, #LOOP do
	local length = (LOOP[i % #LOOP + 1] - LOOP[i]).Magnitude
	segmentLength[i] = length
	loopLength += length
end

function WasherBelt.loopLength(): number
	return loopLength
end

function WasherBelt.slatPitch(): number
	return loopLength / WasherBelt.slatCount
end

-- Point and unit tangent at arc length s along the loop (s wraps around).
function WasherBelt.sample(s: number): (Vector2, Vector2)
	s %= loopLength
	for i = 1, #LOOP do
		if s <= segmentLength[i] or i == #LOOP then
			local a, b = LOOP[i], LOOP[i % #LOOP + 1]
			local d = (b - a).Unit
			return a + d * math.min(s, segmentLength[i]), d
		end
		s -= segmentLength[i]
	end
	error("unreachable")
end

-- Total length and per-point arc length of a polyline.
function WasherBelt.pathLength(path: { Vector2 }): number
	local total = 0
	for i = 1, #path - 1 do
		total += (path[i + 1] - path[i]).Magnitude
	end
	return total
end

-- World point for a machine-space Vector2 (and an optional offset across the width).
function WasherBelt.toWorld(frame: CFrame, p: Vector2, across: number?, scale: number?): Vector3
	return frame:PointToWorldSpace(Vector3.new(across or 0, p.Y, -p.X) * (scale or 1))
end

function WasherBelt.dirToWorld(frame: CFrame, d: Vector2): Vector3
	return frame:VectorToWorldSpace(Vector3.new(0, d.Y, -d.X))
end

-- Orientation for something lying on the belt: its -Z axis runs along the belt's travel direction.
function WasherBelt.cframeAt(frame: CFrame, p: Vector2, tangent: Vector2, scale: number?): CFrame
	local position = WasherBelt.toWorld(frame, p, 0, scale)
	return CFrame.lookAt(position, position + WasherBelt.dirToWorld(frame, tangent))
end

-- The slats (one anchored Part each) in a Folder "BeltSlats" under `parent`, resting evenly along the loop.
function WasherBelt.buildSlats(frame: CFrame, parent: Instance, scale: number?): Folder
	local k0 = scale or 1
	local old = parent:FindFirstChild("BeltSlats")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "BeltSlats"
	local pitch = WasherBelt.slatPitch()
	for k = 1, WasherBelt.slatCount do
		local slat = Instance.new("Part")
		slat.Name = `Slat{k}`
		slat.Size = WasherBelt.slatSize * k0
		slat.Anchored = true
		slat.CanCollide = false
		slat.CanQuery = false
		slat.CanTouch = false
		slat.CastShadow = false
		slat.Material = Enum.Material.Plastic
		slat.Color = Color3.fromRGB(26, 122, 100)
		slat.TopSurface = Enum.SurfaceType.Studs -- classic Roblox studs, like the rest of the hall
		slat.BottomSurface = Enum.SurfaceType.Smooth
		local p, tangent = WasherBelt.sample((k - 1) * pitch)
		slat.CFrame = WasherBelt.cframeAt(frame, p, tangent, k0)
		slat.Parent = folder
	end
	folder.Parent = parent
	return folder
end

-- the stops of the carpet's way through the machine
function WasherBelt.stops(frame: CFrame, scale: number): { CFrame }
	local path, stops = WasherBelt.carpetPath, {}
	for i, p in path do
		stops[i] = WasherBelt.cframeAt(frame, p, (path[math.min(i + 1, #path)] - path[math.max(i - 1, 1)]).Unit, scale)
	end
	return stops
end

-- an invisible part that leads a carpet through the machine; Washer.client shows the rug on it
function WasherBelt.newCarpet(variant: number, scale: number): Part
	local base = Instance.new("Part")
	base.Name = "WashedCarpet"
	base.Size = WasherBelt.carpetSize * scale
	base.Transparency = 1
	base.Anchored = true
	base.CanCollide, base.CanQuery, base.CanTouch, base.CastShadow = false, false, false, false
	base:SetAttribute("CarpetVariant", variant)
	return base
end

-- Leads it from the infeed to the outlet, where it stays. Yields (~14 s).
function WasherBelt.ride(carpet: BasePart, frame: CFrame, scale: number)
	local path, stops = WasherBelt.carpetPath, WasherBelt.stops(frame, scale)
	carpet.CFrame = stops[1] * CFrame.new(0, 0.5 * scale, 0) -- set down from slightly above
	TweenService:Create(carpet, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { CFrame = stops[1] }):Play()
	task.wait(0.9) -- lying on the infeed while the belt spins up
	for i = 1, #path - 1 do
		if not carpet.Parent then return end
		local duration = (path[i + 1] - path[i]).Magnitude / WasherBelt.speed -- machine-space length and speed: scale cancels
		local tween = TweenService:Create(carpet, TweenInfo.new(duration, Enum.EasingStyle.Linear), { CFrame = stops[i + 1] })
		tween:Play()
		tween.Completed:Wait()
	end
end

return WasherBelt
