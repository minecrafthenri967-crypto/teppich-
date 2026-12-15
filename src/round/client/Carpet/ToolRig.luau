--!strict
-- ToolRig: the tool of the current step in the player's hand while walking around the carpet (spec 10f).
-- The head sits where the pointer hits the carpet plane, at most Global.work.reach studs from the root:
--   hose / shampoo: the spray gun is held at the right hand, its nozzle aimed at the head; one green hose
--     continues the gun's green stub along the floor to the hose reel on the wall (Hall.Props.hose_reel)
--   brush: a spinning floor pad (machine radius) with the bought tool model on top, a pole from the hand
--   squeegee: the squeegee model on a pole, its lip across the smoothed pull direction
-- While working the character faces the head (AutoRotate off); release() / unequip() give it back.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Global = require(ReplicatedStorage.Shared.Config.Global)

local ToolRig = {}
ToolRig.__index = ToolRig

local PARK = CFrame.new(0, -500, 0)
local POLE_COLOR = Color3.fromRGB(205, 205, 210)
local PAD_COLOR = Color3.fromRGB(38, 52, 92)
local SPIN_SPEED = 14 -- radians per second while working
local DIR_SMOOTHING = 10 -- 1/s, squeegee pull direction
-- spray gun model space (assets/blender/tools/scripts/contact_tools.py, export turned 60 deg about X;
-- checked against the mesh vertices): pivot = nozzle outlet
local GUN_GRIP = Vector3.new(0, 2.40, 2.31) -- middle of the yellow grip
local GUN_AIM = CFrame.lookAt(Vector3.zero, Vector3.new(0, -0.866, -0.5)) -- -Z = spray direction
local STUB_END = Vector3.new(0, 2.138, 3.336) -- end of the green hose stub
local STUB_DIR = Vector3.new(0, -0.243, 0.970)
local HOSE_COLOR = Color3.fromRGB(33, 143, 57) -- the stub's green in the gun texture (exact pixel match)
local HOSE_RADIUS = 0.09 -- the stub's radius
local HOSE_SPANS = { 3, 6, 18, 6 } -- segments: stub -> drop -> floor -> wall -> reel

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
		reel: BasePart?,
		hoseParts: { BasePart }, -- segments, then joint balls
		hoseFrames: { CFrame },
		hoseShown: boolean,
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
	local pole = part("Pole", POLE_COLOR, Enum.Material.Metal, folder)
	pole.Size = Vector3.new(0.12, 0.12, 1)
	local pad = part("Pad", PAD_COLOR, Enum.Material.SmoothPlastic, folder)
	pad.Shape = Enum.PartType.Cylinder -- plain pad; Task 4 gives the machine its look
	local hoseParts = {}
	local segments = 0
	for _, n in HOSE_SPANS do segments += n end
	for k = 1, 2 * segments - 1 do -- segments, then a ball at every inner joint so bends stay round
		local p = part("Hose", HOSE_COLOR, Enum.Material.Plastic, folder)
		if k <= segments then
			p.Shape = Enum.PartType.Cylinder
		else
			p.Shape = Enum.PartType.Ball
			p.Size = Vector3.one * 2 * HOSE_RADIUS
		end
		hoseParts[k] = p
	end
	folder.Parent = workspace
	local hall = workspace:FindFirstChild("Hall")
	local props = hall and hall:FindFirstChild("Props")
	local reelModel = props and props:FindFirstChild("hose_reel")
	local reel = if reelModel and reelModel:IsA("BasePart") then reelModel
		elseif reelModel then reelModel:FindFirstChildWhichIsA("BasePart", true)
		else nil
	if not reel then warn("ToolRig: Hall.Props.hose_reel missing, the hose ends on the floor") end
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
		reel = reel,
		hoseParts = hoseParts,
		hoseFrames = table.create(#hoseParts, PARK),
		hoseShown = true,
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

function ToolRig._hideHose(self: ToolRig)
	if not self.hoseShown then return end
	self.hoseShown = false
	table.clear(self.hoseFrames)
	for k = 1, #self.hoseParts do self.hoseFrames[k] = PARK end
	workspace:BulkMoveTo(self.hoseParts, self.hoseFrames, Enum.BulkMoveMode.FireCFrameChanged)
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
	self:_hideHose()
end

local function characterParts(self: ToolRig): (BasePart?, Humanoid?, Vector3?)
	local character = self.player.Character
	if not character then return nil, nil, nil end
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	local grip = hand and hand:FindFirstChild("RightGripAttachment")
	local handPos = if grip and grip:IsA("Attachment") then grip.WorldPosition
		elseif hand and hand:IsA("BasePart") then hand.Position
		else nil
	return if root and root:IsA("BasePart") then root else nil, humanoid, handPos
end

-- the spray line runs this far beside the grip (the barrel is not in line with the hand)
local GUN_OFFSET = (-GUN_GRIP - (-GUN_GRIP):Dot(GUN_AIM.LookVector) * GUN_AIM.LookVector).Magnitude

-- Gun pivot with the grip at the hand, upright, its spray line through target. In the vertical plane through
-- the target the aim angle is elevation - asin(offset / distance). A target closer than the gun is long gets a
-- steep downward aim instead (the nozzle hangs above it; the jet is drawn to the target anyway).
local function gunPivot(handPos: Vector3, target: Vector3, scale: number, facing: Vector3): CFrame
	local toTarget = target - handPos
	local flat = Vector3.new(toTarget.X, 0, toTarget.Z)
	local ahead = if flat.Magnitude > 1e-3 then flat.Unit else facing
	local distance = math.max(toTarget.Magnitude, GUN_OFFSET * scale + 1e-3)
	local theta = math.atan2(toTarget.Y, flat.Magnitude) - math.asin(GUN_OFFSET * scale / distance)
	local length = (GUN_GRIP * scale).Magnitude
	if distance < length + 0.3 then theta = math.rad(-75) end
	local aim = ahead * math.cos(theta) + Vector3.yAxis * math.sin(theta)
	local turn = CFrame.lookAt(Vector3.zero, aim) * GUN_AIM:Inverse()
	return CFrame.new(handPos) * turn * CFrame.new(-GUN_GRIP * scale)
end

-- Catmull-Rom point between p1 and p2
local function spline(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: number): Vector3
	local t2, t3 = t * t, t * t * t
	return 0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (3 * p1 - p0 - 3 * p2 + p3) * t3)
