--!strict
-- Figures: story characters (plain R15 rigs dressed with parts, no catalog assets) and the helper machines.
local Players = game:GetService("Players")
local Kit = require(script.Parent.Kit)
local rgb = Kit.rgb
local M = Enum.Material
local Figures = {}

export type Clothes = { skin: string, shirt: string, legs: string, shoes: string, height: number?, width: number? }

local function rig(parent: Instance, name: string, cf: CFrame, c: Clothes): Model
	local d = Instance.new("HumanoidDescription")
	d.HeadColor, d.LeftArmColor, d.RightArmColor = rgb(c.skin), rgb(c.shirt), rgb(c.shirt)
	d.TorsoColor, d.LeftLegColor, d.RightLegColor = rgb(c.shirt), rgb(c.legs), rgb(c.legs)
	d.HeightScale, d.WidthScale, d.DepthScale, d.HeadScale = c.height or 1, c.width or 1, c.width or 1, 1
	local model = Players:CreateHumanoidModelFromDescriptionAsync(d, Enum.HumanoidRigType.R15)
	model.Name = name
	for _, script in model:GetDescendants() do
		if script:IsA("LuaSourceContainer") then script:Destroy() end
	end
	for _, side in { "Left", "Right" } do
		(model:FindFirstChild(side .. "Hand") :: BasePart).Color = rgb(c.skin);
		(model:FindFirstChild(side .. "Foot") :: BasePart).Color = rgb(c.shoes)
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	model.Parent = parent
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	root.Anchored = true
	model:PivotTo(cf * CFrame.new(0, humanoid.HipHeight + root.Size.Y / 2, 0))
	return model
end

-- glue a decoration part onto a body part
local function wear(part: BasePart, to: BasePart)
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.Massless = true
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = to, part
	weld.Parent = part
end

local function face(model: Model, hair: string, glasses: "clear" | "dark" | nil, moustache: boolean): (BasePart, CFrame)
	local head = model:FindFirstChild("Head") :: BasePart
	local cf = head.CFrame
	local look = { color = rgb(hair), material = M.Fabric }
	for _, x in { -1, 1 } do
		if moustache then
			-- slim and high enough to leave the mouth free: it smiles, laughs and gasps (World/Puppet)
			wear(Kit.ball(model, "Moustache", 0.295, cf * CFrame.new(x * 0.146, -0.08, -0.6), look), head)
			wear(Kit.ball(model, "Moustache", 0.22, cf * CFrame.new(x * 0.328, -0.12, -0.54), look), head)
		end
		wear(Kit.box(model, "Brow", Vector3.new(0.32, 0.1, 0.12), cf * CFrame.new(x * 0.24, 0.36, -0.6) * CFrame.Angles(0, 0, -x * 0.15), look), head)
		wear(Kit.ball(model, "SideHair", 0.5, cf * CFrame.new(x * 0.56, 0.08, 0.12), look), head)
		if glasses then
			wear(Kit.cyl(model, "Rim", 0.42, 0.06, cf * CFrame.new(x * 0.25, 0.15, -0.63) * CFrame.Angles(math.pi / 2, 0, 0), { color = rgb(if glasses == "dark" then "14161D" else "E3B04B"), material = M.Metal, transparency = if glasses == "dark" then 0 else 0.2 }), head)
			wear(Kit.cyl(model, "Lens", 0.33, 0.08, cf * CFrame.new(x * 0.25, 0.15, -0.635) * CFrame.Angles(math.pi / 2, 0, 0), { color = rgb(if glasses == "dark" then "14161D" else "F4FBFF") }), head)
			if glasses == "clear" then wear(Kit.ball(model, "Eye", 0.15, cf * CFrame.new(x * 0.23, 0.14, -0.67), { color = rgb("2A1C14") }), head) end
		end
	end
	wear(Kit.ball(model, "Nose", 0.26, cf * CFrame.new(0, 0.02, -0.66), { color = head.Color:Lerp(rgb("E8806A"), 0.35) }), head)
	return head, cf
end

