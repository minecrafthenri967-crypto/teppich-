--!strict
-- The open court is the route between pile, workshop, village and cash desk.
local B = require(script.Parent.Blocks)
local box,disk = B.box,B.disk
local V,C,R = Vector3.new,CFrame.new,CFrame.Angles
local rgb,M = Color3.fromHex,Enum.Material
local world = workspace :: any
local yard = world.Yard
local INK, MILK, GOLD = "324865","FFF1CA","FFBC27"
local PAVED = {{200,-64,30,25},{155,-61.5,60,10},{230,-67,30,15}} -- x, z, width, depth
local BAYS = {{263,-18,27,48},{140,-126,32,63},{196,-162,54,18},{259,-94,32,31},{158,50,37,19},{247,42,52,29}}

local function paving(group: Folder)
	local platform = world.IndustrialHallArea.HallPlatform
	platform.Material, platform.Color = M.Sandstone,rgb("D2A36B")
	-- Slabs are one native stud texture each. Dark bedding fills the gaps.
	local palette = {"5C606E","666A78","606472","6A6E7C"}
	for _,p in yard:GetChildren() do
		if p.Name=="Slab" then
			local x,z=math.round(p.Position.X),math.round(p.Position.Z)
			p.CFrame=C(x,0.03,z)
			p.Size=V(5.89,0.12,4.89)
			p.Color=rgb(palette[(math.floor(x/6)+math.floor(z/5)*3)%4+1])
			p.CastShadow=false
			B.stud(p)
		end
	end
	for _,patch in PAVED do
		local x,z,w,h=table.unpack(patch)
		box(group,"PaverBed",V(w,0.045,h),C(x,0.018,z),"33363F")
		for _,s in {-1,1} do
			box(group,"Curb",V(w-0.05,0.12,0.39),C(x,0.04,z+s*(h/2+0.2)),INK)
			box(group,"Piping",V(w-0.1,0.035,0.14),C(x,0.106,z+s*(h/2+0.2)),GOLD)
		end
	end
	-- Treads connect the forecourt to the actual porch, with clearance along the main path.
	for i=1,3 do
		box(group,"Tread",V(4.5,0.1,3.8),C(155.5-i*0.32,0.04,-66.8-i*3.96)*R(0,0.08,0),"B9926C",M.WoodPlanks)
	end
	-- Concrete delivery aprons beside the containers.
	for _,site in BAYS do
		local x,z,w,h=table.unpack(site)
		box(group,"LoadingBay",V(w,0.045,h),C(x,0.004,z),"9A9385",M.Concrete)
	end
end

