--!strict
-- WorldView: makes this player's progress visible in the world, all local to the client: bought machines at work (robots, washer and workers: World/Crew), the
-- dirty mountain sinks, the clean pile grows, other players' carpets lie on their stations.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local Types = require(Shared.Types)
local Economy = require(Shared.Economy)
local Map = require(Shared.Config.Map1)
local Catalog = require(Shared.Config.CarpetCatalog)
local Sfx = require(script.Parent.Parent.Wipe.Sfx)
local CarpetRoll = require(Shared.CarpetRoll)
local Crew = require(script.Parent.Crew)

local WorldView = {}
local player = Players.LocalPlayer

-- progress (carpets / goal) at which pile stage 1..5 appears
local PILE_STEPS = { 0.000001, 0.002, 0.03, 0.2, 0.6 }

local function findPart(parent: Instance, name: string): BasePart?
	local found = parent:FindFirstChild(name)
	return if found and found:IsA("BasePart") then found else nil
end

local mountainLeft = 1 -- visible share of the mountain, 1 .. 0
local finished = false -- nothing left to carry: the travelling machines are off

-- "bigger net / fork / claw": the carpets a machine carries grow with every level. The rolls stand on the fork (hang =
-- false) or hang below the drone and the claw (true).
local function cargoScaler(model: Model, parts: { BasePart }, hang: boolean): (number) -> ()
	local base: { { size: Vector3, offset: CFrame } } = {}
	local edge = if hang then -math.huge else math.huge
	local pivot = model:GetPivot()
	for i, part in parts do
		base[i] = { size = part.Size, offset = pivot:ToObjectSpace(part.CFrame) }
		local reach = part.Size.Y / 2
		edge = if hang then math.max(edge, base[i].offset.Y + reach) else math.min(edge, base[i].offset.Y - reach)
	end
	return function(level: number)
		local s = 1 + 0.12 * level
		for i, part in parts do
			local offset = base[i].offset
			part.Size = base[i].size * s
			part.CFrame = model:GetPivot() * (offset.Rotation + Vector3.new(offset.X * s, edge + (offset.Y - edge) * s, offset.Z))
		end
	end
end