function Figures.opa(parent: Instance, cf: CFrame): Model
	local model = rig(parent, "Opa", cf, { skin = "F3C7A0", shirt = "C8452F", legs = "3D5F8F", shoes = "5A3A25", height = 0.95, width = 1 })
	local head, h = face(model, "F6F4EE", "dark", true)
	-- flat cap
	wear(Kit.cyl(model, "Cap", 1.36, 0.34, h * CFrame.new(0, 0.6, 0.04), { color = rgb("6E7B52"), material = M.Fabric }), head)
	wear(Kit.box(model, "CapPeak", Vector3.new(0.95, 0.1, 0.5), h * CFrame.new(0, 0.5, -0.74) * CFrame.Angles(0.15, 0, 0), { color = rgb("59653F"), material = M.Fabric }), head)
	wear(Kit.ball(model, "CapButton", 0.2, h * CFrame.new(0, 0.79, 0.04), { color = rgb("59653F"), material = M.Fabric }), head)
	-- dungarees
	local torso = model:FindFirstChild("UpperTorso") :: BasePart
	local t = torso.CFrame
	local half = torso.Size / 2
	local denim = { color = rgb("3D5F8F"), material = M.Fabric }
	wear(Kit.box(model, "Bib", Vector3.new(1.15, 1, 0.12), t * CFrame.new(0, -0.25, -half.Z - 0.04), denim), torso)
	wear(Kit.box(model, "Pocket", Vector3.new(0.6, 0.42, 0.08), t * CFrame.new(0, -0.2, -half.Z - 0.12), { color = rgb("2F4C75"), material = M.Fabric }), torso)
	for _, x in { -0.45, 0.45 } do
		wear(Kit.box(model, "Strap", Vector3.new(0.2, 0.75, 0.12), t * CFrame.new(x, 0.45, -half.Z - 0.04), denim), torso)
		wear(Kit.box(model, "StrapBack", Vector3.new(0.2, 1.5, 0.12), t * CFrame.new(x, 0, half.Z + 0.04), denim), torso)
		wear(Kit.ball(model, "Button", 0.18, t * CFrame.new(x, 0.14, -half.Z - 0.12), { color = rgb("F0C04E"), material = M.Metal }), torso)
	end
	return model
end

-- Grandma: lilac cardigan, long skirt, a bun with a bow. She must never find out about the carpet.
function Figures.oma(parent: Instance, cf: CFrame): Model
	local model = rig(parent, "Oma", cf, { skin = "F3C7A0", shirt = "B58AE0", legs = "6B4FB0", shoes = "D8547F", height = 0.9, width = 0.98 })
	local head, h = face(model, "F4F1FA", "clear", false)
	local hair = { color = rgb("F4F1FA"), material = M.Fabric }
	for _, o in { Vector3.new(0, 0.42, 0.1), Vector3.new(0.36, 0.36, 0.02), Vector3.new(-0.36, 0.36, 0.02), Vector3.new(0.46, 0.05, 0.22), Vector3.new(-0.46, 0.05, 0.22), Vector3.new(0, 0.12, 0.42) } do
		wear(Kit.ball(model, "Hair", 0.84, h * CFrame.new(o), hair), head)
	end
	wear(Kit.ball(model, "Bun", 0.78, h * CFrame.new(0, 0.94, 0.16), hair), head)
	wear(Kit.ball(model, "BowKnot", 0.24, h * CFrame.new(0, 0.74, -0.2), { color = rgb("FF5C8A") }), head)
	for _, x in { -1, 1 } do
		wear(Kit.box(model, "Bow", Vector3.new(0.36, 0.3, 0.16), h * CFrame.new(x * 0.24, 0.76, -0.2) * CFrame.Angles(0, 0, x * 0.35), { color = rgb("FF5C8A") }), head)
	end
	local torso = model:FindFirstChild("UpperTorso") :: BasePart
	for i = -3, 3 do
		wear(Kit.ball(model, "Pearl", 0.2, torso.CFrame * CFrame.new(i * 0.17, 0.62 - (9 - i * i) * 0.045, -torso.Size.Z / 2 - 0.06), { color = rgb("FFF8E7") }), torso)
	end
	-- the skirt hangs on the hips and widens downwards; an apron with a heart in front
	local hips = model:FindFirstChild("LowerTorso") :: BasePart
	local c = hips.CFrame
	for i, ring in { { 2.05, 0.62, 0 }, { 2.4, 0.62, -0.58 }, { 2.75, 0.62, -1.16 } } do
		wear(Kit.cyl(model, "Skirt", ring[1], ring[2], c * CFrame.new(0, ring[3], 0), { color = rgb(if i == 3 then "6B4FB0" else "7D5FC6"), material = M.Fabric }), hips)
	end
	wear(Kit.box(model, "Apron", Vector3.new(1.2, 1.7, 0.12), c * CFrame.new(0, -0.5, -1.22) * CFrame.Angles(0.14, 0, 0), { color = rgb("FFF8E7"), material = M.Fabric }), hips)
	wear(Kit.ball(model, "Pocket", 0.34, c * CFrame.new(0, -0.35, -1.28), { color = rgb("FF5C8A") }), hips)
	return model
