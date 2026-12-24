--!strict
-- FilmIntro: what the scenes of the opening film show. A lorry tips its load on Grandma's wedding carpet and on Grandpa's
-- cleaning tools, four more bury them under a million others (only the old hand brush is left). Grandma asks for the
-- carpet, Grandpa calls his grandchild, and the player rides through the village into the yard. The last picture is
-- exactly the first view of the game. Words and lengths: Config/Film. Everything moved here is put back.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config.Film)
local Catalog = require(ReplicatedStorage.Shared.Config.CarpetCatalog)
local Global = require(ReplicatedStorage.Shared.Config.Global)
local Ui = require(script.Parent.Parent.Hud.Ui)
local Film = require(script.Parent.Film)
local Puppet = require(script.Parent.Puppet)

local V, C, R = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad
local smooth, pop = Film.smooth, Film.pop
local AWAY = C(0, -300, 0) -- props wait here, out of every picture

local CENTER = V(196, 0, -112) -- middle of the pile; the finale finds the wedding carpet right here
local SPOT = V(196, 0.1, -107) -- Grandpa shows the carpet, and drops it
local RUG_DOWN = C(195.2, 0.25, -107) * R(rad(90), 0, rad(14)) -- the wedding carpet on the ground
local DODGE = V(188.4, 0.1, -103.8) -- where he jumps when the load comes
local CORNER = V(192, 0.1, -103.4) -- here he pulls at the corner that still sticks out
local STUCK = V(196.3, 1.1, -83) -- foot of the finished pile: it reaches up to his chest
local RACK = C(203.4, 0.1, -104.5) * R(0, rad(-14), 0) -- the table with his cleaning tools

-- a lorry with its back to the middle of the pile. angle: seen from the middle, 0 = +X, pi/2 = towards the camera
local function lorryAt(angle: number, distance: number): CFrame
	local out = V(math.cos(angle), 0, math.sin(angle))
	return CFrame.lookAt(CENTER + out * (distance + 7), CENTER + out * (distance + 8))
end
local LORRY_END = lorryAt(0, 5) -- the first one stops next to Grandpa
local RING = { 0, math.pi, rad(240), rad(300), rad(38) } -- all five around the pile, the first one included

-- The pile grows out of the ground instead of being scaled: that way its foot spreads and the carpets keep their size,
-- while the lorries pour new ones on top.
local POUR, FULL, DEPTH = 1.35, 4.9, 40 -- seconds in the scene; the pile is 39 studs high
local function sunk(t: number): number
	return DEPTH * (1 - math.clamp((t - POUR - 0.2) / (FULL - POUR - 0.2), 0, 1) ^ 0.55)
end
-- how far the foot of the pile reaches from its middle, in one direction
local function foot(t: number, angle: number): number
	local full = 1 / math.sqrt((math.cos(angle) / 42) ^ 2 + (math.sin(angle) / 35) ^ 2)
	return full * math.max(0, 1 - sunk(t) / 37)
end

-- arms: x lifts forward, z spreads outward (right positive, left negative)
local HOLD = { RightShoulder = R(rad(78), 0, rad(38)), LeftShoulder = R(rad(78), 0, rad(-38)), Neck = R(rad(-6), 0, 0) }
local PANIC = { RightShoulder = R(rad(170), 0, rad(24)), LeftShoulder = R(rad(170), 0, rad(-24)), Neck = R(rad(16), 0, 0), Waist = R(rad(8), 0, 0) }
local HIPS = { RightShoulder = R(rad(-28), 0, rad(38)), RightElbow = R(rad(75), 0, rad(-40)), LeftShoulder = R(rad(-28), 0, rad(-38)), LeftElbow = R(rad(75), 0, rad(40)) }
local GRIN = { RightShoulder = R(rad(120), 0, rad(40)), RightElbow = R(rad(60), 0, 0), LeftShoulder = R(rad(120), 0, rad(-40)), LeftElbow = R(rad(60), 0, 0), Neck = R(rad(6), 0, rad(9)) }
local SECRET = { RightShoulder = R(rad(118), 0, rad(16)), RightElbow = R(rad(118), 0, rad(-22)), LeftShoulder = R(rad(96), 0, rad(6)), LeftElbow = R(rad(116), 0, rad(38)), Neck = R(rad(-8), rad(8), rad(-7)), Waist = R(rad(-12), 0, 0) }
local TUG = { RightShoulder = R(rad(62), 0, rad(14)), LeftShoulder = R(rad(62), 0, rad(-14)), Waist = R(rad(-24), 0, 0), Neck = R(rad(-10), 0, 0) }
local GIVE = { RightShoulder = R(rad(112), 0, rad(-10)), LeftShoulder = R(rad(58), 0, rad(-46)), Waist = R(rad(-6), 0, 0) }

local FilmIntro = {}

