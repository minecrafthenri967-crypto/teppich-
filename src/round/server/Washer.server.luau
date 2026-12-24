--!strict
-- Washer: the carpet washing machines in the hall (WasherBelt.machines in Workspace.IndustrialHallArea).
-- A player who carries a dirty roll lays it on the infeed (ProximityPrompt). The belt runs, the brushes spin, bubbles
-- rise; the carpet rides through and leaves over the chute. The per-frame motion (slats, brushes) is on the clients
-- (Washer.client.luau, switched by the model attribute Busy); the server owns the carpet, the bubbles and the busy flag.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Global = require(ReplicatedStorage.Shared.Config.Global)
local Texts = require(ReplicatedStorage.Shared.Texts)
local WasherBelt = require(ReplicatedStorage.Shared.WasherBelt)

local TRIGGER_RANGE = 14 -- studs from the infeed, server check on top of the prompt's own distance

local area = Workspace:WaitForChild("IndustrialHallArea", 30)
local consume = script.Parent:WaitForChild("ConsumeCarriedCarpet", 30)
if not (area and consume and consume:IsA("BindableFunction")) then
	warn("Washer: IndustrialHallArea or Round's ConsumeCarriedCarpet missing, washers disabled")
	return
end
local consumeCarpet = consume :: BindableFunction
local washerDone = script.Parent:WaitForChild("WasherDone") :: BindableEvent

-- one machine; number: a player may use it from the washing machine with this number on
local function run(model: Model, number: number)
	local beltFrame = model:WaitForChild("BeltFrame", 30) :: BasePart
	if not beltFrame then return end
	local scale = model:GetScale() -- the model is scaled in the place; all machine-space lengths follow
	if not model:FindFirstChild("BeltSlats") then
		WasherBelt.buildSlats(beltFrame.CFrame, model, scale) -- the place normally has them already; this is the fallback
	end

	-- the infeed prompt, floating above the front edge of the belt
	local promptAnchor = Instance.new("Part")
	promptAnchor.Name = "PromptAnchor"
	promptAnchor.Size = Vector3.new(1, 1, 1)
	promptAnchor.Transparency = 1
	promptAnchor.Anchored = true
	promptAnchor.CanCollide = false
	promptAnchor.CanQuery = false
	promptAnchor.CanTouch = false
	promptAnchor.CFrame = beltFrame.CFrame * CFrame.new(0, 3.6 * scale, 9.4 * scale)
	promptAnchor.Parent = model

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = Texts.washer_prompt
	prompt.ObjectText = Texts.washer_object
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = promptAnchor

	-- bubbles: over the brushes and (fewer) over the tub
	local function bubbleZone(name: string, centreY: number, z: number, size: Vector3, rate: number): ParticleEmitter
		local zone = Instance.new("Part")
		zone.Name = name
		zone.Size = size * scale
		zone.Transparency = 1
		zone.Anchored = true
		zone.CanCollide = false
		zone.CanQuery = false
		zone.CanTouch = false
		zone.CFrame = WasherBelt.cframeAt(beltFrame.CFrame, Vector2.new(centreY, z), Vector2.new(1, 0), scale)
		zone.Parent = model
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = Global.images.washerBubble
		emitter.Enabled = false
		emitter.Rate = rate
		emitter.Lifetime = NumberRange.new(1.6, 2.8)
		emitter.Speed = NumberRange.new(1.2 * scale, 2.6 * scale)
		emitter.SpreadAngle = Vector2.new(18, 18)
		emitter.Acceleration = Vector3.new(0, 0.8 * scale, 0)
		emitter.Drag = 0.6
		emitter.Shape = Enum.ParticleEmitterShape.Box
		emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		emitter.EmissionDirection = Enum.NormalId.Top
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.3 * scale),
			NumberSequenceKeypoint.new(0.5, 1.1 * scale),
			NumberSequenceKeypoint.new(1, 0.8 * scale),
		})
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.12, 0.25),
			NumberSequenceKeypoint.new(0.75, 0.45),
			NumberSequenceKeypoint.new(1, 1),
		})
		emitter.LightEmission = 0.25
		emitter.RotSpeed = NumberRange.new(-30, 30)
		emitter.Parent = zone
		return emitter
	end
	local emitters = {
		bubbleZone("BubbleZoneInfeed", -6.0, 2.9, Vector3.new(13.5, 0.3, 4.5), 16), -- in front, where the player sees them
		bubbleZone("BubbleZoneBrushes", 0.2, 3.1, Vector3.new(13.5, 0.3, 4.2), 22),
		bubbleZone("BubbleZoneTub", 3.6, 2.9, Vector3.new(13.5, 0.3, 2.4), 8),
	}
	local function setBubbles(on: boolean)
		for _, emitter in emitters do
			emitter.Enabled = on
		end
	end

	local busy = false

	local frames = WasherBelt.stops(beltFrame.CFrame, scale)
	local carpetSize = WasherBelt.carpetSize * scale

	-- A light surface behind the finished rug keeps open areas and cutouts readable.
	local outlet = Instance.new("Part")
	outlet.Name = "CleanOutlet"
	outlet.Size = Vector3.new(carpetSize.X + 0.6 * scale, 0.08 * scale, carpetSize.Z + 0.45 * scale)
	outlet.CFrame = frames[#frames] * CFrame.new(0, -(carpetSize.Y + outlet.Size.Y) / 2 - 0.02 * scale, 0)
	outlet.Color = Color3.fromRGB(247, 246, 242)
	outlet.Material = Enum.Material.SmoothPlastic
	outlet.Anchored = true
	outlet.CanCollide = false
	outlet.CanQuery = false
	outlet.CanTouch = false
	outlet.CastShadow = false
	outlet.Parent = model

	local function runCycle(player: Player, variant: number)
		busy = true
		model:SetAttribute("Busy", true) -- clients start the slats and brushes
		setBubbles(true)
		local carpet = WasherBelt.newCarpet(variant, scale)
		carpet.CFrame = frames[1]
		carpet.Parent = model
		WasherBelt.ride(carpet, beltFrame.CFrame, scale)
		washerDone:Fire(player) -- Round pays the clean carpet
		task.wait(1.4) -- give the clean carpet time to be seen at the outlet
		carpet:Destroy()
		task.wait(1.2) -- the bubbles and the belt wind down
		setBubbles(false)
		model:SetAttribute("Busy", false)
		busy = false
	end

	prompt.Triggered:Connect(function(player: Player)
		if busy or player:GetAttribute("CarpetState") ~= "carrying" then
			return
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") or (root.Position - promptAnchor.Position).Magnitude > TRIGGER_RANGE + 8 * scale then
			return
		end
		busy = true
		local variant = consumeCarpet:Invoke(player, number)
		if type(variant) == "number" then task.spawn(runCycle, player, variant) else busy = false end
	end)
end

for i, name in WasherBelt.machines do
	local model = area:WaitForChild(name, 30)
	if model and model:IsA("Model") then run(model, i) else warn(`Washer: {name} missing`) end
end
