--!strict
-- ToolRig: the tool of the current step in the player's hand while walking around the carpet (spec 10f).
-- The head sits where the pointer hits the carpet plane, at most Global.work.reach studs from the root:
--   hose / shampoo: the spray gun hovers over the spot, a hose (Beam) runs from the right hand to it
--   brush: a spinning floor pad (machine radius) with the bought tool model on top, a pole from the hand
--   squeegee: the squeegee model on a pole, its lip across the smoothed pull direction
-- While working the character faces the head (AutoRotate off); release() / unequip() give it back.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Global = require(ReplicatedStorage.Shared.Config.Global)

local ToolRig = {}
ToolRig.__index = ToolRig

local PARK = CFrame.new(0, -500, 0)
local POLE_COLOR = Color3.fromRGB(205, 205, 210)
local HOSE_COLOR = Color3.fromRGB(40, 44, 52)
local PAD_COLOR = Color3.fromRGB(38, 52, 92)
local SPIN_SPEED = 14 -- radians per second while working
local DIR_SMOOTHING = 10 -- 1/s, squeegee pull direction

export type ToolRig = typeof(setmetatable(
	{} :: {
		player: Player,
		tools: Instance?,
		folder: Folder,
		stepId: string?,
		machineId: string?,
		model: Model?,
		modelScale: number,
		pole: Part,
		pad: Part,
		handAttachment: Attachment,
		gunAttachment: Attachment,
		hose: Beam,
		head: Vector3?,
		pull: Vector3, -- smoothed horizontal pull direction (squeegee)
		lastHead: Vector3?,
		spin: number,
		working: boolean,
		humanoid: Humanoid?,
		padRadius: number,
	},
	ToolRig
))

