--!strict
local Global = require(game.ReplicatedStorage.Shared.Config.Global)
local GridRenderer = {}

function GridRenderer.surface(carpet: BasePart)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "WipeSurface"
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(1024, 768)
	gui.LightInfluence = 0
	gui.Active = false
	gui.Parent = carpet
	local base = Instance.new("ImageLabel")
	base.Size = UDim2.fromScale(1, 1)
	base.BackgroundTransparency = 1
	base.Image = Global.images.rugClean
	base.Parent = gui
	return gui, base
end

local DIRT_IMAGE = Global.images.rugDirt
local DIRT_PIXELS = Vector2.new(1024, 768)

-- Fallback without EditableImage: the dirt texture cut into side x side tiles,
-- each tile disappears once half of the gameplay cells under it are clean.
function GridRenderer.new(carpet: BasePart, size: number)
	local gui, base = GridRenderer.surface(carpet)
	local side = math.min(Global.fallbackTiles, size)
	local per = size // side -- gameplay cells per tile edge
	local hideAt = math.ceil(per * per / 2)
	local tileRect = Vector2.new(DIRT_PIXELS.X / side, DIRT_PIXELS.Y / side)
	local cells: {ImageLabel} = {}
	local cleaned: {number} = table.create(side * side, 0)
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
	return {
		apply = function(_, indices: {number})
			for _, index in indices do
				local i = (math.floor(index / size) // per) * side + (index % size) // per + 1
				cleaned[i] += 1
				if cleaned[i] == hideAt then cells[i].Visible = false end
			end
		end,
		resetDirty = function()
			for i, cell in cells do
				cell.Visible = true
				cell.BackgroundTransparency = 1
				cell.ImageTransparency = 0
				cleaned[i] = 0
			end
		end,
		-- foam look without pixel access: white tile behind a faded dirt tile
		foam = function()
			for _, cell in cells do
				cell.BackgroundColor3 = Color3.fromRGB(248, 248, 252)
				cell.BackgroundTransparency = 0
				cell.ImageTransparency = 0.65
			end
		end,
		destroy = function() gui:Destroy() end,
	}
end

return GridRenderer
