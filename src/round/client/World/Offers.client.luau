--!strict
-- Offers: what bought things look like in the world, for everybody: the auto cleaner and the carpet cannon at the station of
-- their owner, flying rolls when the cannon is fired, and the carpet rain. Who owns what: player attributes Pass_<key>.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Catalog = require(Shared.Config.CarpetCatalog)
local CarpetRoll = require(Shared.CarpetRoll)
local Global = require(Shared.Config.Global)
local Net = require(Shared.Net)
local Hud = script.Parent.Parent.Hud
local Juice = require(Hud.Juice)
local Ui = require(Hud.Ui)
local Sfx = require(script.Parent.Parent.Wipe.Sfx)
local OfferModels = require(script.Parent.OfferModels)

local folder = Instance.new("Folder")
folder.Name = "LocalOffers"
folder.Parent = workspace
local hall = workspace:WaitForChild("Hall")
local stations = hall:WaitForChild("Stations")
local robotModel = hall:WaitForChild("Shop"):WaitForChild("Items"):WaitForChild("vacuumRobot"):WaitForChild("Display") :: Model
local rugs = ReplicatedStorage:WaitForChild("RugModels")

local function still(model: Instance)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch = true, false, false, false end
	end
end

---------------------------------------------------------------------------------------------------- at the stations

type Place = { cannon: Model?, robot: Model?, rug: Model?, turn: number, design: number, since: number }
local places: { [Instance]: Place } = {}
local MUD = Color3.fromRGB(155, 117, 86)

local function floorOf(anchor: BasePart): CFrame
	return anchor.CFrame * CFrame.new(0, -anchor.Size.Y / 2, 0)
end

