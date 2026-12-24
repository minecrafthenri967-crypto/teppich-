--!strict
-- Hall: equips the industrial hall (stations, wall shop, machine podiums, robot spots, pile, stand),
-- places the story characters and the decorations that the story unlocks (Workspace.StoryStages.Stage1..6).
-- Safe to run again: moves the existing pieces to fixed places and rebuilds everything it created.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kit = require(script.Parent.Kit)
local Figures = require(script.Parent.Figures)
local rgb = Kit.rgb
local M = Enum.Material
local FLOOR = 1
local world = workspace :: any

local function yaw(degrees: number): CFrame
	return CFrame.Angles(0, math.rad(degrees), 0)
end

-- puts the bounding box of a model onto cf (cf.Y = underside)
local function stand(model: Model, cf: CFrame)
	local box, size = model:GetBoundingBox()
	model:PivotTo(cf * CFrame.new(0, size.Y / 2, 0) * box:ToObjectSpace(model:GetPivot()))
end

local function stations()
	local hall = world.Hall
	local decor = Kit.folder(hall, "StationDecor")
	for i = 1, 4 do
		local carpet = hall.Stations[`Station{i}`].Carpet :: BasePart
		local at = Vector3.new(199.95, 1.075, -23.43 + (i - 1) * 15.4)
		carpet.CFrame = CFrame.new(at) * yaw(90)
		hall.Stations[`Station{i}`]:SetAttribute("OwnerUserId", nil)
		if i > 1 then -- the hall model has its own plate for the first station
			for ring, look in { { 11.6, 14.6, "4B5566" }, { 10.2, 13.2, "F7C416" }, { 9.4, 12.4, "F1EEE4" } } :: { any } do
				Kit.box(decor, "Plate", Vector3.new(look[1], 0.04 + ring * 0.02, look[2]), CFrame.new(at.X, 1.01, at.Z), { color = rgb(look[3]), collide = false, shadow = false })
			end
		end
		local number = Kit.box(decor, "Number", Vector3.new(2.4, 0.06, 2.4), CFrame.new(207.4, 1.03, at.Z), { color = rgb("2F5E8C"), collide = false, shadow = false })
		Kit.text(number, Enum.NormalId.Top, tostring(i), Color3.new(1, 1, 1), 40)
	end
	stand(hall.Props.hose_reel :: Model, CFrame.new(209.5, FLOOR, -29))
end

