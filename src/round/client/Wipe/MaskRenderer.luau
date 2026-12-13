--!strict
local AssetService = game:GetService("AssetService")
local Global = require(game.ReplicatedStorage.Shared.Config.Global)
local GridRenderer = require(script.Parent.GridRenderer)
local MaskRenderer = {}

function MaskRenderer.new(carpet: BasePart, size: number)
	local ok, image = pcall(function()
		return AssetService:CreateEditableImageAsync(Content.fromUri(Global.images.rugDirt))
	end)
	if not ok or not image then return nil end
	local pixels = image.Size
	local readable, original = pcall(function() return image:ReadPixelsBuffer(Vector2.zero, pixels) end)
	if not readable then
		image:Destroy()
		return nil
	end
	local gui, base = GridRenderer.surface(carpet)
	local dirt = Instance.new("ImageLabel")
	dirt.BackgroundTransparency = 1
	dirt.Size = UDim2.fromScale(1, 1)
	dirt.ImageContent = Content.fromObject(image)
	dirt.Parent = base
	return {
		apply = function(_, indices: {number})
			-- WipeGrid returns row-major cells. Clear each horizontal run in one draw.
			local first = 1
			while first <= #indices do
				local index = indices[first]
				local row = math.floor(index / size)
				local last = first
				while last < #indices and indices[last + 1] == indices[last] + 1
					and math.floor(indices[last + 1] / size) == row do
					last += 1
				end
				local left = math.floor(index % size * pixels.X / size)
				local right = math.floor((indices[last] % size + 1) * pixels.X / size)
				local top = math.floor(row * pixels.Y / size)
				local bottom = math.floor((row + 1) * pixels.Y / size)
				image:DrawRectangle(Vector2.new(left, top), Vector2.new(right-left, bottom-top),
					Color3.new(), 1, Enum.ImageCombineType.Overwrite)
				first = last + 1
			end
		end,
		resetDirty = function() image:WritePixelsBuffer(Vector2.zero, pixels, original) end,
		destroy = function()
			gui:Destroy()
			image:Destroy()
		end,
	}
end

return MaskRenderer
