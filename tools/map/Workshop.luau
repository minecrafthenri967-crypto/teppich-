--!strict
-- Workshop dressing. Keep the 4 invisible Carpet anchors, item prompts and washer belt intact.
local B = require(script.Parent.Blocks)
local box,disk = B.box,B.disk
local V,C,R = Vector3.new,CFrame.new,CFrame.Angles
local rgb,M = Color3.fromHex,Enum.Material
local world = workspace :: any
local hall, area = world.Hall, world.IndustrialHallArea
local INK, MILK, GOLD = "213858","FFF2D2","FFC42D"
local faceOut = R(math.pi/2,0,0)
local function facade(group: Folder)
	-- A real mounting surface from day one. The neon frame and party lights still unlock via StoryStages.
	local at=C(199.95,19.9,-46.6)
	local board=box(group,"Header",V(26.5,4.7,0.82),at,INK,M.Plastic)
	B.sign(board,Enum.NormalId.Front,"OPAS TEPPICH-WÄSCHEREI","FFE382",165)
	for _,s in {-1,1} do
		box(group,"Bracket",V(0.9,3.8,2.4),at*C(s*9,0,1.42),INK,M.Metal)
		box(group,"Trim",V(26.8,0.25,1),at*C(0,s*2.35,0),GOLD)
	end
	local party = world.StoryStages.Stage2
	for _,p in party:GetChildren() do
		if p.Name=="SignBoard" then
			p.CFrame=at*C(0,0,-0.23)
			-- Use a single shared label even when the neon trim has been unlocked.
			p.SurfaceGui.Enabled=false
			p.Transparency=1
			p.CanCollide,p.CanQuery,p.CastShadow=false,false,false
		elseif p.Name=="Tube" then
			p.CFrame=C(p.Position.X,if p.Size.Y>1 then 19.9 elseif p.Position.Y<20 then 17.5 else 22.3,-47.18)
		end
	end
	for _,side in {-1,1} do
		local x=199.95+side*11.52
		-- Sliding door panels with an inset porthole, reflection stripe and kick plate.
		local door=C(x,0,-46.08)
		local sheet=box(group,"DoorPanel",V(7.23,6.85,0.18),door*C(0,11.98,0),"FF9825")
		B.stud(sheet,true)
		box(group,"Toe",V(7.25,1.15,0.22),door*C(0,1.18,0),INK,M.DiamondPlate)
		for _,layer in {{4.92,0.25,INK},{4.24,0.33,MILK},{3.92,0.42,"258BC2"}} do
			disk(group,"Port",layer[1],layer[2],door*C(0,11.9,-0.18)*faceOut,layer[3])
		end
		-- The wall base and the frame of the hall model share this plane and flicker: a kick plate covers both.
		box(group,"Jamb",V(0.16,4.7,1.56),C(199.95+side*6.94,3.36,-44.72),INK,M.DiamondPlate)
		-- Strand endpoints used to hang 8 studs away from the façade.
		local mount=C(if side<0 then 180 else 219,15,-53)
		box(group,"WallArm",V(0.3,0.3,8.2),mount*C(0,0,4),INK)
		box(group,"Brace",V(0.24,0.28,4.2),mount*C(0,-0.5,6.06)*R(0.25,0,0),INK)
		disk(group,"Finial",0.6,0.66,mount,GOLD)
	end
	-- Grippy blue runner matches the actual ramp, which rises from 0 to 1 stud.
	local ramp=C(199.95,0.507,-47.86)*R(-math.atan(1/5.84),0,0)
	box(group,"Ramp",V(12.9,0.064,5.87),ramp,"5D7F9D",M.Plastic)
	for s=-1,1,2 do
		box(group,"Line",V(0.37,0.085,5.94),ramp*C(s*6.28,0,0),GOLD)
		for i=-2,2 do
			box(group,"Tread",V(1.28,0.055,0.36),ramp*C(s*5.31,0.048,i*1.1)*R(0,0.42*s,0),INK)
		end
	end
end