local function shop()
	local hall = world.Hall
	local items = hall.Shop.Items
	-- tools: the pegboard row on the east wall (z grows with the tool order)
	local board = hall.Shop.Pegboard :: Model
	if (items.deckBrush.Sign :: BasePart).Position.X < 100 then
		local shift = Vector3.new(220.2, FLOOR + 0.2, -21) - Vector3.new(31.5, 0.2, 1.75)
		board:PivotTo(board:GetPivot() + shift)
		for _, id in { "deckBrush", "powerBrush", "polisher", "rideOn" } do
			local item = items[id] :: Model
			item:PivotTo(item:GetPivot() + shift)
		end
	end
	-- machines: one podium each along the west wall, signs facing the middle of the hall
	local models = Kit.folder(ReplicatedStorage, "HelperModels")
	local drone, forklift = Figures.drone(models), Figures.forklift(models)
	local robot = items.vacuumRobot :: Model
	for _, id in { "washer", "drone", "forklift", "crane" } do
		local old = items:FindFirstChild(id)
		if old then old:Destroy() end
	end
	for i, id in { "vacuumRobot", "washer", "drone", "forklift", "crane" } do
		local item = if i == 1 then robot else robot:Clone()
		item.Name = id
		item:SetAttribute("ItemType", "helper")
		local at = Vector3.new(181.6, FLOOR, -24 + (i - 1) * 6.6)
		local podium = item:FindFirstChild("Podium") :: BasePart
		podium.CFrame = CFrame.new(at + Vector3.yAxis * 0.6) * CFrame.Angles(0, 0, math.pi / 2)
		podium.Color = ({ rgb("35B6C9"), rgb("5BA66B"), rgb("8C6BD1"), rgb("F2B632"), rgb("E9792B") })[i];
		(item:FindFirstChild("Sign") :: BasePart).CFrame = CFrame.lookAt(at + Vector3.new(2.1, 1.6, 0), at + Vector3.new(10, 1.6, 0));
		(item:FindFirstChild("PromptAnchor") :: BasePart).CFrame = CFrame.new(at + Vector3.new(1.5, 3, 0))
		local display = item:FindFirstChild("Display") :: Model
		if i > 1 then
			display:Destroy()
			local source: Model
			if id == "washer" then
				source = world.IndustrialHallArea.CarpetWasher:Clone()
				source:ScaleTo(source:GetScale() * 0.3)
				for _, name in { "BeltSlats", "PackageLink" } do
					local child = source:FindFirstChild(name)
					if child then child:Destroy() end
				end
			elseif id == "drone" then
				source = drone:Clone()
				source:ScaleTo(0.8)
			elseif id == "forklift" then
				source = forklift:Clone()
				source:ScaleTo(0.5)
			else
				source = Figures.crane(item, CFrame.new())
				source:ScaleTo(0.075)
			end
			source.Name = "Display"
			source.Parent = item
			display = source
			for _, d in display:GetDescendants() do
				if d:IsA("BasePart") then d.Anchored, d.CanCollide = true, false end
			end
		end
		stand(display, CFrame.new(at + Vector3.new(-0.3, 1.25, 0)) * yaw(-90))
		item.Parent = items
	end
	-- wall titles
	local signs = Kit.folder(hall, "ShopSigns")
	local a = Kit.box(signs, "Tools", Vector3.new(0.4, 2.2, 13), CFrame.new(215.9, 10.9, -15.5), { color = rgb("C8452F"), material = M.Wood })
	Kit.text(a, Enum.NormalId.Left, "WERKZEUGE", rgb("FFE9A8"), 40)
	local b = Kit.box(signs, "Machines", Vector3.new(0.4, 2.2, 16), CFrame.new(179.4, 7.6, -11), { color = rgb("2F5E8C"), material = M.Wood })
	Kit.text(b, Enum.NormalId.Right, "MASCHINEN", rgb("FFE9A8"), 40)
	-- robot rugs: in the back of both side lanes
	local n = 0
	for _, x in { 182.2, 188.6, 211.6, 218 } do
		for _, z in { 9.5, 15, 20.5 } do
			n += 1
			stand(hall.HelperSpots[`Spot{n}`] :: Model, CFrame.new(x, FLOOR, z) * yaw(90))
		end
	end
	-- the pile of clean carpets grows next to the entrance; the crane stands ready by the mountain
	for i = 1, 5 do
		stand(hall.Pile[`Stage{i}`] :: Model, CFrame.new(158, 0, -42)) -- beside the path from the gate
	end
	local crane = workspace:FindFirstChild("ScrapCrane")
	if crane then crane:Destroy() end
	Figures.crane(workspace, CFrame.new(249, 0, -118) * yaw(80)).Name = "ScrapCrane"
	hall.PileDrop.CFrame = CFrame.new(158, 14, -42)
end