local function yardObjects(group: Folder)
	local mats = {
		Arm=M.Wood,Pole=M.Wood,LockBar=M.Metal,
	}
	for _,p in yard.Junk:GetDescendants() do
		if not p:IsA("BasePart") then continue end
		-- The container shell already casts the silhouette: its narrow ribs need no shadow draws.
		if p.Name=="Rib" or p.Name=="LockBar" then p.CastShadow=false end
		if mats[p.Name] then p.Material = mats[p.Name]
		elseif p.Name=="Box" then B.stud(p,true) end
	end
	for _,p in yard.Fence:GetChildren() do
		if p.Name=="Post" then
			p.Color=rgb("485D72")
			B.stud(p)
		elseif p.Name=="Panel" then B.stud(p,true)
		elseif p.Name=="Rib" then
			p.CastShadow=false
			p.CanQuery=false
		end
	end
	for _,p in yard.Gate:GetChildren() do
		if p.Name=="Tower" then p.Material=M.Brick
		elseif p.Name=="TowerCap" then B.stud(p)
		elseif p.Name=="GateRail" or p.Name=="GateBar" then p.Material=M.Metal end
	end
	for _,p in yard.OpasBuero:GetChildren() do
		if p.Name=="Roof" or p.Name=="PorchRoof" or p.Name=="Floor" then B.stud(p)
		elseif p.Name=="Walls" or p.Name=="Gable" then p.Material=M.WoodPlanks
		elseif p.Name=="Chimney" then p.Material=M.Brick
		elseif p.Name=="Sign" then p.Material,p.Color=M.Wood,rgb("5F3825")
		elseif p.Name=="Window" then p.Material,p.Color,p.Transparency=M.SmoothPlastic,rgb("61BDD6"),0
		elseif p.Name=="Stem" then
			for s=-1,1,2 do box(group,"Leaf",V(1.25,0.34,0.52),C(p.Position)*R(0,0.47,s*0.62)*C(s*0.55,0,0),"46AD40") end
		elseif p.Name:find("Bench") or p.Name=="Door" or p.Name=="FlowerBox" then p.Material=M.Wood end
	end
	for _,p in yard.Outside:GetDescendants() do
		if p.Name=="Puff" then p.Transparency=0 end
	end
	for _,p in world.ScrapCrane:GetDescendants() do
		if p.Name=="Foot" or p.Name=="Cab" or p.Name=="Counter" then B.stud(p,true)
		elseif p.Name=="Cargo" then p.Material=M.Carpet
		elseif p.Name=="Brace" or p.Name=="BoomBrace" then p.CastShadow=false end
	end
	for _,p in world.StoryStages:GetDescendants() do
		if p.Name=="RedCarpet" or p.Name=="Gold" then p.Material=M.Carpet
		elseif p.Name=="Pole" or p.Name=="Bed" then p.Material=M.Wood
		elseif p.Name=="Flag" then p.Material=M.Fabric end
	end
end

-- Eight designs of the collection dry behind the hall, each held by two pegs.
local LAUNDRY = {"03_orientteppich","06_goldstern","12_zickzack","25_eis","02_schachbrett","23_pixelherz","32_regenbogen","19_donut"}
local function laundry()
	local line=yard.Junk.ClothesLine
	for _,p in line:GetChildren() do
		if p.Name=="Rug" or p.Name=="RugStripe" then p:Destroy() end
	end
	local models=game:GetService("ReplicatedStorage").RugModels
	B.build(line,"Washed",function(group)
		for i,name in LAUNDRY do
			local side=if i<=4 then -1 else 1
			local at=C(238+side*1.6,7.9,-31+((i-1)%4)*4.45)
			local rug=models[name]:Clone()
			rug:ScaleTo(0.34)
			local mesh=rug.PrimaryPart
			mesh.CanCollide,mesh.CanQuery,mesh.CanTouch=false,false,false
			-- top surface away from the other line, upper edge at the rope
			rug:PivotTo(at*C(0,-1.55,0)*R(0,-side*math.pi/2,0)*R(math.pi/2,0,0))
			rug.Parent=group
			for _,dz in {-1,1} do box(group,"Peg",V(0.3,0.56,0.22),at*C(0,-0.02,dz),GOLD,M.Wood) end
		end
	end)
end

