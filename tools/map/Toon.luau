--!strict
-- Toon: puts the cartoon models (assets/blender/toon) into the place and gives the older models the same clean look.
-- Expects the three uploaded models in Workspace: ToonBerg (92530619960288), ToonWerkzeuge (128097661436914),
-- ToonTeppiche (82918151286290); they are taken apart and removed. The colour part can run again at any time.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kit = require(script.Parent.Kit)
local rgb = Kit.rgb
local M = Enum.Material
local world = workspace :: any

-- The importer turned every file by 180 degrees plus a small yaw. frame maps Blender (x, z, -y) to the world.
local function importFrame(part: BasePart, offset: Vector3): CFrame
	local turned = CFrame.new(part.Position) * part.CFrame.Rotation * CFrame.Angles(0, math.pi, 0)
	return turned * CFrame.new(-offset)
end

local function meshes(model: Instance): { [string]: MeshPart }
	local found = {}
	for _, d in model:GetDescendants() do
		if d:IsA("MeshPart") then found[d.Name] = d end
	end
	return found
end

-- one mesh as its own model; the model's pivot is the mesh's origin in Blender
local function single(part: MeshPart, origin: CFrame, name: string, parent: Instance): Model
	local copy = part:Clone()
	copy.Anchored, copy.CanCollide, copy.CanTouch, copy.CanQuery = true, false, false, false
	copy.Material = M.SmoothPlastic
	copy.Color = Color3.new(1, 1, 1)
	copy.PivotOffset = copy.CFrame:ToObjectSpace(origin)
	local model = Instance.new("Model")
	model.Name = name
	copy.Parent = model
	model.PrimaryPart = copy
	model:PivotTo(CFrame.identity)
	model.Parent = parent
	return model
end