end

function Figures.mayor(parent: Instance, cf: CFrame): Model
	local model = rig(parent, "Buergermeisterin", cf, { skin = "C98F63", shirt = "5B3E8A", legs = "3B2B57", shoes = "2B2138" })
	local head, h = face(model, "4A2C1A", nil, false)
	for _, o in { Vector3.new(0, 0.5, 0.15), Vector3.new(0.4, 0.35, 0.3), Vector3.new(-0.4, 0.35, 0.3), Vector3.new(0, 0.95, 0.35) } do
		wear(Kit.ball(model, "Hair", 0.95, h * CFrame.new(o), { color = rgb("4A2C1A"), material = M.Fabric }), head)
	end
	local torso = model:FindFirstChild("UpperTorso") :: BasePart
	for i = -3, 3 do -- the golden chain of office
		wear(Kit.ball(model, "Chain", 0.24, torso.CFrame * CFrame.new(i * 0.2, 0.45 - (9 - i * i) * 0.09, -torso.Size.Z / 2 - 0.08), { color = rgb("F4C542"), material = M.Metal }), torso)
	end
	return model
end

function Figures.reporter(parent: Instance, cf: CFrame): Model
	local model = rig(parent, "Reporter", cf, { skin = "F0D0B0", shirt = "F2B632", legs = "5A5F6B", shoes = "FFFFFF" })
	local head, h = face(model, "D9772B", "clear", false)
	wear(Kit.ball(model, "Hair", 1.25, h * CFrame.new(0, 0.38, 0.14), { color = rgb("D9772B"), material = M.Fabric }), head)
	local hand = model:FindFirstChild("RightHand") :: BasePart
	wear(Kit.cyl(model, "Mic", 0.18, 0.9, hand.CFrame * CFrame.new(0, -0.1, -0.5) * CFrame.Angles(1.2, 0, 0), { color = rgb("22242A") }), hand)
	wear(Kit.ball(model, "MicHead", 0.42, hand.CFrame * CFrame.new(0, 0.1, -0.98), { color = rgb("3E8FB0"), material = M.Fabric }), hand)
	return model
end

-- a hired worker: shirt in one of several colours (attribute Shirt), cap, headphones, dark trousers
function Figures.worker(parent: Instance, cf: CFrame): Model
	local model = rig(parent, "Worker", cf, { skin = "D9A06F", shirt = "FF7A2B", legs = "2C3348", shoes = "F1F4F7" })
	for _, name in { "UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm" } do
		(model:FindFirstChild(name) :: BasePart):SetAttribute("Shirt", true)
	end
	for _, name in { "LeftLowerArm", "RightLowerArm" } do
		(model:FindFirstChild(name) :: BasePart).Color = rgb("D9A06F")
	end
	local head = model:FindFirstChild("Head") :: BasePart
	local h = head.CFrame
	wear(Kit.cyl(model, "Cap", 1.32, 0.42, h * CFrame.new(0, 0.55, 0.02), { color = rgb("14161D"), material = M.Fabric }), head)
	wear(Kit.box(model, "CapPeak", Vector3.new(0.9, 0.09, 0.62), h * CFrame.new(0, 0.42, -0.76), { color = rgb("14161D"), material = M.Fabric }), head)
	for _, x in { -1, 1 } do
		wear(Kit.cyl(model, "Headphone", 0.52, 0.24, h * CFrame.new(x * 0.66, 0.02, 0) * CFrame.Angles(0, 0, math.pi / 2), { color = rgb("35E0FF") }), head)
	end
	local torso = model:FindFirstChild("UpperTorso") :: BasePart
	wear(Kit.box(model, "Stripe", Vector3.new(torso.Size.X + 0.06, 0.2, torso.Size.Z + 0.06), torso.CFrame * CFrame.new(0, -0.3, 0), { color = rgb("F4F6F8") }), torso)
	return model