-- The television van unlocks with story stage 5.
local function televisionVan()
	local van=world.StoryStages.Stage5.TvVan
	local body=van.Body
	local at=body.CFrame*C(0,-body.Size.Y/2-0.9,0) -- on the ground, front = -Z
	B.stud(body,true)
	B.build(van,"Detail",function(group)
		for _,z in {-1,1} do box(group,"Bumper",V(5.9,0.75,0.6),at*C(0,1.35,z*5.72),INK) end
		for _,x in {-1.95,1.95} do
			disk(group,"Headlight",0.95,0.16,at*C(x,2.35,-5.56)*R(math.pi/2,0,0),"FFF3C4")
			box(group,"TailLight",V(0.55,0.95,0.12),at*C(x*1.22,2.55,5.54),"E8453C")
			box(group,"RearWindow",V(1.8,1.35,0.1),at*C(x*0.62,4.85,5.53),"2F6E93")
			box(group,"DoorHandle",V(0.16,0.6,0.16),at*C(x*0.16,3.5,5.6),INK)
			box(group,"RoofRail",V(0.22,0.3,7),at*C(x*1.24,6.42,1.4),INK)
			for _,z in {-3.4,3.4} do
				box(group,"Arch",V(0.35,0.5,2.7),at*C(x*1.46,2.12,z),INK)
				disk(group,"Hub",1.05,0.12,at*C(x*1.56,1,z)*R(0,0,math.pi/2),"D9E2EA")
			end
			box(group,"LogoFrame",V(0.1,1.95,4.35),at*C(x*1.448,4.8,1.6),"E8453C")
		end
		box(group,"RearSeam",V(0.1,4.6,0.08),at*C(0,3.75,5.53),INK)
		box(group,"Grille",V(2.6,0.75,0.12),at*C(0,2.4,-5.55),INK)
		box(group,"LadderBase",V(1.9,0.35,1.9),at*C(0,6.45,1.8),INK)
		disk(group,"Feed",0.5,0.9,at*C(0,8.75,0.95)*R(-0.9,0,0),"E8453C")
		box(group,"OnAir",V(0.7,0.5,0.7),at*C(0,6.55,-2.4),"FF5147",M.Neon)
	end)
end

local function planters(group: Folder)
	-- Only one on each side of the hall: the yard stays open.
	for i,site in {{172,-46},{227,-46}} do
		local at=C(site[1],0,site[2])*R(0,i*1.72,0)
		local h=if i%3==1 then 5.2 else 3.6
		box(group,"Box",V(4,1.55,4),at*C(0,0.78,0),"B65635",M.Wood)
		box(group,"Rim",V(4.3,0.5,4.3),at*C(0,1.55,0),"F0A447",M.Plastic)
		box(group,"Soil",V(3.55,0.23,3.55),at*C(0,1.74,0),"60462F",M.Ground)
		B.tree(group,at*C(0,1.75,0),h-0.6,4.7,i)
	end
end

local function payout(group: Folder)
	local finishes={Wood=M.Wood,Grain=M.Wood,Tan=M.Wood,Silver=M.Metal,Steel=M.Metal,Dark=M.Metal}
	for _,p in world.CarpetPayoutStand:GetDescendants() do
		if not p:IsA("MeshPart") then continue end
		local key=string.match(p.Name,"%- (%a+)$") or ""
		if finishes[key] then p.Material=finishes[key] end
		if p.Name=="Stud roof - Top" then p.Color=rgb("AC3928")
		elseif key=="Roof" then p.Color=rgb("E74432")
		elseif key=="Steel" then p.Color=rgb("377F95") end
	end
	local sign=world.PayoutExtras.Schild
	sign.Color=rgb("11634F")
	local caption=sign.SurfaceGui.TextLabel
	caption.TextColor3=rgb("FFF7CB")
	sign.SurfaceGui.LightInfluence=0.1
	for _,p in world.PayoutExtras.SpinCoin:GetChildren() do
		if p:IsA("SurfaceGui") then p.LightInfluence=0 end
	end
	-- Green receiving mat and two inlaid chevrons. The existing interaction remains at the conveyor.
	local sell=world.CarpetPayoutStand:GetBoundingBox()
	local at=C(sell.X-5.8,0.116,sell.Z)
	box(group,"CashDeskInlay",V(4.05,0.05,12.6),at,INK)
	box(group,"CashDeskMat",V(3.7,0.046,12.2),at*C(0,0.046,0),"23AC71",M.Plastic)
	for _,z in {-4,0,4} do
		for s=-1,1,2 do box(group,"Chevron",V(0.36,0.04,1.55),at*C(0,0.089,z+s*0.55)*R(0,-s*0.72,0),MILK) end
	end
end

return function()
	B.build(yard,"CourtyardDetail",function(group)
		paving(group)
		yardObjects(group)
		planters(group)
		payout(group)
	end)
	laundry()
	televisionVan()
end
