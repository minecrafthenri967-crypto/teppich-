--!strict
-- Kit: small part-building helpers for the map scripts (run in Studio's Edit mode only).
local Kit = {}

export type Look = { color: Color3, material: Enum.Material?, transparency: number?, reflectance: number?, collide: boolean?, shadow: boolean? }

local function finish(part: BasePart, parent: Instance, name: string, look: Look): any
	part.Name = name
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Color = look.color
	part.Material = look.material or Enum.Material.SmoothPlastic
	part.Transparency = look.transparency or 0
	part.Reflectance = look.reflectance or 0
	part.CanCollide = look.collide ~= false
	part.CanTouch = false
	part.CastShadow = look.shadow ~= false
	part.Parent = parent
	return part
end

function Kit.box(parent: Instance, name: string, size: Vector3, cf: CFrame, look: Look): Part
	local part = Instance.new("Part")
	part.Size = size
	part.CFrame = cf
	return finish(part, parent, name, look)
end

function Kit.wedge(parent: Instance, name: string, size: Vector3, cf: CFrame, look: Look): WedgePart
	local part = Instance.new("WedgePart")
	part.Size = size
	part.CFrame = cf
	return finish(part, parent, name, look)
end

-- upright cylinder (height along the CFrame's Y axis)
function Kit.cyl(parent: Instance, name: string, diameter: number, height: number, cf: CFrame, look: Look): Part
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(height, diameter, diameter)
	part.CFrame = cf * CFrame.Angles(0, 0, math.pi / 2)
	return finish(part, parent, name, look)
end

function Kit.ball(parent: Instance, name: string, diameter: number, cf: CFrame, look: Look): Part
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.one * diameter
	part.CFrame = cf
	return finish(part, parent, name, look)
end

-- a straight bar between two points
function Kit.bar(parent: Instance, name: string, a: Vector3, b: Vector3, thickness: number, look: Look): Part
	return Kit.box(parent, name, Vector3.new(thickness, thickness, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), look)
end

function Kit.model(parent: Instance, name: string): Model
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent
	return model
end

function Kit.folder(parent: Instance, name: string): Folder
	local old = parent:FindFirstChild(name)
	if old then old:Destroy() end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

function Kit.text(part: BasePart, face: Enum.NormalId, value: string, color: Color3, pixels: number?, font: Enum.Font?): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pixels or 40
	gui.LightInfluence = 0.35
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(0.94, 0.84)
	label.Position = UDim2.fromScale(0.03, 0.08)
	label.BackgroundTransparency = 1
	label.Font = font or Enum.Font.BuilderSansExtraBold
	label.TextScaled = true
	label.TextColor3 = color
	label.Text = value
	label.Parent = gui
	return label
end

function Kit.rgb(hex: string): Color3
	return Color3.fromHex(hex)
end

return Kit