end

-- The green hose: from the stub end (continuing its direction) down to the floor, along the floor to
-- the wall under the reel and up into it. Lies on the carpet where it crosses it.
function ToolRig._layHose(self: ToolRig, pivot: CFrame, surfaceY: ((Vector3) -> number)?)
	local stubEnd = pivot:PointToWorldSpace(STUB_END * self.modelScale)
	local stubDir = pivot:VectorToWorldSpace(STUB_DIR)
	local function ground(p: Vector3): number
		return (if surfaceY then surfaceY(p) else p.Y) + HOSE_RADIUS
	end
	local drop = stubEnd + stubDir * 0.7
	local reel = self.reel
	local exit: Vector3
	local toWall: Vector3
	if reel then
		local flat = Vector3.new(stubEnd.X - reel.Position.X, 0, stubEnd.Z - reel.Position.Z)
		toWall = if flat.Magnitude > 0.01 then -flat.Unit else Vector3.xAxis
		exit = reel.Position - toWall * 0.55 - Vector3.yAxis * 0.75 -- lower front of the drum, facing the hall
	else
		toWall = Vector3.new(stubDir.X, 0, stubDir.Z).Unit
		exit = drop + toWall * 3
	end
	local onFloor = Vector3.new(drop.X, 0, drop.Z) + toWall * 0.8
	onFloor = Vector3.new(onFloor.X, ground(onFloor), onFloor.Z)
	local atWall = Vector3.new(exit.X, 0, exit.Z) - toWall * 0.9
	atWall = Vector3.new(atWall.X, ground(atWall), atWall.Z)
	local points = { stubEnd - stubDir, stubEnd, drop, onFloor, atWall, exit, exit + Vector3.yAxis }
	local samples = { stubEnd }
	for span = 1, 4 do
		local p0, p1, p2, p3 = points[span], points[span + 1], points[span + 2], points[span + 3]
		for k = 1, HOSE_SPANS[span] do
			local p = spline(p0, p1, p2, p3, k / HOSE_SPANS[span])
			if span >= 2 and span <= 3 then p = Vector3.new(p.X, math.max(p.Y, ground(p)), p.Z) end -- never under the floor
			table.insert(samples, p)
		end
	end
	local parts, frames = self.hoseParts, self.hoseFrames
	local segments = #samples - 1
	for k = 1, segments do
		local a, b = samples[k], samples[k + 1]
		local length = (b - a).Magnitude
		local seg = parts[k]
		seg.Size = Vector3.new(math.max(0.01, length), 2 * HOSE_RADIUS, 2 * HOSE_RADIUS)
		-- the cylinder axis is X: turn lookAt's -Z onto +X
		frames[k] = if length > 1e-4 then CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0) else CFrame.new(a)
		if k < segments then frames[segments + k] = CFrame.new(b) end
	end
	self.hoseShown = true
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Pointer point on the carpet plane (or nil). Clamps it to the reach, places and turns the tool.
-- surfaceY: the visible surface height under a point (carpet with crust, or the floor).
-- working: the button is held (spins the machine, turns the character).
function ToolRig.aim(self: ToolRig, worldHit: Vector3?, surfaceY: ((Vector3) -> number)?, working: boolean?, dt: number?)
	local root, humanoid, handPos = characterParts(self)
	local model = self.model
	local stepId = self.stepId
	local holdsGun = stepId == "hose" or stepId == "shampoo"
	if not worldHit or not root or not model or not stepId then
		self.head = nil
		self.lastHead = nil
		self:release()
		self.pole.CFrame = PARK
		self.pad.CFrame = PARK
		if model and holdsGun and root and handPos then -- no pointer (touch released): the gun stays in hand
			local pivot = gunPivot(handPos, root.Position + root.CFrame.LookVector * 6 - Vector3.yAxis * 3, self.modelScale, root.CFrame.LookVector)
			model:PivotTo(pivot)
			self:_layHose(pivot, surfaceY)
		else
			if model then model:PivotTo(PARK) end
			self:_hideHose()
		end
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

	local hand = handPos or root.Position + Vector3.yAxis
	self.pad.CFrame = PARK
	if holdsGun then
		local pivot = gunPivot(hand, head, self.modelScale, root.CFrame.LookVector)
		model:PivotTo(pivot)
		self:_layHose(pivot, surfaceY)
		self.pole.CFrame = PARK
	else
		self:_hideHose()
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
		local length = (hand - top).Magnitude
		self.pole.Size = Vector3.new(0.12, 0.12, math.max(0.1, length))
		self.pole.CFrame = CFrame.lookAt((hand + top) / 2, top)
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
end

return ToolRig
