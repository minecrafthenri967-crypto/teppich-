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
	local bytes = buffer.len(original)
	-- Layers built once: wet = darkened, slightly blue dirt; foam = the user's foam texture over wet.
	local wet = buffer.create(bytes)
	for i = 0, bytes - 4, 4 do
		buffer.writeu8(wet, i, math.floor(buffer.readu8(original, i) * 0.6))
		buffer.writeu8(wet, i + 1, math.floor(buffer.readu8(original, i + 1) * 0.6))
		buffer.writeu8(wet, i + 2, math.min(255, math.floor(buffer.readu8(original, i + 2) * 0.6) + 12))
		buffer.writeu8(wet, i + 3, buffer.readu8(original, i + 3))
	end
	local foamed = buffer.create(bytes)
	buffer.copy(foamed, 0, wet)
	local foamImage, foamPixels = load(Global.images.foam)
	if foamImage and foamPixels and foamImage.Size == pixels then
		for i = 0, bytes - 4, 4 do
			-- 0.85: the dark dirt stays faintly visible through the foam so it still reads as "dirty"
			local a = buffer.readu8(foamPixels, i + 3) / 255 * 0.85
			for c = 0, 2 do
				local d = buffer.readu8(wet, i + c)
				buffer.writeu8(foamed, i + c, math.floor(d + (buffer.readu8(foamPixels, i + c) - d) * a))
			end
		end
	end
	if foamImage then foamImage:Destroy() end
	local layers: { [string]: buffer } = { wet = wet, foam = foamed }

	local gui, base, clip = GridRenderer.surface(carpet)
	local dirt = Instance.new("ImageLabel")
	dirt.BackgroundTransparency = 1
	dirt.Size = UDim2.fromScale(1, 1)
	dirt.ImageContent = Content.fromObject(image)
	dirt.Parent = base
	local rowBytes = pixels.X * 4
	return {
		apply = function(_, indices: {number}, layer: string)
			local source = layers[layer]
			-- WipeGrid returns row-major cells. Each horizontal run is one draw.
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
				local width, height = right - left, bottom - top
				if source then
					local run = buffer.create(width * height * 4)
					for y = 0, height - 1 do
						buffer.copy(run, y * width * 4, source, (top + y) * rowBytes + left * 4, width * 4)
					end
					image:WritePixelsBuffer(Vector2.new(left, top), Vector2.new(width, height), run)
				else -- clean: transparent, the clean rug below shows through
					image:DrawRectangle(Vector2.new(left, top), Vector2.new(width, height),
						Color3.new(), 1, Enum.ImageCombineType.Overwrite)
				end
				first = last + 1
			end
		end,
		fill = function(_, layer: string)
			local source = layers[layer]
			if source then
				image:WritePixelsBuffer(Vector2.zero, pixels, source)
			else
				image:DrawRectangle(Vector2.zero, pixels, Color3.new(), 1, Enum.ImageCombineType.Overwrite)
			end
		end,
		reset = function() image:WritePixelsBuffer(Vector2.zero, pixels, original) end,
		setReveal = function(_, fraction: number) GridRenderer.reveal(clip, base, fraction) end,
		destroy = function()
			gui:Destroy()
			image:Destroy()
		end,
	}
end

return MaskRenderer