local function rugs()
	local source = workspace:FindFirstChild("ToonTeppiche")
	if not source then return end
	local parts = meshes(source)
	local folder = Kit.folder(ReplicatedStorage, "RugModels")
	local names = {}
	for name in parts do table.insert(names, name) end
	table.sort(names)
	local frame = importFrame(parts["02_schachbrett"], Vector3.new(13, 0, 0))
	for i, name in names do
		local at = Vector3.new((i - 1) % 8 * 13, 0, (i - 1) // 8 * 10)
		single(parts[name], frame * CFrame.new(at), name, folder)
	end
	source:Destroy()
end

local function props()
	local source = workspace:FindFirstChild("ToonWerkzeuge")
	if not source then return end
	local parts = meshes(source)
	local folder = Kit.folder(ReplicatedStorage, "ToonModels")
	local reel = parts.HoseReel
	local frame = importFrame(reel, Vector3.new(30, reel.Size.Y / 2, 0))
	for i, name in { "Blaster", "Bucket", "Squeegee", "ScrubDisc", "ScrubTop", "HoseReel", "Robi", "MudBlob", "FoamPuff" } do
		single(parts[name], frame * CFrame.new((i - 1) * 6, 0, 0), name, folder)
	end
	local nozzle = Instance.new("Attachment") -- the water starts here
	nozzle.Name = "Nozzle"
	nozzle.Parent = folder.Blaster.PrimaryPart
	nozzle.WorldCFrame = folder.Blaster:GetPivot()
	folder.Squeegee:SetAttribute("FootprintLength", 3.8)
	source:Destroy()

	-- hose reel next to the first station
	local hall = world.Hall
	local old = hall.Props:FindFirstChild("hose_reel")
	if old then old:Destroy() end
	local model = folder.HoseReel:Clone()
	model.Name = "hose_reel"
	model:PivotTo(CFrame.new(210, 1, -30) * CFrame.Angles(0, math.rad(35), 0))
	model.Parent = hall.Props
	-- Robi on his podium (the client clones him for the working robots)
	local item = hall.Shop.Items.vacuumRobot
	local display = item:FindFirstChild("Display")
	if display then display:Destroy() end
	local robi = folder.Robi:Clone()
	robi.Name = "Display"
	robi:PivotTo(CFrame.new((item.Podium :: BasePart).Position + Vector3.new(-0.2, 0.62, 0)) * CFrame.Angles(0, -math.pi / 2, 0))
	robi.Parent = item
end

local function mountain()
	local source = workspace:FindFirstChild("ToonBerg")
	if not source then return end
	local parts = meshes(source)
	local area = world.IndustrialHallArea
	local old = area:FindFirstChild("CarpetMountain")
	local at = Vector3.new(196, 0, -114)
	if old then old:Destroy() end
	local model = Instance.new("Model")
	model.Name = "CarpetMountain"
	local core = parts.Mountain_Core
	local turn = CFrame.Angles(0, math.pi, 0)
	local origin = CFrame.new(core.Position - Vector3.yAxis * core.Size.Y / 2) * core.CFrame.Rotation * turn
	for name, part in parts do
		if string.match(name, "^Mountain_") then
			local copy = part:Clone()
			copy.Anchored = true
			copy.Material = M.SmoothPlastic
			copy.Color = Color3.new(1, 1, 1)
			copy.CollisionFidelity = if name == "Mountain_Core" then Enum.CollisionFidelity.Hull else Enum.CollisionFidelity.Box
			copy.CanCollide = name == "Mountain_Core" -- one simple hill to bump into instead of 200 rugs
			copy.CFrame = CFrame.new(at) * origin:ToObjectSpace(part.CFrame)
			copy.Parent = model
		end
	end
	model.WorldPivot = CFrame.new(at)
	model.Parent = area

	-- clean piles: same places and names as before
	local pile = world.Hall.Pile
	for i = 1, 5 do
		local stage = pile:FindFirstChild(`Stage{i}`)
		if stage then stage:Destroy() end
		local part = parts[`Pile_{i}`]:Clone()
		part.Anchored = true
		part.Material = M.SmoothPlastic
		part.Color = Color3.new(1, 1, 1)
		part.CFrame = CFrame.new(163, part.Size.Y / 2, -60)
		local wrap = Instance.new("Model")
		wrap.Name = `Stage{i}`
		part.Parent = wrap
		wrap.Parent = pile
	end
	source:Destroy()
end

-- the older meshes keep their shape and lose their stud and rust textures
local LOOK: { [string]: string } = {
	Hall_Windows = "FFFFFF", Hall_Steel = "3C8FA3", Hall_Hazard = "F7C416", Hall_Cladding = "4AA5CF", Hall_Doors = "FF9A3B",
	Hall_Ceiling = "F6E7C8", Hall_Grates = "4B5566", Hall_Roof = "E0533F", Hall_Floor = "E8C795", Hall_InnerWall = "BFE3EE",
	Hall_Plate = "C9D0D8", Hall_Marks = "FFF6E6", Hall_Concrete = "FFF1D8", Hall_Frame = "2F6E9C", Hall_Pipes = "FFC93C", Hall_Glass = "BFEBFA",
	Washer_Steel = "F4F1E8", Washer_Dark = "2F7E8C", Washer_BrushA = "FF8AB5", Washer_BrushB = "5AD1E6", Washer_Parts = "FFC93C", Washer_Hazard = "FFD54A",
	Bench_Wood = "E0A45C", Bench_Panel = "BFE3EE", Bench_Frame = "3E7BC4", Bench_Parts = "FFC93C",
}
local function restyle()
	for _, root in { world.IndustrialHallArea.IndustrialHall, world.IndustrialHallArea.CarpetWasher, world.IndustrialHallArea.UpgradeBench, world.Hall.Shop } do
		for _, d in root:GetDescendants() do
			if d:IsA("PackageLink") then
				d:Destroy()
			elseif d:IsA("MeshPart") and LOOK[d.Name] then
				d.TextureID = ""
				for _, child in d:GetChildren() do
					if child:IsA("SurfaceAppearance") then child:Destroy() end
				end
				d.Color = rgb(LOOK[d.Name])
				d.Material = M.SmoothPlastic
				d.Transparency = if d.Name == "Hall_Glass" then 0.55 else 0
			end
		end
	end
	local belt = world.IndustrialHallArea.CarpetWasher:FindFirstChild("BeltSlats")
	for i, slat in if belt then belt:GetChildren() else {} do
		if slat:IsA("BasePart") then
			slat.Color = if i % 2 == 0 then rgb("5BC15B") else rgb("8BE36A")
			slat.Material = M.SmoothPlastic
			if slat:IsA("MeshPart") then slat.TextureID = "" end
		end
	end
	for _, d in world.IndustrialHallArea.HallLamps:GetDescendants() do
		if d:IsA("BasePart") and d.Material ~= M.Neon then
			d.Material = M.SmoothPlastic
			d.Color = if d.Name == "Rod" then rgb("2E3340") elseif d.Name == "Cap" then rgb("FFF1D0") else rgb("E0533F")
		elseif d:IsA("SurfaceLight") then
			d.Brightness, d.Range = 0.7, 30
		end
	end
	-- photo-like materials do not fit the cartoon look
	local photo = { [M.Wood] = true, [M.WoodPlanks] = true, [M.Metal] = true, [M.DiamondPlate] = true, [M.Marble] = true, [M.Fabric] = true, [M.Concrete] = true, [M.Brick] = true, [M.CorrodedMetal] = true, [M.Slate] = true, [M.Asphalt] = true, [M.Plaster] = true, [M.Grass] = true, [M.Ground] = true }
	for _, d in workspace:GetDescendants() do
		if d:IsA("BasePart") and photo[d.Material] then d.Material = M.SmoothPlastic end
	end
	world.IndustrialHallArea:FindFirstChild("HallPlatform", true).Color = rgb("D8B27E") -- sandy yard
	-- robot rugs become simple round mats
	local spots = world.Hall.HelperSpots
	for _, spot in spots:GetChildren() do
		local cf = (spot :: Model):GetBoundingBox()
		for _, d in spot:GetDescendants() do
			if d:IsA("BasePart") then d:Destroy() end
		end
		for ring, look in { { 4.6, "2F7E8C" }, { 4.1, "FFF1D0" }, { 3.1, "5CC3EC" }, { 1.8, "FFF1D0" } } :: { any } do
			Kit.cyl(spot, "Mat", look[1], 0.08 + ring * 0.02, CFrame.new(cf.X, 1.03 + ring * 0.012, cf.Z), { color = rgb(look[2]), collide = false, shadow = false })
		end
	end
end

return function(): string
	rugs()
	props()
	mountain()
	restyle()
	local cf, size = world.IndustrialHallArea.CarpetMountain:GetBoundingBox()
	return `rugs {#ReplicatedStorage.RugModels:GetChildren()}, models {#ReplicatedStorage.ToonModels:GetChildren()}, mountain {cf.Position} {size}`
end
