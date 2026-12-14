--!strict
local Global = require(game.ReplicatedStorage.Shared.Config.Global)
local GridRenderer = {}

-- The carpet's SurfaceGui. base (the clean rug + dirt on top) sits in clip, which cuts it for the roll reveal.
function GridRenderer.surface(carpet: BasePart): (SurfaceGui, ImageLabel, Frame)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "WipeSurface"
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(1024, 768)
	gui.LightInfluence = 0
	gui.Active = false
	gui.Parent = carpet
	local clip = Instance.new("Frame")
	clip.Name = "Clip"
	clip.Size = UDim2.fromScale(1, 1)
	clip.BackgroundTransparency = 1
	clip.ClipsDescendants = true
	clip.Parent = gui
	local base = Instance.new("ImageLabel")
	base.Size = UDim2.fromScale(1, 1)
	base.BackgroundTransparency = 1
	base.Image = Global.images.rugClean
	base.Parent = clip
	return gui, base, clip
end

-- shows the first `fraction` of the carpet along GUI X without squashing it
function GridRenderer.reveal(clip: Frame, base: GuiObject, fraction: number)
	local f = math.clamp(fraction, 0, 1)
	clip.Visible = f > 0
	if f > 0 then
		clip.Size = UDim2.fromScale(f, 1)
		base.Size = UDim2.fromScale(1 / f, 1)
	end
end

local DIRT_IMAGE = Global.images.rugDirt
local DIRT_PIXELS = Vector2.new(1024, 768)
local WET_COLOR = Color3.new(0.6, 0.6, 0.6)

-- Fallback without EditableImage: the dirt texture cut into side x side tiles,
-- each tile takes a layer once half of the gameplay cells under it have it.
function GridRenderer.new(carpet: BasePart, size: number)
	local gui, base, clip = GridRenderer.surface(carpet)
	local side = math.min(Global.fallbackTiles, size)
	local per = size // side -- gameplay cells per tile edge
	local showAt = math.ceil(per * per / 2)
	local tileRect = Vector2.new(DIRT_PIXELS.X / side, DIRT_PIXELS.Y / side)
	local cells: {ImageLabel} = {}
	local counts: { [string]: {number} } = {}
	for y = 0, side - 1 do
		for x = 0, side - 1 do
			local cell = Instance.new("ImageLabel")
			cell.BorderSizePixel = 0
			cell.BackgroundTransparency = 1
			cell.Image = DIRT_IMAGE
			cell.ImageRectSize = tileRect
			cell.ImageRectOffset = Vector2.new(x * tileRect.X, y * tileRect.Y)
			cell.Position = UDim2.fromScale(x / side, y / side)
			cell.Size = UDim2.fromScale(1 / side, 1 / side)
			cell.Parent = base
			table.insert(cells, cell)
		end
	end
	local function look(cell: ImageLabel, layer: string)
		cell.Visible = layer ~= "clean"
		cell.ImageColor3 = if layer == "dirt" then Color3.new(1, 1, 1) else WET_COLOR
		-- foam look without pixel access: white tile behind a faded wet tile
		cell.BackgroundColor3 = Color3.fromRGB(248, 248, 252)
		cell.BackgroundTransparency = if layer == "foam" then 0 else 1
		cell.ImageTransparency = if layer == "foam" then 0.65 else 0
	end
	local function lookAll(layer: string)
		table.clear(counts)
		for _, cell in cells do look(cell, layer) end
	end
	return {
		apply = function(_, indices: {number}, layer: string)
			local count = counts[layer]
			if not count then
				count = table.create(side * side, 0)
				counts[layer] = count
			end
			for _, index in indices do
				local i = (math.floor(index / size) // per) * side + (index % size) // per + 1
				count[i] += 1
				if count[i] == showAt then look(cells[i], layer) end
			end
		end,
		fill = function(_, layer: string) lookAll(layer) end,
		reset = function() lookAll("dirt") end,
		setReveal = function(_, fraction: number) GridRenderer.reveal(clip, base, fraction) end,
		destroy = function() gui:Destroy() end,
	}
end

return GridRenderer
