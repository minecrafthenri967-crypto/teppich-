--!strict
-- Final art pass, run in Edit after Yard, Hall and Toon. Does not rebuild the map, move the
-- spawn, change triggers or touch Terrain. Rerunning this module only replaces the trim.
local Lighting = game:GetService("Lighting")
local Storage = game:GetService("ReplicatedStorage")
local rgb, M = Color3.fromHex, Enum.Material
local world = workspace :: any
local area = world.IndustrialHallArea

local function evening()
	Lighting.ClockTime, Lighting.GeographicLatitude = 15.9, 26
	Lighting.Brightness, Lighting.ExposureCompensation = 3.05, 0.07
	Lighting.Ambient, Lighting.OutdoorAmbient = rgb("777687"), rgb("9AA8B5")
	Lighting.EnvironmentDiffuseScale, Lighting.EnvironmentSpecularScale = 0.62, 0.48
	Lighting.GlobalShadows = true
	local grade = Lighting:FindFirstChild("TeppichColor") :: ColorCorrectionEffect
	grade.Saturation, grade.Contrast, grade.Brightness = 0.05, 0.14, 0
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	if bloom then bloom.Intensity, bloom.Threshold, bloom.Size = 0.13, 1.8, 18 end
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		atmosphere.Density, atmosphere.Haze, atmosphere.Glare = 0.36, 2.4, 0.4
		atmosphere.Color, atmosphere.Decay = rgb("FFAA78"), rgb("BE5F5A")
	end
	for _, d in world.Yard.Outside:GetDescendants() do
		if d.Name == "Puff" then d.Color = rgb("FFD3C4") end -- the clouds catch the evening light
	end
	for _, d in area.HallLamps:GetDescendants() do
		if d:IsA("SurfaceLight") then
			d.Brightness, d.Range, d.Color = 0.9, 32, rgb("FFF4E4")
		end
	end
end

-- Keep the model's original albedo for the simple renderer. All designs share the same two
-- maps (Roblox's Carpet normal + roughness), including the pile, washer and collection copies.
local function cloth(root: Instance, dirty: boolean)
	local n = 0
	for _, mesh in root:GetDescendants() do
		if not mesh:IsA("MeshPart") or mesh.TextureID == "" or mesh.Name=="Mountain_Core" then continue end
		local mat = mesh:FindFirstChildOfClass("SurfaceAppearance")
		if mat and mat.Name ~= "PileFabric" then continue end
		local fabric = mat or Instance.new("SurfaceAppearance")
		fabric.Name = "PileFabric"
		fabric.ColorMap = mesh.TextureID
		fabric.NormalMap = "rbxassetid://14108663154"
		fabric.RoughnessMap = "rbxassetid://14108663726"
		fabric.Color = if dirty then rgb("E6CEB6") else rgb("FFFFFF")
		fabric.Parent = mesh
		mesh.Reflectance = 0
		n += 1
	end
	return n
end

local function characters()
	for _, npc in {world.Opa, world.StoryStages.Stage4.Buergermeisterin, world.StoryStages.Stage5.Reporter} do
		local hair = {Brow=true, Moustache=true, SideHair=true, Hair=true}
		for _,p in npc:GetChildren() do
			if not p:IsA("BasePart") then continue end
			if p.Name=="Cap" or p.Name=="CapPeak" or p.Name=="Strap" or p.Name=="StrapBack" or p.Name=="Bib" or p.Name=="Pocket" or hair[p.Name] then
				p.Material = M.Fabric
			elseif p.Name=="LeftHand" or p.Name=="RightHand" then
				p.Color = npc.Head.Color
			elseif p.Name=="LeftFoot" or p.Name=="RightFoot" then
				p.Color = if npc.Name=="Reporter" then rgb("F1F4F7") else rgb("35243A")
			end
		end
	end
end

return function()
	evening()
	local count = cloth(Storage:WaitForChild("RugModels"),false)
	cloth(area.CarpetMountain,true)
	cloth(world.Hall.Pile,false)
	characters()
	require(script.Parent.Village)()
	require(script.Parent.Courtyard)()
	require(script.Parent.Workshop)()
	require(script.Parent.Polish)()
	-- trees, hills, fence and junk are far away: their shadows cost more than half of all shadow triangles and nobody misses them
	for _, name in { "Outside", "Fence", "Junk" } do
		for _, d in world.Yard[name]:GetDescendants() do
			if d:IsA("BasePart") then d.CastShadow = false end
		end
	end
	return string.format("%d designs, %d village, %d yard, %d hall details",count,
		#world.Yard.VillageDetail:GetDescendants(),#world.Yard.CourtyardDetail:GetDescendants(),#world.Hall.WorkshopDetail:GetDescendants())
end