-- where workers are hired: a podium like the machines' ones, on the other side of the hall next to the tools
local function hire()
	local items = world.Hall.Shop.Items
	local models = ReplicatedStorage:FindFirstChild("HelperModels") :: Folder
	for _, old in { items:FindFirstChild("worker"), models:FindFirstChild("Worker"), world.Hall.ShopSigns:FindFirstChild("Team") } do old:Destroy() end
	local worker = Figures.worker(models, CFrame.new())
	local item = items.vacuumRobot:Clone()
	item.Name = "worker"
	local at = Vector3.new(218.3, FLOOR, -1.5);
	(item.Podium :: BasePart).CFrame = CFrame.new(at + Vector3.yAxis * 0.6) * CFrame.Angles(0, 0, math.pi / 2);
	(item.Sign :: BasePart).CFrame = CFrame.lookAt(at + Vector3.new(-2.1, 1.6, 0), at + Vector3.new(-10, 1.6, 0));
	(item.PromptAnchor :: BasePart).CFrame = CFrame.new(at + Vector3.new(-1.5, 3, 0))
	item.Display:Destroy()
	local display = worker:Clone()
	display.Name = "Display"
	display:ScaleTo(0.8)
	for _, d in display:GetDescendants() do
		if d:IsA("BasePart") then d.Anchored, d.CanCollide = true, false end
	end
	display.Parent = item
	stand(display, CFrame.new(at + Vector3.new(0.2, 1.25, 0)) * yaw(90))
	item.Parent = items
	local sign = Kit.box(world.Hall.ShopSigns, "Team", Vector3.new(0.55, 1.6, 7), CFrame.new(220.4, 7.3, -1.5), { color = rgb("23855A"), material = M.Wood })
	Kit.text(sign, Enum.NormalId.Left, "TEAM", rgb("FFE9A8"), 40)
end

local function payout()
	local model = world.CarpetPayoutStand :: Model
	local box, size = model:GetBoundingBox()
	local target = CFrame.new(225, size.Y / 2, -65) * yaw(90) -- front (local -Z) looks at the path
	model:PivotTo(target * box:ToObjectSpace(model:GetPivot()))
	-- the FBX import lost its material colours: the mesh names end with the material
	local palette: { [string]: { any } } = {
		Edge = { "3B4552", M.Metal }, Silver = { "C9D0D8", M.Metal }, Steel = { "6F93A8", M.Metal }, Dark = { "2E3540", M.Metal },
		Top = { "D8C7A6", M.WoodPlanks }, Tan = { "C99B62", M.Wood }, Wood = { "8A5A35", M.Wood }, Grain = { "6B4226", M.Wood },
		Roof = { "C8452F", M.SmoothPlastic }, Paper = { "F3E7C9", M.SmoothPlastic }, Gold = { "F4C542", M.Metal },
		Green = { "4FAF6B", M.SmoothPlastic }, Red = { "D9583B", M.SmoothPlastic }, Ink = { "2A1C14", M.SmoothPlastic }, Bulb = { "FFE9A8", M.Neon },
	}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local look = palette[string.match(d.Name, "%- (%a+)$") or ""]
			if d.Name == "Stud roof - Top" then look = { "A93A28", M.SmoothPlastic } end
			if look then
				d.Color, d.Material = rgb(look[1]), look[2]
			end
			d.Anchored = true
			d.CanCollide = false
			if string.match(d.Name, "^Hanging fixtures %- %a+$") and (string.find(d.Name, "Ink") or string.find(d.Name, "Gold") or string.find(d.Name, "Tan")) then d.Transparency = 1 end -- symbols under the new sign
			if d.Name == "DROP-OFF /" or d.Name == "PAYOUT" then d.Transparency = 1 end -- replaced by a German sign
		end
	end
	local extra = Kit.folder(workspace, "PayoutExtras")
	-- one simple collider instead of 40 detailed meshes
	Kit.box(extra, "Collider", Vector3.new(size.Z * 0.62, 4, size.X * 0.96), CFrame.new(226, 2, -65), { color = Color3.new(), transparency = 1, shadow = false })
	local paper = model:FindFirstChild("Hanging fixtures - Paper", true) :: BasePart
	local board = Kit.box(extra, "Schild", Vector3.new(0.06, paper.Size.Y, paper.Size.X), CFrame.new(paper.Position + Vector3.new(-0.12, 0, 0)), { color = rgb("F3E7C9"), collide = false })
	Kit.text(board, Enum.NormalId.Left, "TEPPICH-ABGABE", rgb("4A2C1A"), 90)
	-- a big coin above the roof, visible from everywhere (the client spins it)
	local coin = Kit.cyl(extra, "SpinCoin", 4.4, 0.6, CFrame.new(225, 14, -65) * CFrame.Angles(0, 0, math.pi / 2), { color = rgb("FFC928"), material = M.Metal, collide = false })
	Kit.text(coin, Enum.NormalId.Right, "$", rgb("8A5A10"), 40)
	Kit.text(coin, Enum.NormalId.Left, "$", rgb("8A5A10"), 40)
