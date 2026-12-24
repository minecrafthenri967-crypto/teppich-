--!strict
-- Final presentation for the existing tools, shop, courtyard and reveal route.
-- Retains the attachment, model pivots and interaction geometry used by gameplay.
local Storage = game:GetService("ReplicatedStorage")
local B = require(script.Parent.Blocks)
local Kit = require(script.Parent.Kit)
local Figures = require(script.Parent.Figures)
local V, C, R = Vector3.new, CFrame.new, CFrame.Angles
local rgb, M = Kit.rgb, Enum.Material
local world = workspace :: any

local INK, MILK = "25384B", "F5ECD8"
local BLUE, LIGHT = "128BAC", "86DCDF"
local GOLD, RUBBER = "FFB845", "2A3441"

local function look(color: string, material: Enum.Material?): Kit.Look
	return { color = rgb(color), material = material or M.SmoothPlastic, collide = false, shadow = false }
end

local function trim(model: Model): (Folder, CFrame)
	local folder = Kit.folder(model, "Finish")
	return folder, model:GetPivot()
end

local function dressToolTemplates()
	local models = Storage:WaitForChild("ToonModels") :: any
	local g, at = trim(models.Blaster)
	-- The imported mesh is the pivot/Nozzle carrier. The muzzle remains at local z=0.
	models.Blaster.PrimaryPart.Transparency = 1
	local axis = R(math.pi / 2, 0, 0)
	B.disk(g, "NozzleHousing", 0.53, 0.41, at * C(0, 0, 0.25) * axis, GOLD)
	B.disk(g, "Orifice", 0.31, 0.055, at * C(0, 0, 0.045) * axis, INK)
	B.disk(g, "Collar", 0.65, 0.15, at * C(0, 0, 0.48) * axis, MILK)
	B.disk(g, "Barrel", 0.47, 1.53, at * C(0, 0, 1.22) * axis, INK)
	for _, z in { 0.76, 1.12, 1.45 } do B.disk(g, "Sleeve", 0.51, 0.12, at * C(0, 0, z) * axis, BLUE) end
	B.box(g, "Body", V(0.9, 0.72, 1.53), at * C(0, 0.05, 2.56), BLUE)
	B.box(g, "TopShell", V(0.78, 0.2, 1.36), at * C(0, 0.5, 2.57), LIGHT)
	B.box(g, "Foot", V(0.86, 0.2, 1.21), at * C(0, -0.36, 2.67), INK)
	B.box(g, "Grip", V(0.44, 1.22, 0.52), at * C(0, -0.87, 2.81) * R(-0.3, 0, 0), RUBBER, M.Rubber)
	B.box(g, "GripCap", V(0.49, 0.2, 0.64), at * C(0, -1.42, 2.99), GOLD)
	B.box(g, "Trigger", V(0.22, 0.46, 0.17), at * C(0, -0.55, 2.38) * R(0.32, 0, 0), GOLD)
	B.box(g, "Guard", V(0.19, 0.16, 0.62), at * C(0, -0.98, 2.45), INK)
	B.box(g, "GuardFront", V(0.19, 0.62, 0.13), at * C(0, -0.7, 2.18), INK)
	B.disk(g, "HoseSocket", 0.44, 0.42, at * C(0, -0.07, 3.45) * axis, GOLD)
	B.disk(g, "HoseStub", 0.32, 0.46, at * C(0, -0.12, 3.84) * axis, "5BC15B")
	for _, side in {-1, 1} do
		B.box(g, "SideMark", V(0.045, 0.22, 0.63), at * C(side * 0.452, 0.15, 2.67), MILK)
	end

	g, at = trim(models.Squeegee)
	for _, x in { -1.8, 1.8 } do
		B.box(g, "BladeEnd", V(0.24, 0.32, 0.54), at * C(x, 0.23, 0.13), INK)
	end
	B.box(g, "Spine", V(3.35, 0.11, 0.12), at * C(0, 0.39, 0.12), LIGHT)
	g, at = trim(models.ScrubDisc)
	B.disk(g, "Bumper", 1.94, 0.14, at * C(0, 0.27, 0), INK)
	for i = 0, 3 do
		local f = at * R(0, i * math.pi / 2, 0)
		B.box(g, "Marker", V(0.23, 0.09, 0.17), f * C(0, 0.33, -0.88), GOLD)
	end
	g, at = trim(models.ScrubTop)
	B.disk(g, "MotorCap", 0.87, 0.13, at * C(0, 0.95, 0), INK)
	B.disk(g, "Switch", 0.23, 0.11, at * C(0, 1.05, -0.23), GOLD)
	g, at = trim(models.Bucket)
	for _, x in { -0.33, 0.33 } do
		B.disk(g, "HandleCap", 0.14, 0.045, at * C(x, 0.26, 0.05) * R(0, 0, math.pi / 2), INK)
	end
	B.disk(g, "BaseRing", 0.52, 0.055, at * C(0, -0.3, 0), INK)
	g, at = trim(models.Robi)
	for _, x in { -0.32, 0.32 } do
		B.box(g, "StatusLight", V(0.23, 0.055, 0.12), at * C(x, 0.74, -0.25), LIGHT)
	end
	g, at = trim(models.HoseReel)
	for _, x in { -0.77, 0.77 } do
		B.box(g, "Rail", V(0.36, 0.16, 1.25), at * C(x, 0.12, 0), INK)
	end
end

