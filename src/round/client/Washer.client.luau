--!strict
-- Washer (client): the per-frame motion of the washing machines: the belt slats circle the loop, the two brush rows spin
-- while the server has a player's carpet in it (attribute Busy) or this player's workers keep it running. A machine that is
-- not bought yet is not there; the first one stands there broken. The infeed prompt only shows while this player carries a
-- dirty roll. Everything here is local to this client; the server never moves these parts.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local WasherBelt = require(ReplicatedStorage.Shared.WasherBelt)
local Global = require(ReplicatedStorage.Shared.Config.Global)
local Catalog = require(ReplicatedStorage.Shared.Config.CarpetCatalog)
local CarpetShape = require(ReplicatedStorage.Shared.CarpetShape)
local Sfx = require(script.Parent.Wipe.Sfx)

local player = Players.LocalPlayer
local area = Workspace:WaitForChild("IndustrialHallArea")
local function owned(): number
	return tonumber(player:GetAttribute("WasherOwned")) or 0
end
local powers: { number } = {} -- of all machines: they share one hum, the loudest sets it

local function run(model: Model, number: number)
	local beltFrame = model:WaitForChild("BeltFrame") :: BasePart
	local slatFolder = model:WaitForChild("BeltSlats")
	local brushes: { BasePart } = {}
	for _, name in { "Washer_BrushA", "Washer_BrushB" } do
		local brush = model:WaitForChild(name, 10)
		if brush and brush:IsA("BasePart") then
			table.insert(brushes, brush)
		end
	end

	local slats: { BasePart } = {}
	for k = 1, WasherBelt.slatCount do
		local slat = slatFolder:WaitForChild(`Slat{k}`) :: BasePart
		slats[k] = slat
	end

	local pitch = WasherBelt.slatPitch()
	local frame = beltFrame.CFrame
	local scale = model:GetScale() -- the model is scaled in the place

	local function showCarpet(proxy: Instance)
		if not proxy:IsA("BasePart") or proxy.Name ~= "WashedCarpet" then return end
		local variant = proxy:GetAttribute("CarpetVariant")
		local index = if type(variant) == "number" and Catalog[variant] then variant else 1
		local cfg = Global.carpet
		local fit = math.min(proxy.Size.X / cfg.width, proxy.Size.Z / cfg.depth)
		local visual = Instance.new("Folder")
		visual.Name = "WasherCarpetVisual"
		local rug = (ReplicatedStorage:WaitForChild("RugModels"):WaitForChild(Catalog[index].name) :: Model):Clone()
		rug:ScaleTo(fit)
		rug.Parent = visual
		local surface = rug.PrimaryPart :: MeshPart
		local cloth = surface:FindFirstChildOfClass("SurfaceAppearance")
		local dry = Color3.fromRGB(155, 117, 86)
		local clean = Color3.new(1, 1, 1)
		local surfaceY = surface.Size.Y * 0.5
		local blob = (ReplicatedStorage:WaitForChild("ToonModels"):WaitForChild("MudBlob") :: Model).PrimaryPart :: MeshPart
		local spots: { { part: MeshPart, at: Vector3, size: number } } = {}
		local random = Random.new(index)
		for _ = 1, 90 do
			local u, v = random:NextNumber(), random:NextNumber()
			local edge = -CarpetShape.distance(u, v, 1000 + index)
			if #spots < 42 and edge > 0.23 then
				local part = blob:Clone()
				part.TextureID = ""
				part.Color = Color3.fromRGB(134, 84, 48):Lerp(Color3.fromRGB(104, 62, 36), random:NextNumber())
				part.PivotOffset = CFrame.identity
				part.CastShadow, part.CanQuery, part.CanCollide, part.CanTouch = false, false, false, false
				part.Parent = visual
				table.insert(spots, { part = part, at = Vector3.new((u - 0.5) * cfg.width * fit, surfaceY - 0.015, (v - 0.5) * cfg.depth * fit), size = math.min(edge * 1.94, random:NextNumber(0.95, 1.95)) * fit })
			end
		end
		visual.Parent = model
		while proxy.Parent == model do
			rug:PivotTo(proxy.CFrame)
			local centre = -frame:PointToObjectSpace(proxy.Position).Z / scale
			local washed = math.clamp(0.5 + (centre - WasherBelt.cleanLine) * scale / proxy.Size.Z, 0, 1)
			if cloth then cloth.Color = dry:Lerp(clean, washed) else surface.Color = dry:Lerp(clean, washed) end
			for i = #spots, 1, -1 do
				local spot = spots[i]
				local world = proxy.CFrame:PointToWorldSpace(spot.at)
				local along = -frame:PointToObjectSpace(world).Z / scale
				local left = 1 - math.clamp((along - WasherBelt.cleanLine) / 1.2 + 0.5, 0, 1)
				if left <= 0.02 then
					spot.part:Destroy()
					table.remove(spots, i)
				else
					local high = 0.17 * spot.size * left
					spot.part.Size = Vector3.new(spot.size * left, high, spot.size * 0.72 * left)
					spot.part.CFrame = (proxy.CFrame.Rotation + world) * CFrame.new(0, high / 2, 0) * CFrame.Angles(0, spot.at.X * 5, 0)
				end
			end
			RunService.Heartbeat:Wait()
		end
		visual:Destroy()
	end

	model.ChildAdded:Connect(showCarpet)
	for _, child in model:GetChildren() do task.spawn(showCarpet, child) end
	local widthAxis = frame.RightVector -- the brushes spin around the machine's width direction
	local brushBase: { CFrame } = {}
	for i, brush in brushes do
		brushBase[i] = brush.CFrame
	end

	local travel = 0 -- arc length the belt has run
	local angle = 0 -- brush angle
	local power = 0 -- 0..1, eases in and out so the machine winds up and down
	local hum = Sfx.hum("washerLoop", beltFrame, 0, 42)
	model:GetAttributeChangedSignal("Busy"):Connect(function() -- a carpet is laid on the belt / comes out clean
		Sfx.at(if model:GetAttribute("Busy") == true then "carpetThud" else "washerDone", beltFrame, 0.7, 1, 45)
	end)

	RunService.Heartbeat:Connect(function(dt: number)
		if not model.Parent then
			powers[number] = 0
			return
		end
		local target = if model:GetAttribute("Busy") == true or (player:GetAttribute("WasherOn") == true and owned() >= number) then 1 else 0 -- WasherOn: see WorldView
		power += (target - power) * math.min(1, dt * 2.5)
		powers[number] = power
		if hum then hum.Volume = 0.55 * math.max(0, table.unpack(powers)) end
		if power < 0.002 then
			power = 0
			return
		end
		travel += WasherBelt.speed * power * dt
		angle += WasherBelt.brushSpin * power * dt
		for k, slat in slats do
			local p, tangent = WasherBelt.sample((k - 1) * pitch + travel)
			slat.CFrame = WasherBelt.cframeAt(frame, p, tangent, scale)
		end
		for i, brush in brushes do
			local base = brushBase[i]
			brush.CFrame = CFrame.new(base.Position) * CFrame.fromAxisAngle(widthAxis, angle) * (base - base.Position)
		end
	end)

	-- prompt gating: only a player carrying a roll sees "Teppich einlegen", and not while the machine runs
	task.spawn(function()
		local anchor = model:WaitForChild("PromptAnchor")
		local prompt = anchor:WaitForChild("ProximityPrompt") :: ProximityPrompt
		while true do
			prompt.Enabled = player:GetAttribute("CarpetState") == "carrying" and owned() >= number and model:GetAttribute("Busy") ~= true
				and player:GetAttribute("CarpetVariant") ~= #Catalog -- Grandma's carpet is washed by hand
			task.wait(0.15)
		end
	end)

	if number > 1 then
		-- not before the first state of the run: until then other scripts still look for it
		local function place()
			if player:GetAttribute("WasherOwned") then model.Parent = if owned() >= number then area else nil end
		end
		player:GetAttributeChangedSignal("WasherOwned"):Connect(place)
		place()
	end
end

for i, name in WasherBelt.machines do task.spawn(run, area:WaitForChild(name) :: Model, i) end
