--!strict
local AssetService = game:GetService("AssetService")
local Global = require(game.ReplicatedStorage.Shared.Config.Global)
local GridRenderer = require(script.Parent.GridRenderer)
local MaskRenderer = {}

local function load(id: string): (EditableImage?, buffer?)
	local ok, image = pcall(function()
		return AssetService:CreateEditableImageAsync(Content.fromUri(id))
	end)
	if not ok or not image then return nil, nil end
	local readable, pixels = pcall(function() return image:ReadPixelsBuffer(Vector2.zero, image.Size) end)
	if not readable then
		image:Destroy()
		return nil, nil
	end
	return image, pixels
end

function MaskRenderer.new(carpet: BasePart, size: number)
	local image, original = load(Global.images.rugDirt)
	if not image or not original then return nil end
	local pixels = image.Size
	-- Foamed layer = the user's foam texture alpha-blended over the dirt, built once.
	local foamed = buffer.create(buffer.len(original))
	buffer.copy(foamed, 0, original)
	local foamImage, foamPixels = load(Global.images.foam)
	if foamImage and foamPixels and foamImage.Size == pixels then
		for i = 0, buffer.len(original) - 4, 4 do
			-- 0.85: the dark dirt stays faintly visible through the foam so it still reads as "dirty"
			local a = buffer.readu8(foamPixels, i + 3) / 255 * 0.85
			for c = 0, 2 do
				local d = buffer.readu8(original, i + c)
				buffer.writeu8(foamed, i + c, math.floor(d + (buffer.readu8(foamPixels, i + c) - d) * a))
			end
		end
	end
	if foamImage then foamImage:Destroy() end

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
		foam = function() image:WritePixelsBuffer(Vector2.zero, pixels, foamed) end,
		destroy = function()
			gui:Destroy()
			image:Destroy()
		end,
	}
end

return MaskRenderer