local function reinforceToolRacks()
	local hall = world.Hall
	local reel = hall.Props:FindFirstChild("hose_reel")
	local reelFinish = Storage.ToonModels.HoseReel:FindFirstChild("Finish")
	if reel and reel:IsA("Model") and reelFinish then
		local old = reel:FindFirstChild("Finish")
		if old then old:Destroy() end
		local finish = reelFinish:Clone()
		for _, part in finish:GetChildren() do
			if part:IsA("BasePart") then part.CFrame = reel:GetPivot() * part.CFrame end
		end
		finish.Parent = reel
	end
	local items = hall.Shop.Items
	local old = items.vacuumRobot:FindFirstChild("Display")
	if old and old:IsA("Model") then
		local robot = Storage.ToonModels.Robi:Clone()
		robot.Name = "Display"
		robot:ScaleTo(old:GetScale())
		robot:PivotTo(old:GetPivot())
		old:Destroy()
		robot.Parent = items.vacuumRobot
	end
	for _, item in items:GetChildren() do
		local pedestal = item:FindFirstChild("Podium")
		if not pedestal or not pedestal:IsA("BasePart") then continue end
		pedestal.Color = rgb(INK)
		local group = Kit.folder(item, "PodiumFinish")
		local top = pedestal.CFrame * C(0, pedestal.Size.Y / 2 + 0.045, 0)
		B.box(group, "Deck", V(pedestal.Size.X * 0.95, 0.075, pedestal.Size.Z * 0.95), top, "667E91", M.Plastic)
		B.box(group, "Edge", V(pedestal.Size.X * 0.87, 0.035, 0.12), top * C(0, 0.045, -pedestal.Size.Z * 0.4), GOLD)
	end
end

local function crane()
	local previous = world.ScrapCrane
	local base = previous.Foot.CFrame * C(0, -previous.Foot.Size.Y / 2, 0)
	local model = Figures.crane(workspace, base)
	previous:Destroy()
	model.Name = "ScrapCrane"
	local podium = world.Hall.Shop.Items.crane
	local display = podium:FindFirstChild("Display")
	if display and display:IsA("Model") then
		local at = display:GetPivot()
		local example = Figures.crane(podium, CFrame.identity)
		example.Name = "Display"
		example:ScaleTo(0.067)
		example:PivotTo(at)
		for _, part in example:GetDescendants() do
			if part:IsA("BasePart") then part.CanCollide, part.CanQuery = false, false end
		end
		display:Destroy()
	end
end

local function helpers()
	local source = Storage:WaitForChild("HelperModels")
	local items = world.Hall.Shop.Items
	local palette = {
		Body = BLUE, Weight = INK, Frame = INK, Fork = "71889B", Mast = "536B7D",
		Roof = GOLD, Beacon = GOLD, Wheel = RUBBER, Hub = "E2B24F",
		Arm = "80C3CF", Motor = INK, Rotor = INK, Belly = MILK, Visor = INK, VisorLight = LIGHT,
		Seat = RUBBER, SeatBack = RUBBER, RobotBody = "D1E6E7", RobotHead = "D1E6E7",
	}
	for _, spec in { {"Drone","drone"}, {"Forklift","forklift"} } do
		local item = items:FindFirstChild(spec[2])
		for _, model in {source:FindFirstChild(spec[1]), item and item:FindFirstChild("Display")} do
			if not model or not model:IsA("Model") then continue end
			for _, part in model:GetDescendants() do
				if not part:IsA("BasePart") then continue end
				local color = palette[part.Name]
				if color then part.Color = rgb(color) end
				if part.Name == "Body" and spec[1] == "Forklift" then
					B.stud(part)
				elseif part.Name == "Rotor" or part.Name == "VisorLight" then
					part.CastShadow = false
				end
			end
		end
	end
end

local function courtyard()
	local yard = world.Yard
	local palettes = { "59798F", "448580", "AE7853", "83926E", "6780A1" }
	for _, part in yard.Fence:GetChildren() do
		if part:IsA("BasePart") then
			if part.Name == "Panel" or part.Name == "Rib" then
				local index = (math.floor((part.Position.X + 2 * part.Position.Z) / 18) % #palettes) + 1
				part.Color = rgb(palettes[index])
				part.Reflectance = 0
			elseif part.Name == "Post" then
				part.Color = rgb(INK)
			end
		end
	end
	-- Warm, smaller bulbs keep the sightline to the mountain clear at eye height.
	for _, part in world.Yard:GetDescendants() do
		if part:IsA("BasePart") and part.Name == "Bulb" and part.Size.X > 0.47 then
			part.Size = Vector3.one * 0.46
			part.Color = rgb("FFBD72")
			part.CastShadow = false
		end
	end

	B.build(yard, "FinalDetails", function(group)
		local at = world.ScrapCrane.Foot.CFrame
		local unloading = at * R(0, 1.32, 0) * C(0, -world.ScrapCrane.Foot.Size.Y / 2 + 0.09, -30)
		B.box(group, "UnloadingPad", V(5.1, 0.08, 4.1), unloading, INK, M.Plastic)
		for _, s in { -1, 1 } do
			B.box(group, "PadEdge", V(5.2, 0.08, 0.19), unloading * C(0, 0.03, s * 2.05), GOLD)
		end
	end)
end

return function()
	dressToolTemplates()
	reinforceToolRacks()
	crane()
	helpers()
	courtyard()
end