end

-- foam drone: carries carpets from the mountain into the hall
function Figures.drone(parent: Instance): Model
	local m = Kit.model(parent, "Drone")
	local body = Kit.ball(m, "Body", 2, CFrame.new(), { color = rgb("35B6C9"), collide = false })
	m.PrimaryPart = body
	Kit.cyl(m, "Belly", 1.6, 0.8, CFrame.new(0, -0.8, 0), { color = rgb("F6F8FA"), collide = false })
	Kit.box(m, "Visor", Vector3.new(1.3, 0.46, 0.5), CFrame.new(0, 0.15, -0.76), { color = rgb("14161D"), collide = false })
	Kit.box(m, "VisorLight", Vector3.new(0.9, 0.12, 0.06), CFrame.new(0, 0.15, -1.03), { color = rgb("35E0FF"), material = M.Neon, collide = false })
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			local tip = Vector3.new(x * 1.6, 0.6, z * 1.6)
			Kit.bar(m, "Arm", Vector3.new(x * 0.5, 0.3, z * 0.5), tip, 0.22, { color = rgb("2C2F36"), collide = false })
			Kit.cyl(m, "Motor", 0.5, 0.5, CFrame.new(tip), { color = rgb("F2B632"), collide = false })
			Kit.box(m, "Rotor", Vector3.new(2, 0.06, 0.24), CFrame.new(tip + Vector3.yAxis * 0.32), { color = rgb("E9EEF2"), transparency = 0.25, collide = false, shadow = false })
		end
	end
	Kit.cyl(m, "Cargo", 0.9, 3, CFrame.new(0, -1.9, 0) * CFrame.Angles(0, 0, math.pi / 2), { color = rgb("B7472A"), material = M.Fabric, collide = false })
	return m
end

function Figures.forklift(parent: Instance): Model
	local m = Kit.model(parent, "Forklift")
	local yellow = { color = rgb("F2B632"), material = M.Metal, collide = false }
	local black = { color = rgb("2C2F36"), collide = false }
	local body = Kit.box(m, "Body", Vector3.new(3.4, 1.7, 4.6), CFrame.new(0, 1.6, 0.6), yellow)
	m.PrimaryPart = body
	Kit.box(m, "Weight", Vector3.new(3.4, 1.2, 1.3), CFrame.new(0, 3, 2.2), yellow)
	Kit.box(m, "Seat", Vector3.new(1.6, 0.5, 1.4), CFrame.new(0, 2.7, 0.9), black)
	Kit.box(m, "SeatBack", Vector3.new(1.6, 1.5, 0.4), CFrame.new(0, 3.4, 1.6), black)
	for _, x in { -1.5, 1.5 } do
		for _, z in { -1.3, 2 } do
			Kit.box(m, "Frame", Vector3.new(0.25, 4, 0.25), CFrame.new(x, 4.3, z), black)
		end
		Kit.box(m, "Mast", Vector3.new(0.3, 6.6, 0.4), CFrame.new(x * 0.7, 3.8, -2.2), { color = rgb("5B6470"), material = M.Metal, collide = false })
		Kit.box(m, "Fork", Vector3.new(0.5, 0.2, 3), CFrame.new(x * 0.55, 0.7, -3.8), { color = rgb("5B6470"), material = M.Metal, collide = false })
		for _, z in { -1.2, 2.1 } do
			Kit.cyl(m, "Wheel", 1.5, 0.7, CFrame.new(x * 1.15, 0.75, z) * CFrame.Angles(0, 0, math.pi / 2), black)
			Kit.cyl(m, "Hub", 0.7, 0.74, CFrame.new(x * 1.15, 0.75, z) * CFrame.Angles(0, 0, math.pi / 2), { color = rgb("D9583B"), collide = false })
		end
	end
	Kit.box(m, "Roof", Vector3.new(3.4, 0.25, 3.8), CFrame.new(0, 6.3, 0.4), yellow)
	Kit.cyl(m, "Beacon", 0.6, 0.6, CFrame.new(0, 6.7, 1.4), { color = rgb("FF8A2B"), material = M.Neon, collide = false })
	-- robot driver
	Kit.box(m, "RobotBody", Vector3.new(1.1, 1.2, 0.8), CFrame.new(0, 3.5, 0.7), { color = rgb("35B6C9"), collide = false })
	Kit.box(m, "RobotHead", Vector3.new(1, 0.8, 0.8), CFrame.new(0, 4.7, 0.6), { color = rgb("F6F8FA"), collide = false })
	Kit.box(m, "VisorLight", Vector3.new(0.76, 0.16, 0.1), CFrame.new(0, 4.75, 0.18), { color = rgb("35E0FF"), material = M.Neon, collide = false })
	for i = 0, 2 do -- the load
		Kit.cyl(m, "Cargo", 1.1, 3.4, CFrame.new(0, 1.35 + i * 0.95, -3.9 + (i % 2) * 0.4) * CFrame.Angles(0, 0, math.pi / 2), { color = ({ rgb("B7472A"), rgb("3E6FA8"), rgb("D7C49E") })[i + 1], material = M.Fabric, collide = false })
	end
	return m