-- opa and oma are the ones that stand in the yard. Yields until the film is over. True: watched to the end.
function FilmIntro.play(opa: Puppet.Puppet, oma: Puppet.Puppet): boolean
	local player = Players.LocalPlayer
	local models = ReplicatedStorage:WaitForChild("FilmModels")
	local yard = workspace:WaitForChild("Yard")
	local gate = yard:WaitForChild("Gate")
	local pile = workspace:WaitForChild("IndustrialHallArea"):WaitForChild("CarpetMountain") :: Model
	local crane = workspace:FindFirstChild("ScrapCrane")
	local payout = workspace:FindFirstChild("PayoutExtras")
	local payoutCoin = payout and payout:FindFirstChild("SpinCoin")
	local rng = Random.new(7) -- the same film for everyone
	local pileHome = pile:GetPivot()

	-- the player stands at the spawn, so the last picture and the game's first view are the same
	local character = player.Character
	local body = character and character:FindFirstChild("HumanoidRootPart")
	local feet = (workspace:FindFirstChildOfClass("SpawnLocation") :: SpawnLocation).Position
	local standing = V(feet.X, if body and body:IsA("BasePart") then body.Position.Y else 3.25, feet.Z)
	local eye = standing + V(0, 1.5, 0) -- where Roblox puts the first person camera
	local gameView = CFrame.lookAt(eye, V(197, 2.6, -90))

	---------------------------------------------------------------------------------------------- props

	local folder = Instance.new("Folder") -- moved into the film's own folder as soon as it runs
	local function prop(source: Instance): Model
		local copy = source:Clone() :: Model
		for _, d in copy:GetDescendants() do
			if d:IsA("BasePart") then d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch = true, false, false, false end
		end
		copy:PivotTo(AWAY)
		copy.Parent = folder
		return copy
	end
	local lorries: { { body: Model, bed: Model } } = {}
	for i = 1, #RING do
		local truck = prop(models:WaitForChild("Truck"))
		lorries[i] = { body = truck, bed = truck:WaitForChild("Bed") :: Model }
	end
	-- puts a lorry there with its bed tipped; returns the hinge the load hangs on
	local function setLorry(i: number, at: CFrame, angle: number): CFrame
		local hinge = at * C(0, 2.4, 7) * R(angle, 0, 0)
		lorries[i].body:PivotTo(at)
		lorries[i].bed:PivotTo(hinge)
		return hinge
	end
	local scooter = prop(models:WaitForChild("Scooter"))
	local rug = prop(models:WaitForChild("WeddingRug"))
	rug:ScaleTo(0.86)
	-- the picture of the very last carpet of the game: what Grandpa holds, Grandma misses and the player finds is one carpet
	local wedding = Catalog[#Catalog].texture
	for _, d in rug:GetDescendants() do
		if d:IsA("SurfaceGui") then d:Destroy() end
	end
	for _, side in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local picture = Instance.new("Decal")
		picture.Texture, picture.Face = wedding, side
		picture.Parent = rug:WaitForChild("Cloth")
	end
	local phone = prop(models:WaitForChild("Phone"))
	local sets = ReplicatedStorage:WaitForChild("CleanSets")
	local brush = prop(sets:WaitForChild("handBrush"):WaitForChild("Display"))
	brush:ScaleTo(0.8)
	local glitter = Instance.new("ParticleEmitter")
	glitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	glitter.Color, glitter.LightEmission = ColorSequence.new(Color3.fromRGB(255, 226, 122)), 0.6
	glitter.Size = NumberSequence.new(0.42, 0)
	glitter.Lifetime, glitter.Speed, glitter.SpreadAngle = NumberRange.new(0.4, 0.8), NumberRange.new(1, 2.4), Vector2.new(180, 180)
	glitter.Rate, glitter.Enabled = 26, false
	glitter.Parent = brush:FindFirstChild("Block", true)
	if character then -- the hands on the handlebar are the player's
		local hand = character:FindFirstChild("RightLowerArm") or character:FindFirstChild("Right Arm")
		local sleeve = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
		for _, d in scooter:GetChildren() do
			if d:IsA("BasePart") and d.Name == "Skin" and hand and hand:IsA("BasePart") then d.Color = hand.Color end
			if d:IsA("BasePart") and d.Name == "Sleeve" and sleeve and sleeve:IsA("BasePart") then d.Color = sleeve.Color end
		end
	end

	-- the proper tools, on a table next to him: the load sweeps them off, and the pile buries them
	local rack = Instance.new("Model")
	local function board(size: Vector3, at: CFrame)
		local part = Instance.new("Part")
		part.Size, part.CFrame, part.Color, part.Material = size, at, Color3.fromRGB(140, 92, 58), Enum.Material.Wood
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
		part.Parent = rack
	end
	board(V(7.6, 0.25, 1.8), C(0, 2.3, 0))
	for _, x in { -3.5, 3.5 } do
		for _, z in { -0.7, 0.7 } do board(V(0.28, 2.2, 0.28), C(x, 1.1, z)) end
	end
	rack.WorldPivot = CFrame.identity
	rack.Parent = folder
	local kit: { { model: Model, up: CFrame, down: CFrame } } = {}
	for i, name in { "deckBrush", "powerBrush", "polisher" } do
		local model = prop(sets:WaitForChild(name):WaitForChild("brush"):WaitForChild("Head"))
		model:ScaleTo(1.05) -- readable from the camera
		local middle, size = model:GetBoundingBox()
		local offset = middle:ToObjectSpace(model:GetPivot())
		kit[i] = {
			model = model,
			up = RACK * C(i * 2.4 - 4.8, 2.43 + size.Y / 2, 0) * offset,
			down = C(RACK.Position + V(i * 2.4 - 5.2, size.Y / 2, 4.2 + i % 2 * 0.7)) * R(0, i * 1.3, 0) * offset,
		}
	end
	-- fallen: 0 = everything in its place, 1 = the table lies on its side
	local function setRack(fallen: number)
		rack:PivotTo(RACK * C(0, 0, 0.9) * R(rad(88) * fallen, 0, 0) * C(0, 0, -0.9))
		for _, item in kit do
			item.model:PivotTo(item.up:Lerp(item.down, fallen) + V(0, math.sin(fallen * math.pi) * 1.2, 0))
		end
	end

	-- flying carpets: rolls like the one the player will carry, and flat ones
	local carpets: { { move: (CFrame) -> () } } = {}
	local function addRoll(i: number)
		local roll = Instance.new("Part")
		roll.Shape = Enum.PartType.Cylinder
		roll.Size = V(4.8, 1.7, 1.7)
		roll.Color = Ui.party[i % 6 + 1]
		roll.Material = Enum.Material.SmoothPlastic
		roll.Anchored = true
		roll.CanCollide, roll.CanQuery, roll.CanTouch = false, false, false
		for _, face in { Enum.NormalId.Top, Enum.NormalId.Bottom, Enum.NormalId.Front, Enum.NormalId.Back } do
			local texture = Instance.new("Texture")
			texture.Texture = Catalog[(i * 3) % 40 + 1].texture
			texture.Face = face
			texture.StudsPerTileU, texture.StudsPerTileV = 4.8, 2.7
			texture.Parent = roll
		end
		roll.CFrame = AWAY
		roll.Parent = folder
		table.insert(carpets, { move = function(at) roll.CFrame = at end })
	end
	local function addFlat(i: number)
		local flat = prop(ReplicatedStorage:WaitForChild("RugModels"):WaitForChild(Catalog[(i * 5) % 40 + 1].name))
		flat:ScaleTo(0.5)
		table.insert(carpets, { move = function(at) flat:PivotTo(at) end })
	end
	local LOAD, ON_OPA, POURED = 15, 10, 105 -- first load, the ones that bury Grandpa, the ones the lorries pour
	for i = 1, LOAD + ON_OPA + POURED do
		if i <= 60 and i % 3 == 0 then addFlat(i) else addRoll(i) end
	end
	local function hideCarpets()
		for _, carpet in carpets do carpet.move(AWAY) end
	end

	local dust = Instance.new("Part")
	dust.Size, dust.Anchored, dust.CanCollide, dust.CanQuery, dust.Transparency = V(46, 1, 12), true, false, false, 1
	dust.CFrame = AWAY
	dust.Parent = folder
	local cloud = Instance.new("ParticleEmitter")
	cloud.Texture = "rbxasset://textures/particles/smoke_main.dds"
	cloud.Color = ColorSequence.new(Color3.fromRGB(222, 196, 156))
	cloud.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 11) })
	cloud.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	cloud.Lifetime, cloud.Speed = NumberRange.new(0.7, 1.3), NumberRange.new(4, 11)
	cloud.SpreadAngle = Vector2.new(60, 60)
	cloud.Rate, cloud.Enabled = 0, false
	cloud.Parent = dust

	-- pictures instead of words: a thought bubble with the carpet and a question mark
	local function sticker(adornee: BasePart, size: Vector2, offset: Vector3): BillboardGui
		local board = Instance.new("BillboardGui")
		board.Adornee = adornee
		board.Size = UDim2.fromScale(size.X, size.Y)
		board.StudsOffsetWorldSpace = offset
		board.LightInfluence = 0
		board.Enabled = false
		board.Parent = folder
		return board
	end
	local thought = Instance.new("Part") -- in front of the porch roof, which would cut the bubble off
	thought.Size, thought.Anchored, thought.CanCollide, thought.CanQuery, thought.Transparency = Vector3.one, true, false, false, 1
	thought.CFrame = C(158.5, 5.05, -76.7)
	thought.Parent = folder
	local bubble = sticker(thought, Vector2.new(3, 1.9), Vector3.zero)
	local function cloudPart(x: number, y: number, width: number, height: number): Frame
		local frame = Ui.frame(bubble, UDim2.fromScale(x, y), UDim2.fromScale(width, height))
		frame.BackgroundTransparency, frame.BackgroundColor3 = 0, Ui.white
		Ui.round(frame, 40)
		Ui.outline(frame, 4)
		return frame
	end
	local bubbleFace = cloudPart(0, 0, 0.84, 0.9)
	cloudPart(0.87, 0.6, 0.075, 0.12) -- two little ones lead to her head
	cloudPart(0.955, 0.5, 0.045, 0.07)
	local missed = Instance.new("ImageLabel")
	missed.BackgroundTransparency, missed.Image = 1, wedding
	missed.Position, missed.Size = UDim2.fromScale(0.07, 0.2), UDim2.fromScale(0.56, 0.6)
	missed.Parent = bubbleFace
	local question = Ui.text(bubbleFace, "?", UDim2.fromScale(0.62, 0.08), UDim2.fromScale(0.36, 0.84), 100, Color3.fromHex("F4605F"))
	question.Rotation = 8

	-- a soft light in front of the faces: the yard's sun comes from behind them
	local lamp = Instance.new("Part")
	lamp.Size, lamp.Anchored, lamp.CanCollide, lamp.CanQuery, lamp.Transparency = Vector3.one, true, false, false, 1
	lamp.CFrame = AWAY
	lamp.Parent = folder
	local shine = Instance.new("PointLight")
	shine.Range, shine.Brightness, shine.Color, shine.Shadows = 22, 0.55, Color3.fromRGB(255, 244, 225), false
	shine.Parent = lamp

	local gateParts: { [BasePart]: CFrame } = {}
	for _, d in gate:GetChildren() do
		if d:IsA("BasePart") and (d.Name == "GateBar" or d.Name == "GateRail") then gateParts[d] = d.CFrame end
	end

	-- one flight: straight across, up and down on an arc, spinning; false when it has landed
	local function fly(t: number, seconds: number, from: Vector3, to: Vector3, height: number, spin: Vector3): CFrame
		local s = math.clamp(t / seconds, 0, 1)
		local at = from:Lerp(to, s) + V(0, height * 4 * s * (1 - s), 0)
		return C(at) * R(spin.X * s, spin.Y * s, spin.Z * s)
	end
	local function anySpin(strength: number): Vector3
		return V(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1)) * strength
	end

	---------------------------------------------------------------------------------------------- scenes

	local shots: { [string]: { start: (Film.Stage) -> (), frame: (Film.Stage, number) -> (CFrame, number) } } = {}
	local done: { [string]: boolean } = {} -- emptied when a scene starts
	local function once(key: string, due: boolean, fn: () -> ())
		if due and not done[key] then
			done[key] = true
			fn()
		end
	end
	local function opaLooks(at: Vector3, target: Vector3)
		opa:stand(CFrame.lookAt(at, V(target.X, at.Y, target.Z)))
	end

	-- 1. the wedding carpet, and no pile anywhere
	shots.proud = {
		start = function(stage: Film.Stage)
			pile:PivotTo(pileHome - V(0, 80, 0))
			opaLooks(SPOT, SPOT + Vector3.zAxis)
			opa:pose(HOLD, 9)
			setRack(0)
			lamp.CFrame = C(198.5, 5.5, -98)
			stage.sound("unroll", 0.5)
			stage.sound("birdsFly", 0.25)
		end,
		frame = function(stage: Film.Stage, t: number): (CFrame, number)
			local lift = pop(t / 0.8)
			rug:PivotTo(C(SPOT + V(0, 0.75 + 1.15 * lift, 1.5)) * R(rad(-4), math.pi, math.sin(t * 2.6) * 0.045))
			return CFrame.lookAt(V(202 - t * 0.5, 3.4 + t * 0.1, -90 - t * 0.8), V(198.6, 3.1, -107)), 44
		end,
	}

	-- 2. a lorry stops behind him and tips its load on the wedding carpet; he can just jump aside
	local load: { { rest: CFrame, leaves: number, to: Vector3, spin: Vector3, from: Vector3? } } = {}
	for layer, rows in { 6, 5, 4 } do
		for i = 1, rows do
			local z = 5.9 - (i - 1) * 1.62 - layer * 0.5
			local width = 5.2 - layer * 1.1
			table.insert(load, {
				rest = C(0, 2.4, 7):Inverse() * C(rng:NextNumber(-0.35, 0.35), 2.2 + layer * 1.45, z) * R(rng:NextNumber(0, 6), 0, 0),
				leaves = 2.5 + (i - 1) * 0.12 + (layer - 1) * 0.12,
				to = V(196 + (if rows > 1 then (i - 1) / (rows - 1) * 2 - 1 else 0) * width, layer * 1.45 - 0.5, -110 + (i % 2) * 1.9 - rng:NextNumber(0, 0.8)),
				spin = V(-4 * math.pi, rng:NextNumber(-0.7, 0.7), 0), -- comes to rest lying flat
			})
		end
	end
	load[12].to = RACK.Position + V(-1.6, 0.9, -1.4) -- this one knocks the table over
	local closeEye, closeFocus = V(198.4, 4.4, -89), V(195, 2.6, -107)
	shots.truck = {
		start = function(stage: Film.Stage)
			opa:feel("happy")
			pile:PivotTo(pileHome - V(0, 80, 0))
			opaLooks(SPOT, SPOT + Vector3.zAxis)
			opa:pose(HOLD)
			for _, piece in load do piece.from = nil end
			stage.sound("truckArrive", 0.7)
		end,
		frame = function(stage: Film.Stage, t: number): (CFrame, number)
			once("horn", t > 0.35, function() stage.sound("truckHorn", 0.6) end)
			once("beep", t > 1.75, function() stage.sound("truckReverse", 0.4) end)
			once("dump", t > 1.95, function() stage.sound("truckDump", 0.7) end)
			local drive = 1 - (1 - math.min(t / 1.7, 1)) ^ 2.2
			local bounce = if t > 1.6 then math.sin((t - 1.6) * 16) * math.exp(-(t - 1.6) * 5) * 0.03 else 0
			local at = C(LORRY_END.Position - V(62 * (1 - drive), 0, 0)) * LORRY_END.Rotation * R(bounce, 0, 0)
			local hinge = setLorry(1, at, rad(52) * smooth((t - 1.95) / 1.15))
			for i, piece in load do
				local carpet = carpets[i]
				if t < piece.leaves then
					carpet.move(hinge * piece.rest)
				else
					local from = piece.from or (hinge * piece.rest).Position
					piece.from = from
					carpet.move(fly(t - piece.leaves, 0.62, from, piece.to, 1.6, piece.spin))
					once(`land{i}`, i % 5 == 1 and t > piece.leaves + 0.6, function()
						stage.shake(0.3)
						stage.sound("carpetThud", 0.45, 1.1)
					end)
				end
			end
			-- he follows the lorry with his eyes, turns round, lets go of the carpet and jumps out of the way
			local turned = smooth((t - 1.5) / 0.4)
			local facing = V(0, 0, 1):Lerp(V(0.85, 0, -0.5), turned)
			local jump = smooth((t - 2.45) / 0.5)
			local feet = SPOT:Lerp(DODGE, jump) + V(0, math.sin(jump * math.pi) * 1.6, 0)
			opaLooks(feet, feet + facing)
			once("fright", t > 1.7, function() opa:feel("gasp") end)
			if t > 2.2 then opa:pose(PANIC, 16) elseif t > 0.7 then opa:pose({ RightShoulder = HOLD.RightShoulder, LeftShoulder = HOLD.LeftShoulder, Neck = R(0, rad(-52 + 70 * drive), 0) }, 8) end
			rug:PivotTo((CFrame.lookAt(SPOT, SPOT + facing) * C(0, 1.9, -1.5) * R(rad(4), 0, 0)):Lerp(RUG_DOWN, smooth((t - 2.2) / 0.35)))
			setRack(smooth((t - 3.2) / 0.4))
			local near = smooth((t - 1.9) / 1)
			return CFrame.lookAt(V(197.6, 3.9, -87):Lerp(closeEye, t / 4), V(195.6 + 3 * smooth(t / 2), 4.2, -112):Lerp(closeFocus, near)), 50
		end,
	}

	-- 3. he pulls at the corner that sticks out, but four more lorries back up and pour: the pile grows load by load
	local ground: { Vector3 } = {} -- points on the surface of the finished pile
	local onPile = RaycastParams.new()
	onPile.FilterType = Enum.RaycastFilterType.Include
	onPile.FilterDescendantsInstances = { pile }
	while #ground < 400 do
		local a, r = rng:NextNumber(0, 2 * math.pi), math.sqrt(rng:NextNumber()) * 40
		local x, z = CENTER.X + math.cos(a) * r, CENTER.Z + math.sin(a) * r * 0.85
		local hit = workspace:Raycast(V(x, 60, z), V(0, -70, 0), onPile)
		table.insert(ground, V(x, if hit then hit.Position.Y else 0, z))
	end
	local FLIGHT = 0.6
	local function backOf(i: number, t: number): number -- distance of a lorry from the middle: it makes room for the pile
		local arrived = if i == 1 then 5 else 30 - 21 * smooth((t - 0.25) / 1.1)
		return math.max(arrived, foot(t, RING[i]) + 1)
	end
	local drops: { { at: number, carpet: number, lorry: number, from: Vector3, to: Vector3, spin: Vector3, landed: boolean } } = {}
	local POURS = 340
	for i = 1, POURS do
		local at = POUR + (i - 1) / POURS * (FULL - POUR)
		local lorry = i % #RING + 1
		local from = (lorryAt(RING[lorry], backOf(lorry, at)) * C(rng:NextNumber(-2.4, 2.4), 4.6, 7.5)).Position
		-- on the part of the pile that already sticks out when it lands, mostly close to its lorry
		local land = sunk(at + FLIGHT)
		local to, best = CENTER + V(rng:NextNumber(-6, 6), 1.5, rng:NextNumber(-4, 4)), math.huge
		for _ = 1, if i % 3 == 0 then 6 else 24 do
			local point = ground[rng:NextInteger(1, #ground)] - V(0, land - 0.6, 0)
			local far = if i % 3 == 0 then 0 else (point - from).Magnitude
			if point.Y > 0.3 and far < best then to, best = point, far end
		end
		table.insert(drops, { at = at, carpet = LOAD + ON_OPA + (i - 1) % POURED + 1, lorry = lorry, from = from, to = to, spin = anySpin(9), landed = false })
	end
	for i = 1, ON_OPA do -- the last ones hit Grandpa
		local to = STUCK + V(rng:NextNumber(-2.4, 2.4), i * 0.45 - 0.6, rng:NextNumber(-0.6, 1.6))
		table.insert(drops, { at = 3.45 + i * 0.05, carpet = LOAD + i, lorry = 0, from = to + V(rng:NextNumber(-3, 6), 16, -14), to = to, spin = V(4 * math.pi, rng:NextNumber(-0.6, 0.6), 0), landed = false })
	end
	local shown = -1
	shots.avalanche = {
		start = function(stage: Film.Stage)
			hideCarpets()
			for i, piece in load do carpets[i].move(C(piece.to) * R(0, piece.spin.Y, 0)) end
			for _, drop in drops do drop.landed = false end
			rug:PivotTo(RUG_DOWN)
			setRack(1)
			opa:feel("nervous")
			opa:loop("run", 1.3)
			opa:pose({})
			shown = -1
		end,
		frame = function(stage: Film.Stage, t: number): (CFrame, number)
			once("beep", t > 0.3, function() stage.sound("truckReverse", 0.45) end)
			once("horns", t > 0.75, function() stage.sound("truckHorn", 0.6, 0.85) end)
			once("pour", t > POUR, function()
				stage.sound("truckDump", 0.7)
				stage.sound("avalanche", 0.8)
				stage.sound("counterRattle", 0.45)
			end)
			pile:PivotTo(pileHome - V(0, if t < POUR then 80 else sunk(t), 0))
			dust.CFrame = C(CENTER + V(0, 1.5, foot(t, math.pi / 2) + 2))
			for i = 1, 7 do
				once(`thud{i}`, t > POUR + i * 0.5, function()
					cloud:Emit(24)
					stage.shake(0.3 + i * 0.09)
					stage.sound("carpetThud", 0.3 + i * 0.05, 1.05 - i * 0.05)
				end)
			end

			local hinges: { CFrame } = {}
			for i, angle in RING do
				local tipped = if i == 1 then 1 else smooth((t - 1.05) / 0.5)
				hinges[i] = setLorry(i, lorryAt(angle, backOf(i, t)), rad(52) * tipped * (1 - smooth((t - FULL) / 0.7)))
			end
			for i, drop in drops do
				local carpet = carpets[drop.carpet]
				if t < drop.at then
					-- the first ones of every full lorry lie on its bed until they slide off
					if i <= 40 and drop.lorry > 1 then carpet.move(hinges[drop.lorry] * load[(i - 1) // #RING + 1].rest) end
				elseif not drop.landed then
					local since = t - drop.at
					drop.landed = since >= FLIGHT
					carpet.move(fly(since, FLIGHT, drop.from, drop.to, 4 + math.max(0, drop.to.Y - drop.from.Y) * 0.3, drop.spin))
				end
			end

			-- Grandpa: pull, look up, run, too slow
			local pull = 0
			if t < 0.35 then
				local at = DODGE:Lerp(CORNER, t / 0.35)
				opaLooks(at, RUG_DOWN.Position)
			elseif t < POUR then
				once("tug", true, function()
					opa:loop("idle")
					opa:pose(TUG, 14)
				end)
				pull = math.max(0, math.sin((t - 0.35) * 13)) * 0.35
				local back = (CORNER - RUG_DOWN.Position).Unit * V(1, 0, 1) * pull
				opaLooks(CORNER + back, RUG_DOWN.Position)
				rug:PivotTo(RUG_DOWN + back)
			else
				once("run", true, function()
					opa:feel("gasp")
					opa:pose(PANIC, 16)
				end)
				local way = math.clamp((t - POUR - 0.3) / 1.85, 0, 1)
				once("go", way > 0, function() opa:loop("run", 1.5) end)
				once("caught", way >= 1, function() opa:loop("idle") end)
				local at = CORNER:Lerp(V(STUCK.X, 0.1, STUCK.Z), way)
				if t < 4.25 then opaLooks(at, at + Vector3.zAxis) else opa:stand(AWAY) end
			end

			if t > POUR then
				local value = math.floor(1_000_000 * math.min(1, (t - POUR) / (FULL - POUR)) ^ 2)
				if value ~= shown then
					shown = value
					stage.counter(value)
				end
			end
			-- back and up together with the pile, so that all of it is in the picture at the last thud
			local rise = smooth((t - 1.1) / (FULL - 1.1))
			return CFrame.lookAt(closeEye:Lerp(V(219, 20, -45), rise), closeFocus:Lerp(V(196.5, 17.5, -110), rise)), 50 + 11 * rise
		end,
	}

	-- 4. Grandma comes out and wants her carpet
	local omaFeet = oma.home * C(0, -oma.lift, 0)
	shots.oma = {
		start = function(stage: Film.Stage)
			stage.counter(nil)
			hideCarpets()
			pile:PivotTo(pileHome)
			rug:PivotTo(AWAY)
			rack:PivotTo(AWAY)
			for _, item in kit do item.model:PivotTo(AWAY) end
			for i = 1, #RING do setLorry(i, AWAY, 0) end
			opa:stand(AWAY)
			oma:loop("walk", 1.2)
			oma:feel("suspicious")
			lamp.CFrame = C(161, 6, -76)
			stage.sound("dustCloud", 0.5)
		end,
		frame = function(stage: Film.Stage, t: number): (CFrame, number)
			local s = smooth(t / 0.7)
			oma:stand(omaFeet * C(0, 0, 2.2 * (1 - s)))
			if t > 0.6 then
				oma:loop("idle")
				oma:pose(HIPS, 10)
			end
			bubble.Enabled = t > 0.6
			local size = pop((t - 0.6) / 0.35)
			bubble.Size = UDim2.fromScale(3 * size, 1.9 * size)
			question.Rotation = 8 + math.sin(t * 7) * 9
			return CFrame.lookAt(V(163.4 - t * 0.25, 4.5, -74.6 - t * 0.2), V(156.3, 4.85, -79.9)), 46
		end,
	}

	-- 5. he looks out of the pile
	local around = {
		C(-2.3, 2.1, 0.9) * R(0.2, 0.5, 0.25), C(2.4, 1.9, 0.8) * R(1, -0.6, -0.2), C(0.2, 1.5, 1.9) * R(0.4, 0.15, 0.08),
		C(-2.6, 1.1, 2) * R(2, 0.9, 0.2), C(2.7, 0.9, 1.9) * R(1.4, -0.35, -0.3), C(0, 3.4, -1.3) * R(0.3, 0.1, 0.1),
	}
	local function buryOpa(height: number)
		opa:stand(CFrame.lookAt(STUCK + V(0, height, 0), STUCK + V(0.35, height, 10)))
		for i, offset in around do carpets[i].move(C(STUCK) * offset) end
	end
	shots.caught = {
		start = function(stage: Film.Stage)
			bubble.Enabled = false
			oma:pose({})
			oma:goHome()
			buryOpa(-4)
			opa:feel("nervous")
			opa:pose(GRIN, 20)
			lamp.CFrame = C(197.6, 7.2, -76)
			stage.sound("boing", 0.7)
		end,
		frame = function(stage: Film.Stage, t: number): (CFrame, number)
			local duck = if t > 1.42 then -0.55 * math.exp(-(t - 1.42) * 5) else 0
			buryOpa(-4 * (1 - pop(t / 0.32)) + duck)
			-- one more, right on the cap
			local at = STUCK + V(0.1, 5.35, 0)
			local flat = carpets[9]
			flat.move(if t < 1 then AWAY elseif t < 1.42 then C(at + V(0, 9 * (1 - ((t - 1) / 0.42) ^ 2), 0)) * R(0.2, t * 3, 0.1) else C(at + V(0, duck, 0.1)) * R(0.16, 4.26, 0.1))
			once("flop", t > 1.42, function() stage.sound("carpetThud", 0.5, 1.3) end)
			return CFrame.lookAt(V(197.6 - t * 0.2, 5.6, -72.8 - t * 0.7), V(196.4, 5.5, -83)), 38
		end,
	}

	-- 6. the secret call
	local head = opa.model:WaitForChild("Head") :: BasePart
	shots.whisper = {
		start = function(stage: Film.Stage)
			buryOpa(0)
			opa:feel("happy")
			opa:pose(SECRET, 14)
			carpets[9].move(AWAY)
			stage.sound("phoneRing", 0.4)
		end,
		frame = function(stage: Film.Stage, t: number): (CFrame, number)
			buryOpa(math.sin(t * 6) * 0.03)
			phone:PivotTo(head.CFrame * C(0.72, -0.06, -0.16) * R(rad(8), rad(-90), rad(-10)))
			once("dark", t > 1.82, function() stage.fade(true, 0.22) end)
			return CFrame.lookAt(V(197.5, 6.1, -77.4 - t * 0.35), V(196.45, 5.6, -83)), 36
		end,
	}

	-- 7. through the player's own eyes: the village, the gate and the pile
	local ride = Film.track({
		{ 0, V(33, 5.9, -60) }, { 1.2, V(47, 5.9, -60.2) }, { 3.4, V(92, 5.9, -60) }, { 4.7, V(119, 5.8, -60) }, { 5.4, V(133, 4.8, -60) },
		{ 7.9, V(174, 4.7, -59.5) }, { 9.4, V(196.5, 4.75, -56.2) }, { 10.3, eye },
	})
	local gaze = Film.track({
		{ 0, V(100, 9, -60) }, { 3, V(150, 9, -60) }, { 4.6, V(180, 13, -74) }, { 5.8, V(192, 15, -96) }, { 7.6, V(200, 13, -104) }, { 9.2, V(203, 7, -98) }, { 10.3, V(197, 2.6, -90) },
	})
	local needle = scooter:WaitForChild("Needle") :: BasePart
	local needleHome = scooter:GetPivot():ToObjectSpace(needle.CFrame)
	local dial = needleHome * C(0, 0, 0.12)
	local engine: AudioPlayer? = nil
	shots.ride = {
		start = function(stage: Film.Stage)
			hideCarpets()
			phone:PivotTo(AWAY)
			opa:pose({})
			opa:stand(AWAY)
			oma:goHome()
			pile:PivotTo(pileHome)
			stage.fade(false, 0.3)
			lamp.CFrame = AWAY
			engine = stage.loop("scooterLoop", 0.5)
		end,
		frame = function(stage: Film.Stage, t: number): (CFrame, number)
			local at, ahead, target = ride(t), ride(t + 0.06), gaze(t)
			local speed = (ahead - at).Magnitude / 0.06
			local view = CFrame.lookAt(at + V(0, math.sin(t * 19) * 0.02 * math.min(speed / 20, 1), 0), target)
			-- the handlebar points where the scooter drives, but follows the head so it stays in the picture
			local heading = if speed > 2 then (ahead - at) * V(1, 0, 1) else view.LookVector * V(1, 0, 1)
			local along = (heading.Unit + (view.LookVector * V(1, 0, 1)).Unit * 6).Unit
			local sink = 2.6 * smooth((t - 9.7) / 0.5) -- getting off
			local place = if t > 10.25 then AWAY
				else CFrame.lookAt(at - V(0, sink, 0), at - V(0, sink, 0) + along + V(0, view.LookVector.Y * 0.7, 0)) * C(0, 0.1, -0.85) * R(0, 0, math.sin(t * 2.1) * 0.02)
			scooter:PivotTo(place)
			needle.CFrame = place * dial * R(0, rad(75 - 150 * math.min(speed / 26, 1)), 0) * C(0, 0, -0.12)
			if engine then engine.PlaybackSpeed = 0.8 + speed / 50 end

			-- the gate slides aside just in time
			local open = 20.4 * smooth((t - 2.3) / 1.9)
			for part, home in gateParts do part.CFrame = home + V(0, 0, open) end

			once("gate", t > 2.2, function() stage.sound("gateOpen", 0.7) end)
			once("horn", t > 1.6, function() stage.sound("scooterHorn", 0.5) end)
			once("title", t > 5.9, function()
				stage.title(true)
				stage.sound("titleHit", 0.8)
			end)
			once("wave", t > 5.4, function() oma:gesture("wave") end) -- she only sees her grandchild coming
			once("untitle", t > 8.15, function() stage.title(false) end)
			once("stop", t > 8.7, function()
				stage.sound("scooterStop", 0.6)
				if engine then engine:Stop() end
			end)
			return view, 60 + 6 * smooth(t / 2) - 2 * smooth((t - 8.6) / 1.4)
		end,
	}

	-- 8. Grandpa hands over the only tool that is left: the old hand brush, taped to a stick
	local MEET = V(198.7, 0.1, -62.4)
	local function besideHim(): CFrame
		return CFrame.lookAt(MEET, V(eye.X, MEET.Y, eye.Z))
	end
	local home = opa.home * C(0, -opa.lift, 0)
	local fist = opa.model:WaitForChild("RightHand") :: BasePart
	shots.gift = {
		start = function(stage: Film.Stage)
			for part, at in gateParts do part.CFrame = at end
			scooter:PivotTo(AWAY)
			opa:feel("happy")
			opa:pose({})
			opa:loop("run", 1.25)
			lamp.CFrame = C(200.4, 5.6, -57.5)
			stage.sound("opaRun", 0.5)
		end,
		frame = function(stage: Film.Stage, t: number): (CFrame, number)
			local run = smooth(t / 0.95)
			local from = V(190.5, 0.1, -81)
			if t < 0.95 then
				opa:stand(CFrame.lookAt(from:Lerp(MEET, run), V(eye.X, 0.1, eye.Z)))
			elseif t < 3.25 then
				opa:loop("idle")
				opa:stand(besideHim() * C(0, if t < 1.35 then math.sin((t - 0.95) / 0.4 * math.pi) * 0.7 else 0, 0))
				opa:pose(GIVE, 12)
			else
				-- back to his place, so the game goes on where the film ends
				local back = smooth((t - 3.25) / 1)
				opa:pose({})
				opa:loop(if back < 1 then "walk" else "idle", 1.3)
				local at = MEET:Lerp(home.Position, back)
				opa:stand(if back < 0.92 then CFrame.lookAt(at, V(home.X, at.Y, home.Z)) else home)
			end
			-- he holds the brush up like a staff, then it flies into the player's hand
			local held = CFrame.lookAt(fist.Position, V(eye.X, fist.Position.Y, eye.Z)) * R(0, math.pi, rad(12)) * C(0, -1.1, 0)
			glitter.Enabled = t > 1.1 and t < 2.9
			local toMe = smooth((t - 2.55) / 0.5)
			local mine = gameView * C(0.9, -3, -2.2) * R(rad(-35), math.pi, 0)
			brush:PivotTo(if t < 1.1 or t > 3.1 then AWAY else held:Lerp(mine, toMe) * R(math.sin(t * 5) * 0.12, 0, 0))
			once("brush", t > 1.1, function() stage.sound("toothbrushHero", 0.8) end)
			once("mine", t > 2.55, function() stage.sound("whoosh", 0.5) end)
			local onHim = CFrame.lookAt(eye, V(198.9, 4.75, -62.4))
			local look = gameView:Lerp(onHim, smooth(t / 0.7) * (1 - smooth((t - 2.95) / 1.2)))
			local close = smooth((t - 1.05) / 0.5) * (1 - smooth((t - 2.5) / 0.7))
			-- the last frames are the angle of view of the game itself
			return look, 64 - 20 * close + 6 * smooth((t - 3.3) / 1)
		end,
	}

	---------------------------------------------------------------------------------------------- run

	local list: { Film.Shot } = {}
	for i, scene in Config.intro do
		local shot = shots[scene.id]
		list[i] = {
			scene = scene, frame = shot.frame,
			start = function(stage: Film.Stage)
				table.clear(done)
				shot.start(stage)
			end,
		}
	end
	local sounds: { any } = { folder }
	for _, key in { "musicFilm", "truckArrive", "truckHorn", "truckReverse", "truckDump", "avalanche", "counterRattle", "carpetThud", "boing", "phoneRing", "scooterLoop", "gateOpen", "titleHit", "toothbrushHero" } do
		local id = (Global.sounds :: any)[key]
		if id then
			local sound = Instance.new("AudioPlayer")
			sound.Asset = id
			table.insert(sounds, sound)
		end
	end
	Film.preload(sounds, 5)
	return Film.play(list, {
		music = "musicFilm", musicAt = Config.musicAt,
		begin = function(stage: Film.Stage)
			folder.Parent = stage.folder
			if payoutCoin and payoutCoin:IsA("BasePart") then
				local previous = payoutCoin.LocalTransparencyModifier
				payoutCoin.LocalTransparencyModifier = 1
				local decals: { [SurfaceGui]: boolean } = {}
				for _, gui in payoutCoin:GetChildren() do
					if gui:IsA("SurfaceGui") then
						decals[gui] = gui.Enabled
						gui.Enabled = false
					end
				end
				stage.after(function()
					payoutCoin.LocalTransparencyModifier = previous
					for gui, enabled in decals do gui.Enabled = enabled end
				end)
			end
			if crane then
				local visibility: { [BasePart]: number } = {}
				for _, part in crane:GetDescendants() do
					if part:IsA("BasePart") then
						visibility[part] = part.LocalTransparencyModifier
						part.LocalTransparencyModifier = 1
					end
				end
				stage.after(function()
					for part, previous in visibility do part.LocalTransparencyModifier = previous end
				end)
			end
			if character then character:PivotTo(C(standing)) end
			stage.after(function()
				pile:PivotTo(pileHome)
				for part, at in gateParts do part.CFrame = at end
				opa:goHome()
				oma:goHome()
			end)
		end,
		speak = function(who, seconds, mood) (if who == "Oma" then oma else opa):talk(seconds, mood) end,
		finish = function() return gameView end,
	})
end

return FilmIntro
