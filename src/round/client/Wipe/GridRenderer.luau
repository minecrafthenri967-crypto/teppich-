--!strict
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
	base.Image = "rbxassetid://99202849926599"
	base.Parent = gui
	return gui, base
end

function GridRenderer.new(carpet: BasePart, size: number)
	local gui, base = GridRenderer.surface(carpet)
	local side = math.min(32, size)
	local cells: {Frame} = {}
	for y = 0, side - 1 do
		for x = 0, side - 1 do
			local cell = Instance.new("Frame")
			cell.BorderSizePixel = 0
			cell.BackgroundColor3 = Color3.fromRGB(95, 65, 39)
			cell.Position = UDim2.fromScale(x / side, y / side)
			cell.Size = UDim2.fromScale(1 / side, 1 / side)
			cell.Parent = base
			table.insert(cells, cell)
		end
	end
	return {
		apply = function(_, indices: {number})
			for _, index in indices do
				local x = math.floor((index % size) * side / size)
				local y = math.floor(math.floor(index / size) * side / size)
				cells[y * side + x + 1].Visible = false
			end
		end,
		resetDirty = function()
			for _, cell in cells do cell.Visible = true end
		end,
		destroy = function() gui:Destroy() end,
	}
end

return GridRenderer
