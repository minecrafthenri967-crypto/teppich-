--!strict
-- Machines: Grandma's wedding carpet (model and finale stage), and the copies a player can buy on top of the first one - two more washing machines at the back wall of the hall and
-- a second crane on the other side of the mountain. Each is hidden on the client until it is owned (Washer.client,
-- WorldView). Run after Hall, Workshop and Finish, because it copies the finished models. Can be run again at any time.
local area = (workspace :: any).IndustrialHallArea

local function copy(source: Model, name: string, at: CFrame): Model
	local old = source.Parent and source.Parent:FindFirstChild(name)
	if old then old:Destroy() end
	local model = source:Clone()
	model.Name = name
	model:PivotTo(at)
	model.Parent = source.Parent
	return model
end

-- the last carpet: the picture of assets/blender/toon/wedding_rug.py on the full rectangle of the basketball rug
local function weddingRug()
	local rugs = game:GetService("ReplicatedStorage"):WaitForChild("RugModels")
	local entry = require(game:GetService("ReplicatedStorage").Shared.Config.CarpetCatalog)[41]
	local old = rugs:FindFirstChild(entry.name)
	if old then old:Destroy() end
	local model = (rugs:FindFirstChild("39_basketball") :: Model):Clone()
	model.Name = entry.name
	local part = model.PrimaryPart :: MeshPart
	part.Name, part.TextureID, part.Color = entry.name, "", Color3.fromHex("8E0F28")
	-- as the mesh's own texture the picture did not load in a running game, as a decal it does
	local picture = Instance.new("Decal")
	picture.Texture, picture.Face = entry.texture, Enum.NormalId.Top
	picture.Parent = part
	local fabric = part:FindFirstChildOfClass("SurfaceAppearance")
	if fabric then fabric:Destroy() end
	model.Parent = rugs
	-- on the stage of the finale, a bit larger than life
	local stage = (workspace :: any).StoryStages.Stage6
	for _, name in { "OmasTeppich", "Hochzeitsteppich" } do
		local before = stage:FindFirstChild(name)
		if before then before:Destroy() end
	end
	local rug = model:Clone()
	rug.Name = "Hochzeitsteppich"
	rug:ScaleTo(1.38)
	rug:PivotTo(CFrame.new(196, 1.38, -112)) -- the writing can be read from the hall
	rug.Parent = stage
end

return function(): string
	weddingRug()
	local washer = area.CarpetWasher :: Model
	local pivot = washer:GetPivot()
	local function at(x: number, z: number, turn: number): CFrame
		return CFrame.new(x, pivot.Y, z) * CFrame.Angles(0, turn, 0) * pivot.Rotation
	end
	copy(washer, "CarpetWasher2", at(186.6, 29.4, 0))
	copy(washer, "CarpetWasher3", at(213.4, 29.4, math.pi)) -- both are filled from the middle of the hall

	local crane = (workspace :: any).ScrapCrane :: Model
	crane:SetAttribute("Swing", 1.32)
	local foot = Vector3.new(147, crane:GetPivot().Y, -130)
	-- the arm (look direction) rests over the mountain and swings to the free ground in front of the containers
	copy(crane, "ScrapCrane2", CFrame.lookAt(foot, foot + Vector3.new(0.95, 0, 0.3))):SetAttribute("Swing", -1.17)
	return "wedding rug, 2 washers, 1 crane"
end