local function refresh()
	for _, station in stations:GetChildren() do
		local anchor = station:FindFirstChild("Carpet")
		if not anchor or not anchor:IsA("BasePart") then continue end
		local place = places[station]
		if not place then
			place = { cannon = nil, robot = nil, rug = nil, turn = 0, design = math.random(#Catalog - 1), since = os.clock() }
			places[station] = place
		end
		local id = station:GetAttribute("OwnerUserId")
		local owner = if type(id) == "number" then Players:GetPlayerByUserId(id) else nil
		local wantsCannon = owner ~= nil and owner:GetAttribute("Pass_rugCannon") == true
		if wantsCannon and not place.cannon then
			local cannon = OfferModels.rugCannon()
			cannon:ScaleTo(0.8)
			cannon:PivotTo(floorOf(anchor) * CFrame.new(Global.carpet.width / 2 + 1.9, 0, Global.carpet.depth / 2 - 1.2))
			cannon.Parent = folder
			place.cannon = cannon
		elseif not wantsCannon and place.cannon then
			place.cannon:Destroy()
			place.cannon = nil
		end
		-- the auto cleaner has the station whenever the owner does not
		local wantsRobot = owner ~= nil and owner:GetAttribute("Pass_autoCleaner") == true and owner:GetAttribute("CarpetState") ~= "placed"
		if wantsRobot and not place.robot then
			local robot = robotModel:Clone()
			still(robot)
			robot:ScaleTo(1.5)
			robot.Parent = folder
			place.robot, place.since = robot, 0
		elseif not wantsRobot and place.robot then
			place.robot:Destroy()
			if place.rug then place.rug:Destroy() end
			place.robot, place.rug = nil, nil
		end
		if place.robot and os.clock() - place.since > 20 then -- a new carpet as often as the server pays one
			if place.rug then place.rug:Destroy() end
			place.design, place.since = place.design % (#Catalog - 1) + 1, os.clock()
			local source = rugs:FindFirstChild(Catalog[place.design].name)
			if source and source:IsA("Model") then
				local rug = source:Clone()
				still(rug)
				rug:PivotTo(floorOf(anchor) * CFrame.new(0, 0.14, 0))
				rug.Parent = folder
				place.rug = rug
			end
		end
	end
end
task.spawn(function()
	while true do
		refresh()
		task.wait(0.3)
	end
end)
RunService.Heartbeat:Connect(function(dt)
	for station, place in places do
		local anchor = station:FindFirstChild("Carpet") :: BasePart
		if not place.robot then continue end
		place.turn += dt * 0.9
		local u = place.turn
		local x, z = math.sin(2 * u) * (Global.carpet.width / 2 - 1.6), math.sin(u) * (Global.carpet.depth / 2 - 1.5)
		place.robot:PivotTo(floorOf(anchor) * CFrame.new(x, 0.3, z) * CFrame.Angles(0, math.atan2(-2 * math.cos(2 * u), -math.cos(u)), 0))
		local surface = place.rug and place.rug.PrimaryPart
		local fabric = surface and surface:FindFirstChildOfClass("SurfaceAppearance")
		if fabric then fabric.Color = MUD:Lerp(Color3.new(1, 1, 1), math.clamp((os.clock() - place.since) / 15, 0, 1)) end
	end
end)

---------------------------------------------------------------------------------------------------- flying rolls

type Flight = { roll: Part, from: Vector3, to: Vector3, height: number, age: number, seconds: number, spin: number, thud: boolean }
local flights: { Flight } = {}
local function launch(variant: number, clean: boolean, from: Vector3, to: Vector3, height: number, seconds: number, thud: boolean)
	local roll = CarpetRoll.new(variant, clean, 3.2, 1.05)
	roll.Anchored = true
	roll.CFrame = CFrame.new(from)
	roll.Parent = folder
	table.insert(flights, { roll = roll, from = from, to = to, height = height, age = 0, seconds = seconds, spin = 6 + math.random() * 8, thud = thud })
end
RunService.Heartbeat:Connect(function(dt)
	for i = #flights, 1, -1 do
		local f = flights[i]
		f.age += dt
		local s = f.age / f.seconds
		if s >= 1 then
			if f.thud then Sfx.at("carpetThud", f.roll, 0.35, nil, 50) end
			table.remove(flights, i)
			task.delay(if f.thud then 1.2 else 0, f.roll.Destroy, f.roll)
			f.roll.CFrame = CFrame.new(f.to) * CFrame.Angles(0, f.spin, 0)
		else
			f.roll.CFrame = CFrame.new(f.from:Lerp(f.to, s) + Vector3.yAxis * f.height * 4 * s * (1 - s)) * CFrame.Angles(f.spin * f.age, f.spin, 0)
		end
	end
end)

Net.get("RugShot").OnClientEvent:Connect(function(at: CFrame, batch: string?)
	local stand = workspace:FindFirstChild("PayoutStandInteraction")
	local sell = stand and stand:FindFirstChild("Sell")
	if not sell or not sell:IsA("BasePart") then return end
	local mouth = (at * CFrame.new(Global.carpet.width / 2 + 1.9, 2.6, Global.carpet.depth / 2 - 3.2)).Position
	for i, variant in string.split(batch or "1", ",") do
		task.delay((i - 1) * 0.14, function()
			Sfx.at("carpetThud", (stations:FindFirstChildWhichIsA("BasePart", true)) :: BasePart, 0.8, 0.7, 90)
			-- through the gate: a flat arc below the roof
			launch(tonumber(variant) or 1, true, mouth, sell.Position, 3.2, 0.9, false)
		end)
	end
	if (workspace.CurrentCamera :: Camera).CFrame.Position ~= mouth and ((workspace.CurrentCamera :: Camera).CFrame.Position - mouth).Magnitude < 14 then Juice.kick(6) end
end)

---------------------------------------------------------------------------------------------------- carpet rain

local note, noteFace = Ui.card(Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("CarpetGameHUD"):WaitForChild("HUD"), UDim2.fromScale(0.5, 0.24), UDim2.fromOffset(520, 92), "glass")
note.Name, note.AnchorPoint, note.Visible = "Rain", Vector2.new(0.5, 0.5), false
Ui.text(noteFace, "TEPPICH-REGEN", UDim2.fromOffset(16, 6), UDim2.new(1, -32, 0, 50), 40, Ui.accent)
local thanks = Ui.text(noteFace, "", UDim2.fromOffset(16, 56), UDim2.new(1, -32, 0, 28), 20)
local rains = 0
Net.get("Rain").OnClientEvent:Connect(function(name: string, seconds: number)
	rains += 1
	local mine = rains
	thanks.Text = `Geld für alle! Danke an {name}`
	Ui.pop(note, 0.7)
	task.delay(5, function()
		if rains == mine then note.Visible = false end
	end)
	Sfx.play("eventStart", 0.6, 1)
	local ends = os.clock() + seconds
	while os.clock() < ends do
		-- over the yard, and around whoever stands outside
		local camera = (workspace.CurrentCamera :: Camera).CFrame.Position
		local centre = if camera.Z < -52 then Vector3.new(camera.X, 0, camera.Z) else Vector3.new(201, 0, -74)
		local to = centre + Vector3.new((math.random() - 0.5) * 60, 0.7, (math.random() - 0.5) * 44)
		if to.Z < -54 then launch(math.random(#Catalog - 1), true, to + Vector3.new((math.random() - 0.5) * 8, 55, 0), to, 0, 1.3, math.random() < 0.3) end
		task.wait(0.11)
	end
end)