local function part(name: string, color: Color3, material: Enum.Material, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Color = color
	p.Material = material
	p.CFrame = PARK
	p.Parent = parent
	return p
end

function ToolRig.new(player: Player): ToolRig
	local folder = Instance.new("Folder")
	folder.Name = "ToolRig"
	folder.Parent = workspace
	local pole = part("Pole", POLE_COLOR, Enum.Material.Metal, folder)
	pole.Size = Vector3.new(0.12, 0.12, 1)
	local pad = part("Pad", PAD_COLOR, Enum.Material.SmoothPlastic, folder)
	pad.Shape = Enum.PartType.Cylinder -- plain pad; Task 4 gives the machine its look
	local gunAttachment = Instance.new("Attachment")
	gunAttachment.Name = "HoseEnd"
	gunAttachment.Parent = workspace.Terrain
	local handAttachment = Instance.new("Attachment")
	handAttachment.Name = "HoseStart"
	handAttachment.Parent = workspace.Terrain
	local hose = Instance.new("Beam")
	hose.Attachment0 = handAttachment
	hose.Attachment1 = gunAttachment
	hose.Width0, hose.Width1 = 0.14, 0.14
	hose.Color = ColorSequence.new(HOSE_COLOR)
	hose.Transparency = NumberSequence.new(0)
	hose.LightInfluence = 1
	hose.FaceCamera = true
	hose.CurveSize0, hose.CurveSize1 = 0.8, -0.8 -- sags like a hose
	hose.Segments = 12
	hose.Enabled = false
	hose.Parent = workspace.Terrain
	return setmetatable({
		player = player,
		tools = ReplicatedStorage:WaitForChild("Tools", 10),
		folder = folder,
		stepId = nil,
		machineId = nil,
		model = nil,
		modelScale = 1,
		pole = pole,
		pad = pad,
		handAttachment = handAttachment,
		gunAttachment = gunAttachment,
		hose = hose,
		head = nil,
		pull = Vector3.zAxis,
		lastHead = nil,
		spin = 0,
		working = false,
		humanoid = nil,
		padRadius = 1,
	}, ToolRig)
end

local function modelIdFor(stepId: string, machineId: string?): string
	if stepId == "hose" or stepId == "shampoo" then return "sprayGun" end
	if stepId == "squeegee" then return "squeegee" end
	return machineId or "toothbrush"
end

-- Takes the step's tool in hand. machineId: the bought tool (brush step). padRadius: machine radius in studs.
function ToolRig.equip(self: ToolRig, stepId: string, machineId: string?, padRadius: number?)
	self.padRadius = padRadius or self.padRadius
	local modelId = modelIdFor(stepId, machineId)
	if self.model and modelIdFor(self.stepId or "", self.machineId) == modelId then
		self.stepId, self.machineId = stepId, machineId
		return
	end
	self:unequip()
	self.stepId, self.machineId = stepId, machineId
	local source = self.tools and (self.tools:FindFirstChild(modelId) or self.tools:FindFirstChild("toothbrush"))
	if not source or not source:IsA("Model") then
		warn("ToolRig: tool model missing:", modelId)
		return
	end
	local clone = source:Clone()
	for _, d in clone:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
		end
	end
	local scale = 1
	if stepId == "squeegee" then
		local footprint = clone:GetAttribute("FootprintLength")
		local width = 2 * Global.squeegee.halfWidth * Global.carpet.width / Global.carpet.simW
		scale = width / (if type(footprint) == "number" then footprint else 3.8)
	elseif stepId == "brush" then
		local _, size = clone:GetBoundingBox()
		scale = 1.8 * self.padRadius / math.max(size.X, size.Z, 0.1) -- the tool stands inside the pad
	end
	clone:ScaleTo(math.max(0.05, scale))
	self.modelScale = scale
	clone:PivotTo(PARK)
	clone.Parent = self.folder
	self.model = clone
end

-- Puts the tool away (walked off, died, step finished). Gives the character its turning back.
function ToolRig.unequip(self: ToolRig)
	self:release()
	if self.model then
		self.model:Destroy()
		self.model = nil
	end
	self.stepId, self.machineId = nil, nil
	self.head = nil
	self.lastHead = nil
	self.pole.CFrame = PARK
	self.pad.CFrame = PARK
	self.hose.Enabled = false
end

local function characterParts(self: ToolRig): (BasePart?, Humanoid?, BasePart?)
	local character = self.player.Character
	if not character then return nil, nil, nil end
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	return if root and root:IsA("BasePart") then root else nil,
		humanoid,
		if hand and hand:IsA("BasePart") then hand else nil
end

-- Pointer point on the carpet plane (or nil). Clamps it to the reach, places and turns the tool.
-- surfaceY: the carpet surface height under the clamped point (crust included).
-- working: the button is held (spins the machine, turns the character).
function ToolRig.aim(self: ToolRig, worldHit: Vector3?, surfaceY: ((Vector3) -> number)?, working: boolean?, dt: number?)
	local root, humanoid, hand = characterParts(self)
	if not worldHit or not root or not self.model or not self.stepId then
		self.head = nil
		self.lastHead = nil
		self:release()
		if self.model then self.model:PivotTo(PARK) end
		self.pole.CFrame = PARK
		self.pad.CFrame = PARK
		self.hose.Enabled = false
		return
	end
	local step = dt or 1 / 60
	-- clamp to reach (horizontal), keep the plane height
	local flat = Vector3.new(worldHit.X - root.Position.X, 0, worldHit.Z - root.Position.Z)
	local reach = Global.work.reach
	if flat.Magnitude > reach then flat = flat.Unit * reach end
	local head = Vector3.new(root.Position.X + flat.X, worldHit.Y, root.Position.Z + flat.Z)
	if surfaceY then head = Vector3.new(head.X, surfaceY(head), head.Z) end
	-- smoothed pull direction from the head movement
	local last = self.lastHead
	if last then
		local delta = Vector3.new(head.X - last.X, 0, head.Z - last.Z)
		if delta.Magnitude > 0.01 then
			local k = 1 - math.exp(-step * DIR_SMOOTHING)
			local blended = self.pull:Lerp(delta.Unit, k)
			if blended.Magnitude > 1e-3 then self.pull = blended.Unit end
		end
	end
	self.lastHead = head
	self.head = head

	local model = self.model :: Model
	local toPlayer = Vector3.new(root.Position.X - head.X, 0, root.Position.Z - head.Z)
	local facing = if toPlayer.Magnitude > 0.05 then toPlayer.Unit else Vector3.zAxis
	local handPos = if hand then hand.Position else root.Position + Vector3.yAxis
	local stepId = self.stepId
	self.hose.Enabled = false
	self.pad.CFrame = PARK
	if stepId == "hose" or stepId == "shampoo" then
		-- gun hovers over the spot, nozzle (pivot) above it, its handle (+Z) toward the player
		local hover = model:GetAttribute("HoverHeight")
		local lift = (if type(hover) == "number" then hover else 1) * self.modelScale
		local cf = CFrame.lookAt(head + Vector3.yAxis * lift, head + Vector3.yAxis * lift - facing)
		model:PivotTo(cf)
		self.gunAttachment.WorldPosition = cf:PointToWorldSpace(Vector3.new(0, 2.6, 2.9) * self.modelScale)
		self.handAttachment.WorldPosition = handPos
		self.hose.Enabled = true
		self.pole.CFrame = PARK
	else
		local top: Vector3
		if stepId == "brush" then
			if working then self.spin += step * SPIN_SPEED end
			local r = self.padRadius
			self.pad.Size = Vector3.new(0.14, 2 * r, 2 * r)
			self.pad.CFrame = CFrame.new(head + Vector3.yAxis * 0.07) * CFrame.Angles(0, self.spin, math.pi / 2)
			model:PivotTo(CFrame.new(head + Vector3.yAxis * 0.14) * CFrame.Angles(0, self.spin, 0))
			top = head + Vector3.yAxis * 0.5
		else -- squeegee: +Z along the pull, lip across it
			model:PivotTo(CFrame.lookAt(head, head - self.pull))
			top = head + Vector3.yAxis * 0.25
		end
		local length = (handPos - top).Magnitude
		self.pole.Size = Vector3.new(0.12, 0.12, math.max(0.1, length))
		self.pole.CFrame = CFrame.lookAt((handPos + top) / 2, top)
	end
	-- face the head while working
	if working and humanoid then
		self.working = true
		self.humanoid = humanoid
		humanoid.AutoRotate = false
		local look = Vector3.new(head.X, root.Position.Y, head.Z)
		if (look - root.Position).Magnitude > 0.2 then
			root.CFrame = CFrame.lookAt(root.Position, look)
		end
	elseif self.working then
		self:release()
	end
end

-- Stops working: the character turns by itself again.
function ToolRig.release(self: ToolRig)
	if self.working then
		self.working = false
		local humanoid = self.humanoid
		if humanoid and humanoid.Parent then humanoid.AutoRotate = true end
		self.humanoid = nil
	end
end

function ToolRig.headPosition(self: ToolRig): Vector3?
	return self.head
end

-- Direction along the squeegee lip (across the smoothed pull), or nil without a head.
function ToolRig.bladeDirection(self: ToolRig): Vector3?
	if not self.head then return nil end
	return self.pull:Cross(Vector3.yAxis).Unit
end

-- The spray gun's nozzle (attachment "Nozzle"), if the held model has one.
function ToolRig.nozzle(self: ToolRig): Attachment?
	local found = self.model and self.model:FindFirstChild("Nozzle", true)
	return if found and found:IsA("Attachment") then found else nil
end

function ToolRig.destroy(self: ToolRig)
	self:unequip()
	self.folder:Destroy()
	self.hose:Destroy()
	self.handAttachment:Destroy()
	self.gunAttachment:Destroy()
end

return ToolRig
