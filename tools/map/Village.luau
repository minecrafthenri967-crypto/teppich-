--!strict
-- The view through the west gate. Keep the original houses and the fenced playable boundary.
local B = require(script.Parent.Blocks)
local box, disk = B.box, B.disk
local V, C, R = Vector3.new, CFrame.new, CFrame.Angles
local rgb, M = Color3.fromHex, Enum.Material
local yard = (workspace :: any).Yard
local INK, MILK = "264264", "FFF1CE"
local PAINT = { "D84342", "008A91", "3367BA", "E08323", "9257B5", "218664" }
local SHOPS = { "BÄCKEREI", "POST", "CAFÉ", "BLUMEN", "BÜCHER", "EIS" }

local function frontage(group: Folder, house: Model)
	local walls = house:FindFirstChild("Walls") :: Part
	local south = walls.Position.Z > -60
	local index = 1 + math.round(((if south then 94 else 100) - walls.Position.X) / 22)
	local shop = (index % 2 == 1) == south
	local accent = PAINT[(index + (if south then 1 else 4)) % #PAINT + 1]
	-- The grass voxels round up to Y=1.41 here. The old doors and the street were buried.
	house:PivotTo(house:GetPivot() + V(0, 8.59 - walls.Position.Y, 0))
	local cf = walls.CFrame * C(0, -7, -7)
	walls.Material = M.Plaster
	for _, p in house:GetChildren() do
		if not p:IsA("Part") then continue end
		if p.Name == "Roof" then
			B.stud(p)
			p.Color = rgb(accent)
		elseif p.Name == "Door" then
			p.Color, p.Material = rgb(accent), M.Wood
		elseif p.Name == "Window" then
			p.Material, p.Transparency, p.Reflectance = M.SmoothPlastic, 0, 0
			p.Color = if p.Position.Y > 10 then rgb("65BEE0") else rgb("3686A7")
			p.CastShadow = false
			if cf:PointToObjectSpace(p.Position).Z < 1 then
				box(group,"Sill",V(4.1,0.35,0.85),p.CFrame*C(0,-1.7,-0.12),MILK,M.Plastic)
				box(group,"Mullion",V(0.18,3,0.18),p.CFrame*C(0,0,-0.23),MILK)
			end
		end
	end
	box(group,"Ridge",V(20.3,0.64,0.84),cf*C(0,21,7),INK,M.Plastic)
	box(group,"Fascia",V(20.1,0.55,0.4),cf*C(0,13.43,-1.68),MILK)
	box(group,"Step",V(4.6,0.35,1.8),cf*C(0,0.23,-0.85),MILK,M.Plastic)
	disk(group,"Handle",0.36,0.23,cf*C(1,2.7,-0.39)*R(math.pi/2,0,0),"FFCA3E")
	if shop then
		local board = box(group,"Shop",V(10,1.9,0.55),cf*C(0,7.88,-0.38),INK)
		B.sign(board,Enum.NormalId.Front,SHOPS[index],MILK,145)
		for j=-4,4 do
			local shade = box(group,"Awning",V(1.95,0.5,2.9),cf*C(j*1.95,6.42,-1.45)*R(-0.25,0,0),if j%2==0 then accent else MILK,M.Plastic)
			shade.CastShadow = true
		end
	else
		box(group,"Canopy",V(5.5,0.5,2.3),cf*C(0,6,-1.1)*R(-0.13,0,0),accent,M.Plastic).CastShadow = true
		for _, x in {-5,5} do
			box(group,"Hedge",V(6,1.85,2.5),cf*C(x,1,-1.46),"38994A",M.Plastic)
			box(group,"Shutters",V(5.5,3.8,0.19),cf*C(x,10.5,-0.05),accent,M.Wood)
		end
	end
end

local function avenue(group: Folder)
	local road = yard.Road
	road.Size, road.CFrame = V(160,0.65,16),C(36,1.28,-60)
	road.Color, road.Material = rgb("404F69"), M.Asphalt
	for _,p in yard:GetChildren() do
		if p.Name == "RoadLine" then
			p.CFrame = C(p.Position.X,1.625,-60)
			p.Size = V(4.8,0.035,0.4)
			p.Transparency = if math.abs(p.Position.X-102)<6 then 1 else 0
		end
	end
	local slope = math.atan(1.58/6)
	box(group,"Apron",V(math.sqrt(36+1.58^2),0.22,16),C(118.97,0.705,-60)*R(0,0,-slope),"404F69",M.Asphalt)
	for k=-3,3 do
		box(group,"Zebra",V(5.6,0.04,1.08),C(102,1.626,-60+k*2),MILK)
	end
	for _,side in {-1,1} do
		box(group,"Curb",V(159,0.45,0.5),C(35.5,1.65,-60+side*8.15),"99ABBB")
		box(group,"Pavement",V(159,0.43,6.72),C(35.5,1.61,-60+side*11.77),"C9C6BA",M.Plastic)
		box(group,"Stripe",V(157,0.038,0.27),C(35.5,1.625,-60+side*7.54),"FFD154")
		for i=0,3 do
			local cf = C(108-i*43,1.82,-60+side*9.15)
			box(group,"LanternBase",V(1.05,1.6,1.05),cf*C(0,0.8,0),INK,M.Plastic)
			box(group,"Post",V(0.42,8,0.42),cf*C(0,5,0),INK)
			box(group,"Lamp",V(1.15,1.55,1.15),cf*C(0,9.45,0),"FFDE86",M.Neon)
			box(group,"Cap",V(1.65,0.42,1.65),cf*C(0,10.3,0),INK,M.Plastic)
			B.tree(group,cf*C(-19,0,0.8*side),3.6,4.6,i+side)
		end
	end
	-- A water tower closes the long sightline down the street.
	local base=C(-39,1.5,-60)
	for _,x in {-4,4} do
		for _,z in {-4,4} do
			box(group,"TowerLeg",V(1.3,15,1.3),base*C(x,7.5,z),INK)
			box(group,"Brace",V(0.6,12.4,0.6),base*C(0,8,z)*R(0,0,x*0.17),INK)
		end
	end
	disk(group,"Reservoir",14,10,base*C(0,20,0),"197FBA").CastShadow=true
	for _,y in {15,25} do disk(group,"Collar",14.75,1,base*C(0,y,0),MILK) end
	disk(group,"TowerRoof",16,1.4,base*C(0,26,0),"E94C38")
	disk(group,"TowerRoof",11,1.5,base*C(0,27.2,0),"E94C38")
	local plate=box(group,"Water",V(0.35,5,8),base*C(7,20,0),INK)
	B.sign(plate,Enum.NormalId.Right,"H₂O","95F5FF",400)
end

-- The round trees behind the fence get the same block look as the ones in the yard.
local function forest()
	for i, tree in yard.Outside:GetChildren() do
		if tree.Name ~= "Tree" then continue end
		local trunk = tree:FindFirstChild("Trunk") :: Part
		if not trunk or trunk.Shape ~= Enum.PartType.Cylinder then continue end -- already converted
		local scale = trunk.Size.Y / 1.8
		local base = C(trunk.Position - V(0, trunk.Size.X / 2, 0)) * R(0, i * 2.4, 0)
		tree:ClearAllChildren()
		B.tree(tree, base, 7 * scale, 8.6 * scale, i)
	end
end

return function()
	forest()
	B.build(yard,"VillageDetail",function(group)
		avenue(group)
		for _, obj in yard.Outside:GetChildren() do
			if obj.Name=="House" then frontage(group,obj) end
		end
	end)
end
