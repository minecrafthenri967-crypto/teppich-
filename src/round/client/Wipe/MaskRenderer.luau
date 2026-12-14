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
	-- Foamed variant of the dirt layer, built once: dirt blended toward white with a bubbly pattern.
	local foamed = buffer.create(buffer.len(original))
	local w = pixels.X
	for i = 0, buffer.len(original) - 4, 4 do
		local p = i // 4
		local x, y = p % w, p // w
		local bubbles = (math.sin(x * 0.11) + math.sin(y * 0.13) + math.sin((x + y) * 0.07)) / 3
		local k = 0.72 + 0.22 * bubbles
		for c = 0, 2 do
			local v = buffer.readu8(original, i + c)
			buffer.writeu8(foamed, i + c, math.floor(v + (248 - v) * k))
		end
		buffer.writeu8(foamed, i + 3, 255)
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
		foam = function() image:WritePixelsBuffer(Vector2.zero, pixels, foamed) end,
		destroy = function()
			gui:Destroy()
			image:Destroy()
		end,
	}
end

return MaskRenderer
