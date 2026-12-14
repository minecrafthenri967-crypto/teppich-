--!strict
-- The held tool: its model hovers with the bristle tips on the pointer hit point,
-- a flat ring shows exactly the area that gets cleaned, and it wiggles while scrubbing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ToolCursor = {}

-- Toothbrush tuft length in studs at model scale 1 (assets/blender/tools/REPORT.md). Matching the
-- cleaning circle to the head LENGTH (not width) keeps the brush small next to what it erases.
local FOOTPRINT_LENGTH = 0.894
local HANDLE_YAW = math.rad(115)

function ToolCursor.new(carpet: BasePart, gridSize: number)
	local toolsFolder = ReplicatedStorage:WaitForChild("Tools", 10)
	local model: Model? = nil
	local modelId = ""
	local ring = Instance.new("Part")
	ring.Name = "WipeFootprint"
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CastShadow = false
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(255, 255, 255)
	ring.Transparency = 1
	ring.Parent = workspace
	-- One grid cell in studs, averaged over both axes (the rug is 8 x 6, the grid square).
	local cellStuds = (carpet.Size.X + carpet.Size.Z) / 2 / gridSize
	local wiggle = 0

	local function ensureModel(toolId: string)
		if modelId == toolId and model then return end
		if model then model:Destroy() model = nil end
		modelId = toolId
		local source = toolsFolder and (toolsFolder:FindFirstChild(toolId) or toolsFolder:FindFirstChild("toothbrush"))
		if source and source:IsA("Model") then
			local clone = source:Clone()
			for _, d in clone:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide = false
					d.CanQuery = false
					d.CastShadow = false
				end
			end
			clone.Parent = workspace
			model = clone
		end
	end

	local self = {}

	-- hit: world point on the carpet; radiusCells: cleaning radius; moving: pointer moved since last frame;
	-- yaw (squeegee): fixed turn that points the model's -Z along the pull, replaces handle yaw and wiggle
	function self.show(_, hit: Vector3, radiusCells: number, modelId: string, moving: boolean, yaw: number?)
		ensureModel(modelId)
		local radius = radiusCells * cellStuds
		local up = carpet.CFrame.UpVector
		ring.Size = Vector3.new(0.02, radius * 2, radius * 2)
		ring.CFrame = CFrame.new(hit + up * 0.03) * CFrame.fromMatrix(Vector3.zero, up, carpet.CFrame.RightVector)
		ring.Transparency = 0.55
		if model then
			-- each tool model carries its contact length (studs at scale 1) as attribute FootprintLength
			local footprint = model:GetAttribute("FootprintLength")
			model:ScaleTo(math.max(0.1, radius * 2 / (if type(footprint) == "number" then footprint else FOOTPRINT_LENGTH)))
			if moving then wiggle += 0.9 end
			-- Model pivot = bristle tips, handle along -X: yaw 115° points the handle toward the player, slightly right.
			local turn = yaw or HANDLE_YAW + math.sin(wiggle) * math.rad(8)
			local hover = model:GetAttribute("HoverHeight")
			local lift = up * (if type(hover) == "number" then hover else 0)
			model:PivotTo(CFrame.new(hit + lift) * carpet.CFrame.Rotation * CFrame.Angles(0, turn, 0))
		end
	end

	-- the spray gun's nozzle (attachment "Nozzle"), if the current model has one
	function self.nozzle(_): Attachment?
		local found = model and model:FindFirstChild("Nozzle", true)
		return if found and found:IsA("Attachment") then found else nil
	end

	function self.hide(_)
		ring.Transparency = 1
		if model then model:PivotTo(CFrame.new(0, -500, 0)) end
	end

	function self.destroy(_)
		ring:Destroy()
		if model then model:Destroy() end
	end

	self:hide()
	return self
end

return ToolCursor