-- machines that travel between the mountain and the hall; path(t) returns the frame and whether it carries carpets
local function travellers(template: Model, period: number, path: (number, number) -> (CFrame, boolean), hang: boolean, hum: string, horn: string?)
	local elapsed = 0
	type Rotor = { part: BasePart, offset: CFrame }
	local units: { { model: Model, cargo: { BasePart }, rotors: { Rotor }, loaded: boolean, near: boolean, grow: (number) -> () } } = {}
	local shownLoad = 0
	return function(count: number, load: number)
		for i = #units, count + 1, -1 do
			units[i].model:Destroy()
			units[i] = nil
		end
		for i = #units + 1, count do
			local model = template:Clone()
			model.Name = template.Name .. "Unterwegs"
			local cargo: { BasePart }, rotors: { Rotor } = {}, {}
			for _, d in model:GetDescendants() do
				if d.Name == "Cargo" and d:IsA("BasePart") then table.insert(cargo, d) end
				if d:IsA("BasePart") then
					d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
					if d.Name == "Rotor" then
						table.insert(rotors, {part = d, offset = model:GetPivot():ToObjectSpace(d.CFrame)})
					end
				end
			end
			model.Parent = workspace
			Sfx.hum(hum, model:FindFirstChildWhichIsA("BasePart", true) :: BasePart, 0.45, 48)
			units[i] = { model = model, cargo = cargo, rotors = rotors, loaded = true, near = false, grow = cargoScaler(model, cargo, hang) }
			units[i].grow(load)
		end
		if load ~= shownLoad then
			shownLoad = load
			for _, unit in units do unit.grow(load) end
		end
	end, function(dt: number, speed: number)
		elapsed += dt * math.min(speed, 3)
		for i, unit in units do
			local frame, loaded = path((elapsed / period + (i - 1) / math.max(#units, 1)) % 1, i)
			if finished then frame = CFrame.new(0, -400, 0) end
			unit.model:PivotTo(frame)
			-- the view would end up inside: then it is only a shadow (like the people, Puppet.fade)
			local camera = workspace.CurrentCamera
			local near = camera ~= nil and (camera.CFrame.Position - frame.Position).Magnitude < 5.5
			if near ~= unit.near then
				unit.near = near
				for _, d in unit.model:GetDescendants() do
					if d:IsA("BasePart") then d.LocalTransparencyModifier = if near then 0.85 else 0 end
				end
			end
			if loaded ~= unit.loaded then
				unit.loaded = loaded
				for _, part in unit.cargo do part.Transparency = if loaded then 0 else 1 end
				if horn and i == 1 and loaded and not finished then Sfx.at(horn :: string, unit.model:FindFirstChildWhichIsA("BasePart", true) :: BasePart, 0.35, 1, 55) end
			end
			for _, rotor in unit.rotors do rotor.part.CFrame = frame * rotor.offset * CFrame.Angles(0, elapsed * 35, 0) end
		end
	end
end

local function dronePath(p: number, i: number): (CFrame, boolean)
	-- Cross over the outdoor lights first, then descend below the lintel and pennants.
	local a = p * 2 * math.pi
	local z = -43 - 49 * math.cos(a)
	local descent = math.clamp((z + 70) / 17, 0, 1)
	local y = 10.45 + (6 + 17 * mountainLeft) * (1 - descent * descent * (3 - 2 * descent))
	local x = 200 + 3.2 * math.sin(a) + (i - 3.5) * 0.3
	local at = Vector3.new(x, y + math.sin(a * 6 + i) * 0.13, z)
	local heading = Vector3.new(3.2 * math.cos(a), 0, 49 * math.sin(a))
	return CFrame.lookAt(at, at + heading), p < 0.5
end

local function forkliftPath(p: number, _i: number): (CFrame, boolean)
	-- The left two thirds of the gate; the workers walk on the right (Crew). Turns just inside the gate and at the pile.
	local back = p >= 0.5
	local q = (p * 2) % 1
	local turn = math.clamp((q - 0.78) / 0.22, 0, 1) * math.pi
	local lane = if back then -1 else 1
	local along = math.min(q / 0.78, 1)
	local z = -57.5 + lane * ((along - 0.5) * 24 + 2.15 * math.sin(turn))
	local x = 198.3 + lane * 2.15 * math.cos(turn)
	local y = math.clamp((z + 50.78) / 5.84, 0, 1)
	local pitch = math.asin((math.clamp((z + 52.38) / 5.84, 0, 1) - math.clamp((z + 49.18) / 5.84, 0, 1)) / 3.2)
	local yaw = (if back then 0 else math.pi) - turn
	-- The body pivot is above the axle and slightly behind the wheelbase centre.
	return CFrame.new(x, y + 0.08 * (1 - y), z) * CFrame.Angles(-pitch, 0, 0)
		* CFrame.Angles(0, yaw, 0) * CFrame.new(0, 1.6, 0.6), not back
end

function WorldView.start()
	if not game:IsLoaded() then game.Loaded:Wait() end
	local hall = workspace:WaitForChild("Hall")
	local pile = hall:WaitForChild("Pile")
	local area = workspace:WaitForChild("IndustrialHallArea")
	local models = ReplicatedStorage:WaitForChild("HelperModels")

	local updateCrew = Crew.start(hall, area)
	local setDrones, moveDrones = travellers(models:WaitForChild("Drone") :: Model, 14, dronePath, true, "droneLoop")
	local setForklifts, moveForklifts = travellers(models:WaitForChild("Forklift") :: Model, 18, forkliftPath, false, "forkliftLoop", "forkliftBeep")

	-- The mountain sinks into the ground and moves towards the hall by the same share, so its foot stays where players pick up.
	local mountain = area:WaitForChild("CarpetMountain") :: Model
	local rest = mountain:GetPivot()
	local _, size = mountain:GetBoundingBox()
	local sunk, wanted = 0, 0
	local pickupRay = RaycastParams.new()
	pickupRay.FilterType = Enum.RaycastFilterType.Include
	pickupRay.FilterDescendantsInstances = { mountain }
	local function ease(x: number): number
		local u = math.clamp(x, 0, 1)
		return u * u * (3 - 2 * u)
	end

	-- One crane: lifts carpets from the slope, swings (attribute Swing: radians to the place where it drops them) and lets
	-- go. Returns update(on, load level) and move(dt, speed). number: from how many owned cranes on it stands there.
	local function crane(model: Model, number: number)
		local arm = model:WaitForChild("Arm") :: Model
		local rest, far = arm:GetPivot(), (model:GetAttribute("Swing") :: number?) or 1.32
		local trolley = arm:WaitForChild("Trolley") :: Model
		local grab = trolley:WaitForChild("Grab") :: Model
		local rope = trolley:WaitForChild("Rope") :: BasePart
		local cargo: { BasePart } = {}
		for _, d in (grab:WaitForChild("Carpets")):GetChildren() do
			if d:IsA("BasePart") then table.insert(cargo, d) end
		end
		local grow = cargoScaler(grab, cargo, true)
		local working, time, loaded, surface, nextSample = false, 0, false, 30, 0
		local sound: AudioPlayer? = nil
		if number > 1 then model.Parent = nil end
		return function(count: number, load: number)
			working = count >= number and not finished
			if number > 1 then model.Parent = if count >= number then workspace else nil end
			grow(load)
			if working and not sound then sound = Sfx.hum("craneLoop", arm:FindFirstChildWhichIsA("BasePart", true) :: BasePart, 0.6, 90) end
			if sound then sound.Volume = if working then 0.6 else 0 end
		end, function(dt: number, speed: number)
			if not working and time == 0 then return end
			time = if working then (time + dt * speed) % 15 else 0
			local t = time
			local swing = ease((t - 4.2) / 3.2) - ease((t - 11.6) / 3.4)
			local at = rest * CFrame.Angles(0, swing * far, 0)
			local block = at * CFrame.new(0, 0.9, -25 - 5 * swing)
			arm:PivotTo(at)
			trolley:PivotTo(block)
			-- Sample the outer slope directly below pickup so the claw stays above the actual pile.
			if t < 3.9 and (t >= nextSample or t < nextSample - 0.2) then
				nextSample = t + 0.2
				local hit = workspace:Raycast(block.Position, Vector3.new(0, -48, 0), pickupRay)
				surface = if hit then hit.Position.Y else 9
			end
			local pickup = ease((t - 0.25) / 1.65) - ease((t - 2.4) / 1.7)
			local drop = ease((t - 7.4) / 1.85) - ease((t - 9.55) / 1.9)
			local length = 4 + math.clamp(block.Position.Y - surface - 5.2, 0, 31) * pickup + 39.5 * drop
			rope.Size = Vector3.new(length - 0.5, 0.15, 0.15)
			rope.CFrame = block * CFrame.new(0, -length * 0.5 - 0.1, 0) * CFrame.Angles(0, 0, math.pi / 2)
			grab:PivotTo(block * CFrame.new(0, -length, 0))
			local holding = working and t >= 2.3 and t < 9.4
			if holding ~= loaded then
				loaded = holding
				for _, part in cargo do part.Transparency = if loaded then 0 else 1 end
			end
		end
	end
	local cranes: { { set: (number, number) -> (), move: (number, number) -> () } } = {}
	for i, name in { "ScrapCrane", "ScrapCrane2" } do
		local set, move = crane(workspace:WaitForChild(name) :: Model, i)
		cranes[i] = { set = set, move = move }
	end

	-- Grandma's red carpet sticks in the slope from a quarter of the million on (Grandpa sees it in the story) and sinks with
	-- the pile; as the very last one it lies at the foot, where carpets are picked up.
	local RED_FROM = 250_000
	local red = CarpetRoll.new(#Catalog, true, 5.4, 1.8)
	red.Name, red.Anchored = "OmasRolle", true
	local shine = Instance.new("Highlight")
	shine.FillTransparency, shine.OutlineColor = 1, Color3.fromRGB(255, 224, 96)
	shine.Enabled = false
	shine.Parent = red
	local slope = workspace:Raycast(Vector3.new(203, 31, -60), Vector3.new(0, 0, -70), pickupRay)
	local stuck = CFrame.new(if slope then slope.Position + Vector3.new(0, 0.35, 0.3) else Vector3.new(203, 31, -108)) * CFrame.Angles(0.2, 0.5, 0.42)
	local redPlace = "" -- "", "slope" or "foot"
	local function moveMountain()
		local shift = Vector3.new(0, -sunk * (size.Y + 1), sunk * size.Z / 2 * 0.95)
		mountain:PivotTo(rest + shift)
		if redPlace == "slope" then red.CFrame = stuck + shift end
	end
	local function showRed(state: Types.RunSnapshot)
		local place = if state.finished or state.carpets < RED_FROM then "" elseif state.last then "foot" else "slope"
		if place == "foot" and player:GetAttribute("CarpetState") ~= nil then place = "" end -- in the hands or at the station
		if place == redPlace then return end
		redPlace = place
		red.Parent = if place == "" then nil else workspace
		shine.Enabled = place == "foot"
		local foot = workspace:GetAttribute("CarpetPickupPoint")
		if place == "foot" and typeof(foot) == "Vector3" then red.CFrame = CFrame.new(foot + Vector3.new(0, 0.95, 0.4)) * CFrame.Angles(0, 0.35, 0) end
		if place == "slope" then moveMountain() end
	end

	local currentStage = -1
	local function showStage(progress: number)
		local stage = 0
		for i, step in PILE_STEPS do
			if progress >= step then stage = i end
		end
		if stage == currentStage then return end
		currentStage = stage
		for i = 1, 5 do
			local m = pile:FindFirstChild(`Stage{i}`)
			if m then Crew.setVisible(m, i == stage) end
		end
	end

	local speeds: { [string]: number } = {}
	Net.get("State").OnClientEvent:Connect(function(state: Types.RunSnapshot)
		for _, def in Map.helpers do speeds[def.id] = Economy.strength(Map, state.levels, def.id, "speed") end
		speeds.crane *= Economy.strength(Map, state.levels, "crane", "winch")
		finished = state.finished or state.last -- nothing left to fetch
		updateCrew(state)
		showRed(state)
		setDrones(state.helpers.drone.count, state.levels.drone.load)
		setForklifts(state.helpers.forklift.count, state.levels.forklift.load)
		for _, one in cranes do one.set(state.helpers.crane.count, state.levels.crane.load) end
		player:SetAttribute("WasherOwned", state.helpers.washer.count) -- both read by Washer.client
		player:SetAttribute("WasherOn", state.fed.washer > 0)
		local progress = state.carpets / state.goal
		showStage(progress)
		wanted = if state.finished or state.last then 1 else (1 - (1 - progress) ^ 0.55) * 0.97 -- a pile is widest at the bottom: it sinks slowly at first and stays in sight until the end
		mountainLeft = 1 - wanted
		-- a new mountain stands there at once
		if state.carpets == 0 and sunk > 0.5 then sunk = 0; moveMountain() end
	end)

	local rugModels = ReplicatedStorage:WaitForChild("RugModels")

	-- other players' carpets: a flat rug while they are cleaning
	local rugs: { [Instance]: { part: Model, variant: number } } = {}
	task.spawn(function()
		local stations = hall:WaitForChild("Stations")
		while true do
			for _, station in stations:GetChildren() do
				local owner = station:GetAttribute("OwnerUserId")
				local other = if type(owner) == "number" and owner ~= player.UserId then Players:GetPlayerByUserId(owner) else nil
				local variant = other and other:GetAttribute("CarpetState") == "placed" and other:GetAttribute("CarpetVariant")
				local old = rugs[station]
				if old and old.variant ~= variant then
					old.part:Destroy()
					rugs[station] = nil
				end
				local entry = if type(variant) == "number" then Catalog[variant] else nil
				local anchor = findPart(station, "Carpet")
				if entry and anchor and not rugs[station] then
					local source = rugModels:FindFirstChild(entry.name)
					if not source or not source:IsA("Model") then continue end
					local rug = source:Clone()
					rug:PivotTo(anchor.CFrame * CFrame.new(0, 0.14, 0))
					local fabric = rug:FindFirstChildWhichIsA("SurfaceAppearance", true)
					if fabric then fabric.Color = Color3.fromRGB(168, 128, 96) end -- still being cleaned
					rug.Parent = workspace
					rugs[station] = { part = rug, variant = variant :: number }
				end
			end
			task.wait(0.5)
		end
	end)

	local extras = workspace:FindFirstChild("PayoutExtras")
	local coin = extras and findPart(extras, "SpinCoin")
	RunService.Heartbeat:Connect(function(dt)
		local t = os.clock()
		moveDrones(dt, speeds.drone or 1)
		moveForklifts(dt, speeds.forklift or 1)
		for _, one in cranes do one.move(dt, speeds.crane or 1) end
		if coin then coin.CFrame = CFrame.new(coin.Position) * CFrame.Angles(0, t * 1.6, 0) end
		if math.abs(wanted - sunk) > 0.002 then
			sunk += (wanted - sunk) * math.min(1, dt * 0.8)
			moveMountain()
		end
	end)
end

return WorldView