end

-- Separate the slewing arm, trolley and suspended load so each has a true mechanical pivot.
function Figures.crane(parent: Instance, base: CFrame): Model
	local m = Kit.model(parent, "Crane")
	local C, V = CFrame.new, Vector3.new
	local steel = { color = rgb("293E53"), material = M.SmoothPlastic, collide = false }
	local yellow = { color = rgb("FFBD37"), material = M.SmoothPlastic, collide = false }
	local amber = { color = rgb("D98624"), material = M.SmoothPlastic, collide = false, shadow = false }
	local rubber = { color = rgb("243243"), material = M.Rubber, collide = false, shadow = false }
	local pane = { color = rgb("4A9AB7"), material = M.SmoothPlastic, collide = false, shadow = false }
	local foot = Kit.box(m, "Foot", V(9, 1.25, 9), base * C(0, 0.625, 0), { color = rgb("6F7783"), material = M.Plastic })
	foot.TopSurface = Enum.SurfaceType.Studs
	m.PrimaryPart = foot
	Kit.box(m, "Plinth", V(6.6, 1.1, 6.6), base * C(0, 1.6, 0), steel)
	for _, x in { -2, 2 } do
		for _, z in { -2, 2 } do
			Kit.box(m, "Mast", V(0.7, 42, 0.7), base * C(x, 22.8, z), yellow)
		end
	end
	for i = 0, 7 do
		local y = 2.8 + i * 5
		local flip = if i % 2 == 0 then 1 else -1
		for _, s in { -1, 1 } do
			Kit.bar(m, "Brace", base * V(-2 * flip, y, s * 2), base * V(2 * flip, y + 5, s * 2), 0.47, amber)
			Kit.bar(m, "Brace", base * V(s * 2, y, 2 * flip), base * V(s * 2, y + 5, -2 * flip), 0.47, yellow).CastShadow = false
		end
	end
	for _, y in { 2.8, 12.8, 22.8, 32.8, 42.8 } do
		for _, s in { -1, 1 } do
			Kit.box(m, "Crossbar", V(4.5, 0.38, 0.48), base * C(0, y, s * 2), yellow).CastShadow = false
			Kit.box(m, "Crossbar", V(0.48, 0.38, 4.5), base * C(s * 2, y, 0), amber)
		end
	end
	Kit.cyl(m, "Bearing", 5.35, 1.5, base * C(0, 43.8, 0), steel)

	local arm = Kit.model(m, "Arm")
	local top = base * C(0, 45, 0)
	local hub = Kit.cyl(arm, "Hub", 4.7, 1.1, top, yellow)
	-- A cylinder's built-in axis is X. The slewing bearing still needs world-up as local Y.
	hub.PivotOffset = hub.CFrame:ToObjectSpace(top)
	arm.PrimaryPart = hub
	Kit.box(arm, "Cab", V(3.2, 3.5, 3.8), top * C(3.2, 1.4, -0.5), yellow)
	Kit.box(arm, "CabRoof", V(3.55, 0.35, 4.15), top * C(3.2, 3.25, -0.5), steel)
	Kit.box(arm, "CabGlass", V(2.6, 1.65, 0.12), top * C(3.2, 1.87, -2.44), pane)
	Kit.box(arm, "SideGlass", V(0.12, 1.65, 2.85), top * C(4.87, 1.87, -0.55), pane)
	for _, x in { -1.35, 1.35 } do
		Kit.box(arm, "Boom", V(0.56, 0.58, 39), top * C(x, 1.5, -18), yellow)
		for i = 0, 6 do
			local z = -i * 5
			Kit.bar(arm, "BoomBrace", top * V(x, 1.5, z), top * V(0, 4, z - 2.5), 0.34, amber)
			Kit.bar(arm, "BoomBrace", top * V(0, 4, z - 2.5), top * V(x, 1.5, z - 5), 0.34, yellow).CastShadow = false
		end
	end
	Kit.box(arm, "BoomTop", V(0.55, 0.48, 36), top * C(0, 4, -17.5), yellow)
	Kit.box(arm, "EndCap", V(3.35, 0.78, 0.65), top * C(0, 1.5, -37.5), steel)
	Kit.box(arm, "CounterBoom", V(3, 0.65, 10), top * C(0, 1.5, 5), yellow)
	Kit.box(arm, "Counter", V(3.6, 2.4, 3.8), top * C(0, 2.65, 8), steel)
	Kit.box(arm, "CounterBand", V(3.7, 0.3, 3.9), top * C(0, 3.0, 8), amber)

	local trolley = Kit.model(arm, "Trolley")
	local holder = top * C(0, 0.9, -25)
	trolley.PrimaryPart = Kit.box(trolley, "Carrier", V(2.75, 0.8, 1.8), holder, steel)
	Kit.cyl(trolley, "Pulley", 1.0, 1.8, holder * C(0, -0.2, 0) * CFrame.Angles(0, 0, math.pi / 2), amber)
	Kit.cyl(trolley, "Rope", 0.15, 3.5, holder * C(0, -2.15, 0), rubber)
	local grab = Kit.model(trolley, "Grab")
	local jaw = holder * C(0, -4, 0)
	grab.PrimaryPart = Kit.box(grab, "Head", V(2.9, 0.42, 1.7), jaw, yellow)
	for _, x in { -1.18, 1.18 } do
		Kit.box(grab, "Claw", V(0.38, 1.01, 1.2), jaw * C(x, -0.6, 0), steel)
		Kit.box(grab, "Jaw", V(0.75, 0.32, 1.2), jaw * C(x * 0.8, -1.05, 0), steel)
	end
	local cargo = Kit.model(grab, "Carpets")
	for i, color in { "B04B34", "5C6E9E", "DBC08C" } do
		local at = jaw * C(0, -0.88, (i - 2) * 0.64) * CFrame.Angles(0, 0.07 * (i - 2), math.pi / 2)
		local roll = Kit.cyl(cargo, "Roll", 0.63, 2.16, at, { color = rgb(color), material = M.Carpet, collide = false, shadow = false })
		roll.Transparency = 1
		for _, sign in { -1, 1 } do
			local endCap = Kit.cyl(cargo, "RollEnd", 0.41, 0.03, at * C(0, sign * 1.09, 0), { color = rgb("F1D8AD"), material = M.Fabric, collide = false, shadow = false })
			endCap.Transparency = 1
		end
	end
	for _, part in m:GetDescendants() do
		if part:IsA("BasePart") and part ~= foot then part.CanQuery = false end
	end
	return m
end

return Figures
