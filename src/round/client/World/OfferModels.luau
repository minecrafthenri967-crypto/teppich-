--!strict
-- OfferModels: the things from the Robux shop that have no model in the place, built from plain parts. Used in the hand
-- (ToolRig), in the hall (Offers) and as pictures in the shop (Windows).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Catalog = require(ReplicatedStorage.Shared.Config.CarpetCatalog)
local CarpetRoll = require(ReplicatedStorage.Shared.CarpetRoll)

local OfferModels = {}
OfferModels.gold = Color3.fromRGB(206, 146, 30) -- the hall lights make it shine

local STEEL, DARK, PINK, RED = Color3.fromRGB(196, 202, 212), Color3.fromRGB(38, 42, 52), Color3.fromRGB(255, 158, 199), Color3.fromRGB(196, 54, 58)

local function block(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color, p.Material = name, size, cf, color, Enum.Material.SmoothPlastic
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Parent = model
	return p
end
-- a cylinder along Z
local function tube(model: Model, name: string, length: number, width: number, cf: CFrame, color: Color3): Part
	local p = block(model, name, Vector3.new(length, width, width), cf * CFrame.Angles(0, math.pi / 2, 0), color)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- paints everything gold
function OfferModels.gild(model: Instance)
	for _, d in model:GetDescendants() do
		if d:IsA("SurfaceAppearance") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Color, d.Reflectance = OfferModels.gold:Lerp(d.Color, 0.14), 0.06
			if d:IsA("MeshPart") then d.TextureID = "" end
		end
	end
end

-- held in the hand: barrel along -Z, the grip at the origin
function OfferModels.foamCannon(): Model
	local model = Instance.new("Model")
	model.PrimaryPart = tube(model, "Barrel", 1.7, 0.52, CFrame.new(0, 0, -0.9), STEEL)
	tube(model, "Muzzle", 0.28, 0.72, CFrame.new(0, 0, -1.75), DARK)
	tube(model, "Ring", 0.16, 0.62, CFrame.new(0, 0, -0.5), DARK)
	tube(model, "Tank", 0.95, 0.62, CFrame.new(0, 0.42, -0.05), PINK)
	tube(model, "Cap", 0.12, 0.66, CFrame.new(0, 0.42, -0.54), DARK)
	block(model, "Grip", Vector3.new(0.24, 0.7, 0.3), CFrame.new(0, -0.45, -0.1) * CFrame.Angles(0.25, 0, 0), DARK)
	model.WorldPivot = CFrame.identity
	model:SetAttribute("Scale", 0.42)
	return model
end

-- stands on the floor at the origin and points up towards -Z
function OfferModels.rugCannon(): Model
	local model = Instance.new("Model")
	local aim = CFrame.new(0, 1.9, 0) * CFrame.Angles(math.rad(32), 0, 0)
	model.PrimaryPart = tube(model, "Barrel", 4.2, 1.5, aim * CFrame.new(0, 0, -0.9), DARK)
	tube(model, "Mouth", 0.35, 1.8, aim * CFrame.new(0, 0, -2.9), RED)
	tube(model, "Band", 0.3, 1.66, aim * CFrame.new(0, 0, -0.6), STEEL)
	tube(model, "End", 0.5, 1.7, aim * CFrame.new(0, 0, 1.2), RED)
	for _, side in { -1, 1 } do
		local wheel = block(model, "Wheel", Vector3.new(0.35, 1.9, 1.9), CFrame.new(side * 1.05, 0.95, 0.2), RED)
		wheel.Shape = Enum.PartType.Cylinder
		local hub = block(model, "Hub", Vector3.new(0.45, 0.6, 0.6), CFrame.new(side * 1.05, 0.95, 0.2), STEEL)
		hub.Shape = Enum.PartType.Cylinder
	end
	block(model, "Tail", Vector3.new(0.5, 0.35, 2.4), CFrame.new(0, 0.55, 1.5) * CFrame.Angles(math.rad(18), 0, 0), DARK)
	model.WorldPivot = CFrame.identity
	return model
end

-- a neat heap of clean rolls; tint: colour of rare ones
function OfferModels.rolls(variants: { number }, tint: Color3?): Model
	local model = Instance.new("Model")
	local places = { CFrame.new(0, 0, -0.62), CFrame.new(0, 0, 0.62), CFrame.new(0, 1.05, 0) }
	for i, variant in variants do
		local roll = CarpetRoll.new(variant, true, 3.6, 1.2, tint)
		roll.Anchored = true
		roll.CFrame = if #variants == 1 then CFrame.identity else places[i]
		roll.Parent = model
	end
	return model
end

-- the picture of an offer in the shop, or nil: a sticker is enough
function OfferModels.picture(key: string): (Instance?, Vector3?)
	if key == "flyingRug" then
		return ReplicatedStorage:WaitForChild("RugModels"):FindFirstChild(Catalog[3].name), Vector3.new(-0.5, 0.75, 1)
	elseif key == "goldSet" then
		local set = ReplicatedStorage:WaitForChild("CleanSets"):WaitForChild("polisher"):WaitForChild("Display"):Clone()
		OfferModels.gild(set)
		return set, nil
	elseif key == "foamCannon" then
		return OfferModels.foamCannon(), Vector3.new(-1, 0.35, -0.55)
	elseif key == "rugCannon" then
		return OfferModels.rugCannon(), Vector3.new(-1, 0.3, -0.6)
	elseif key == "autoCleaner" then
		return workspace:WaitForChild("Hall"):WaitForChild("Shop"):WaitForChild("Items"):WaitForChild("vacuumRobot"):FindFirstChild("Display"), Vector3.new(-0.6, 0.7, 1)
	elseif key == "neon" then
		local neon = OfferModels.rolls({ 12 }, Color3.fromRGB(150, 255, 240))
		for _, part in neon:GetDescendants() do
			if part:IsA("BasePart") then part.Material, part.Color = Enum.Material.Neon, Color3.fromRGB(60, 255, 225) end
		end
		return neon, Vector3.new(-0.9, 0.5, 1)
	elseif key == "rain" then
		return OfferModels.rolls({ 12, 7, 3 }), Vector3.new(-0.9, 0.5, 1)
	elseif key == "starter" then
		return OfferModels.rolls({ 3, 6, 15 }), Vector3.new(-0.9, 0.5, 1)
	end
	return nil, nil
end

return OfferModels