end

local function lights(parent: Instance, a: Vector3, b: Vector3, sag: number)
	local count = math.floor((b - a).Magnitude / 3)
	local last = a
	for i = 1, count do
		local t = i / count
		local p = a:Lerp(b, t) - Vector3.yAxis * sag * 4 * t * (1 - t)
		Kit.bar(parent, "Cable", last, p, 0.08, { color = rgb("2C2F36"), collide = false, shadow = false })
		if i < count then
			Kit.ball(parent, "Bulb", 0.7, CFrame.new(p - Vector3.yAxis * 0.4), { color = rgb("FFBA5C"), material = M.Neon, collide = false, shadow = false })
		end
		last = p
	end
end

local function stages(): number
	local root = Kit.folder(workspace, "StoryStages")
	local s: { Folder } = {}
	for i = 1, 6 do s[i] = Kit.folder(root, `Stage{i}`) end

	-- 1: one string of lights on each side of the yard, the view of the mountain stays free
	local poles = { Vector3.new(178, 0, -74), Vector3.new(216, 0, -78) }
	for _, p in poles do
		Kit.cyl(s[1], "Pole", 0.5, 13, CFrame.new(p + Vector3.yAxis * 6.5), { color = rgb("7E5430"), material = M.Wood })
	end
	local tip = Vector3.yAxis * 12.6
	lights(s[1], Vector3.new(180, 15, -53), poles[1] + tip, 2)
	lights(s[1], poles[2] + tip, Vector3.new(219, 15, -53), 2)

	-- 2: the neon sign over the gate
	local board = Kit.box(s[2], "SignBoard", Vector3.new(26, 4.4, 0.6), CFrame.new(200, 20.6, -52.4), { color = rgb("1E3557"), material = M.Metal })
	Kit.text(board, Enum.NormalId.Front, "OPAS TEPPICH-WÄSCHEREI", rgb("FFE27A"), 40)
	for _, y in { -2.4, 2.4 } do
		Kit.box(s[2], "Tube", Vector3.new(26.6, 0.3, 0.4), CFrame.new(200, 20.6 + y, -52.7), { color = rgb("FF5FA2"), material = M.Neon, collide = false })
	end
	for _, x in { -13.2, 13.2 } do
		Kit.box(s[2], "Tube", Vector3.new(0.3, 5.1, 0.4), CFrame.new(200 + x, 20.6, -52.7), { color = rgb("5AD1E6"), material = M.Neon, collide = false })
	end
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness = rgb("FFD9A0"), 16, 0.8
	glow.Parent = board

	-- 3: a red carpet at the entrance
	Kit.box(s[3], "RedCarpet", Vector3.new(7, 0.08, 20), CFrame.new(201, 0.13, -64), { color = rgb("C22F3B"), material = M.Fabric, collide = false, shadow = false })
	for _, x in { -3.6, 3.6 } do
		Kit.box(s[3], "Gold", Vector3.new(0.4, 0.1, 20), CFrame.new(201 + x, 0.13, -64), { color = rgb("F0C04E"), material = M.Fabric, collide = false, shadow = false })
	end

	-- 4: the mayor
	Figures.mayor(s[4], CFrame.new(187, 0.1, -72) * yaw(-150))

	-- 5: television is here
	Figures.reporter(s[5], CFrame.new(205.6, 0.1, -76) * yaw(165))
	local van = Kit.model(s[5], "TvVan")
	local v = CFrame.new(246, 0, -86) * yaw(-60)
	Kit.box(van, "Body", Vector3.new(5.6, 5.4, 11), v * CFrame.new(0, 3.6, 0), { color = rgb("F4F6F8"), material = M.Metal })
	Kit.box(van, "Stripe", Vector3.new(5.7, 0.9, 11.1), v * CFrame.new(0, 3, 0), { color = rgb("D9583B"), collide = false })
	Kit.box(van, "Glass", Vector3.new(5.7, 1.7, 3), v * CFrame.new(0, 4.8, -4.1), { color = rgb("2C3B4F"), material = M.Glass, collide = false })
	for _, x in { -2.6, 2.6 } do
		for _, z in { -3.4, 3.4 } do
			Kit.cyl(van, "Wheel", 2, 0.8, v * CFrame.new(x, 1, z) * CFrame.Angles(0, 0, math.pi / 2), { color = rgb("2C2F36") })
		end
	end
	Kit.cyl(van, "Dish", 4, 0.4, v * CFrame.new(0, 8.4, 1.5) * CFrame.Angles(-0.9, 0, 0), { color = rgb("E4E8EC") })
	Kit.cyl(van, "DishPole", 0.4, 2.4, v * CFrame.new(0, 7.2, 1.8), { color = rgb("5B6470") })
	for _, x in { -2.86, 2.86 } do
		local tv = Kit.box(van, "Logo", Vector3.new(0.1, 1.6, 4), v * CFrame.new(x, 4.8, 1.6), { color = rgb("F4F6F8"), collide = false })
		Kit.text(tv, if x < 0 then Enum.NormalId.Left else Enum.NormalId.Right, "PUTZ-TV", rgb("D9583B"), 40)
	end

	-- 6: the finale. Grandma's wedding carpet on a golden stage where the mountain used to be
	local c = Vector3.new(196, 0, -112)
	local gold = { color = rgb("F4C542"), material = M.Metal, reflectance = 0.12 }
	Kit.cyl(s[6], "Stage", 26, 1.2, CFrame.new(c + Vector3.yAxis * 0.6), { color = rgb("D9D3C5"), material = M.Marble })
	Kit.cyl(s[6], "StageRim", 27, 0.6, CFrame.new(c + Vector3.yAxis * 0.3), gold)
	-- the wedding carpet itself is laid by Machines
	Kit.box(s[6], "RugFrame", Vector3.new(17, 12, 0.2), CFrame.new(c + Vector3.yAxis * 1.26) * CFrame.Angles(math.pi / 2, 0, 0), gold)
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		local at = c + Vector3.new(math.cos(a) * 11.6, 0, math.sin(a) * 11.6)
		Kit.cyl(s[6], "Pillar", 0.9, 4, CFrame.new(at + Vector3.yAxis * 3.2), gold)
		Kit.ball(s[6], "PillarLight", 1.5, CFrame.new(at + Vector3.yAxis * 5.8), { color = rgb("FFE9A8"), material = M.Neon })
	end
	return #root:GetDescendants()
end

local function people()
	local old = workspace:FindFirstChild("Opa")
	if old then old:Destroy() end
	Figures.opa(workspace, CFrame.new(192, 0.1, -63) * yaw(-140)) -- looks at the spawn
	local spawnPoint = workspace:FindFirstChildOfClass("SpawnLocation") :: SpawnLocation
	spawnPoint.Size = Vector3.new(8, 0.4, 3)
	spawnPoint.CFrame = CFrame.new(201, 0.15, -55.5) -- faces the mountain (-Z)
	spawnPoint.Transparency = 1
	spawnPoint.CanCollide = false
	for _, d in spawnPoint:GetChildren() do
		if d:IsA("Decal") then d:Destroy() end
	end
end

return function(): string
	stations()
	shop()
	hire()
	payout()
	local parts = stages()
	people()
	return `story parts {parts}`
end