local function floor(group: Folder)
	-- Studded aisles, with one clear smooth wash surface per player. Thin strips sit above the
	-- existing Y=1 floor but below the paint at 1.03 and the rugs at 1.05.
	local model=area.IndustrialHall
	local materials={Hall_Floor=M.Concrete,Hall_Grates=M.DiamondPlate,Hall_Concrete=M.Concrete,Hall_Ceiling=M.SmoothPlastic,
		Hall_InnerWall=M.Plaster,Hall_Doors=M.Metal,Hall_Steel=M.Metal,Hall_Pipes=M.Metal}
	for _,p in model:GetChildren() do
		if materials[p.Name] then p.Material=materials[p.Name] end
	end
	model.Hall_Floor.Color=rgb("4C5262")
	model.Hall_Concrete.Color=rgb("7E8698")
	model.Hall_Ceiling.Color=rgb("8A91A3")
	model.Hall_Grates.Color=rgb(INK)
	model.Hall_Frame.Color=rgb("245389")
	model.Hall_Marks.Color=rgb("C9CEDA")
	model.Hall_Plate.Color=rgb("8D95A6")
	model.Hall_Hazard.Color=rgb(GOLD)
	for _,side in {-1,1} do
		local x=199.95+side*10.4
		box(group,"Aisle",V(6,0.05,77.9),C(x,0.989,-4.43),"3B4254",M.Plastic)
		box(group,"Kerb",V(0.25,0.05,77.9),C(199.95+side*13.4,1,-4.43),GOLD)
	end
	for _,p in hall.StationDecor:GetChildren() do
		if p.Name=="Plate" then
			p.Color=rgb(if p.Size.X>11 then INK elseif p.Size.X>10 then GOLD else "8D95A6")
		elseif p.Name=="Number" then
			p.Color=rgb(INK)
			p.CFrame=C(208.1,1.052,p.Position.Z)*R(0,math.pi/2,0)
			p.SurfaceGui.LightInfluence=0.1
		end
	end
end

local function displays(group: Folder)
	local items=hall.Shop.Items
	local signs=hall.ShopSigns
	-- Mount the tool rack over a worktop. Price tags are drawn at run time, so leave a gap at eye level.
	local back=C(220.5,0,-15.75)
	box(group,"Backboard",V(0.7,9.5,15.2),back*C(0,5.86,0),INK,M.Plastic)
	box(group,"Bench",V(3.35,0.45,15.6),back*C(-1.6,2.47,0),"D98737",M.Wood)
	for _,z in {-6.6,0,6.6} do box(group,"Leg",V(2.25,1.42,0.68),back*C(-1.35,1.71,z),INK) end
	signs.Tools.CFrame=C(218.95,11.3,-15.75)
	signs.Tools.Size=V(0.64,2.3,15.5)
	signs.Tools.Color=rgb("C64431")
	signs.Machines.CFrame=C(179.4,8,-10.8)
	signs.Machines.Size=V(0.55,2.35,18)
	signs.Machines.Color=rgb("125880")
	for _,p in signs:GetChildren() do
		local s=if p.Position.X>200 then -1 else 1
		p.SurfaceGui.LightInfluence=0
		for _,side in {-1,1} do
			box(group,"Trim",V(0.8,0.19,p.Size.Z+0.25),p.CFrame*C(0,side*(p.Size.Y/2),0),GOLD)
			box(group,"Anchor",V(3.25,0.46,0.46),p.CFrame*C(-1.66*s,0,side*p.Size.Z*0.38),INK)
		end
	end
	for _,item in items:GetChildren() do
		local base=item:FindFirstChild("Podium")
		if not base then continue end
		local pos=base.Position
		base.Color=rgb("2C3348")
		disk(group,"Base",4.4,0.24,C(pos.X,1.16,pos.Z),INK)
		disk(group,"Band",4.06,0.13,C(pos.X,2,pos.Z),GOLD)
		box(group,"Stand",V(0.24,1.6,0.27),C(pos.X+(if pos.X>200 then -2.06 else 2.06),1.85,pos.Z),INK)
	end
	local finishes = {Washer_BrushA=M.Fabric,Washer_BrushB=M.Fabric,Washer_Parts=M.Metal,
		Washer_Steel=M.Metal,Bench_Wood=M.Wood,Bench_Frame=M.Metal}
	for _,root in {area.CarpetWasher,area.UpgradeBench,items.washer} do
		for _,p in root:GetDescendants() do
			if finishes[p.Name] then p.Material=finishes[p.Name] end
			if p.Parent.Name=="BeltSlats" and p:IsA("Part") then B.stud(p) end
		end
	end
end

return function()
	B.build(hall,"WorkshopDetail",function(group)
		facade(group)
		floor(group)
		displays(group)
	end)
end
