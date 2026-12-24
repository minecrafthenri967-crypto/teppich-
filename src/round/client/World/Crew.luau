--!strict
-- Crew: the workers and the machines that clean, local to this client. A worker takes dirty carpets from the mountain, lays
-- them under his machines, takes the clean ones along and sells them at the counter. A machine without carpets stands
-- still. How much is brought and cleaned (snapshot.fed) and the money come from the server; this only shows it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage.Shared
local Catalog = require(Shared.Config.CarpetCatalog)
local CarpetRoll = require(Shared.CarpetRoll)
local Economy = require(Shared.Economy)
local Map = require(Shared.Config.Map1)
local Types = require(Shared.Types)
local WasherBelt = require(Shared.WasherBelt)
local Sfx = require(script.Parent.Parent.Wipe.Sfx)
local Ui = require(script.Parent.Parent.Hud.Ui)
local Puppet = require(script.Parent.Puppet)

local Crew = {}
local player = Players.LocalPlayer

local V, C = Vector3.new, CFrame.new
local FLAT = V(1, 0, 1)
local WALK_SPEED = 13
local CLEAN_SECONDS = 8 -- until a carpet under a robot looks clean
local MUD = Color3.fromRGB(155, 117, 86)
local HOLD = { RightShoulder = CFrame.Angles(math.rad(75), 0, 0), LeftShoulder = CFrame.Angles(math.rad(75), 0, 0) }
local SHIRTS = { "FF7A2B", "2F86EE", "23B26D", "7B4DEB", "E8393F", "F2A91C" }

-- the way: gate, the two aisles beside the stations, the foot of the mountain, the front of the counter
local GATE_OUT, GATE_IN = V(205.4, 0, -52), V(203.9, 0, -52) -- on the right, the forklifts drive on the left (WorldView)
local LEFT_AISLE, RIGHT_AISLE = 192.3, 207.7
local HALL_Z = -39.5 -- the crossing to the aisles, behind the turning place of the forklifts
local PICK, SELL = V(209, 0, -81), V(216.3, 0, -62)
local WASHER_STAND = 7.3 -- studs in front of the belt
local WAITING = C(217.2, 1, -32) -- carpets that nobody can clean yet pile up here

type Machine = { at: Vector3, face: Vector3, rug: number?, swap: (number) -> number? } -- swap: new dirty design in, clean one out
type Bot = Machine & { model: Model, body: BasePart, mat: Model, cf: CFrame, size: Vector3, turn: number, cloth: Model?, since: number, sign: BillboardGui }
type Unit = { puppet: Puppet.Puppet, index: number, at: Vector3, look: Vector3, rolls: { Part }, alive: boolean }

function Crew.setVisible(model: Instance, visible: boolean)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Transparency = if visible then 0 else 1
			d.CanCollide = false -- client-only decorations must never snag the character
			d.CanQuery, d.CanTouch = false, false
		end
	end
end

-- a red sign over a machine that does not work
function Crew.sign(adornee: BasePart, text: string, height: number, width: number): (BillboardGui, TextLabel)
	local board = Instance.new("BillboardGui")
	board.Adornee = adornee
	board.Size = UDim2.fromScale(width, width * 0.24)
	board.StudsOffsetWorldSpace = V(0, height, 0)
	board.MaxDistance = 60
	board.LightInfluence = 0
	board.Enabled = false
	local card, face = Ui.card(board, UDim2.new(), UDim2.fromScale(1, 1), "red")
	card.Name = "Card"
	local label = Ui.text(face, text, UDim2.fromScale(0.05, 0.1), UDim2.fromScale(0.9, 0.8), 100, Ui.white)
	local stroke = label:FindFirstChildOfClass("UIStroke")
	if stroke then stroke.StrokeSizingMode, stroke.Thickness = Enum.StrokeSizingMode.ScaledSize, 0.09 end -- the sign shrinks with the distance
	board.Parent = adornee
	return board, label
end

-- the crew works with a handful of designs per visit: every other one would only cost a phone the memory of its picture
local DESIGNS: { number } = {}
for i = 1, 8 do DESIGNS[i] = math.random(#Catalog - 1) end -- the last one is Grandma's
local function newDesign(): number
	return DESIGNS[math.random(#DESIGNS)]
end

-- a rolled carpet in the arms
local function rollPart(design: number, clean: boolean): Part
	local roll = CarpetRoll.new(design, clean, 3.2, 0.95)
	roll.Anchored = true
	return roll
end

function Crew.start(hall: Instance, area: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "LocalCrew"
	folder.Parent = workspace
	local state: Types.RunSnapshot? = nil
	-- how strong one upgrade of a machine is right now
	local function strength(id: string, upgrade: string): number
		return if state then Economy.strength(Map, state.levels, id, upgrade) else 1
	end
	-- drones, forklifts and cranes: they bring carpets where no worker walks
	local function delivered(): boolean
		local now = state
		return now ~= nil and now.helpers.drone.count + now.helpers.forklift.count + now.helpers.crane.count > 0
	end

	---------------------------------------------------------------------------------------------- vacuum robots

	local spots = hall:WaitForChild("HelperSpots")
	-- the shop's display robot doubles as the template
	local template = hall:WaitForChild("Shop"):WaitForChild("Items"):WaitForChild("vacuumRobot"):WaitForChild("Display") :: Model
	local rugModels = ReplicatedStorage:WaitForChild("RugModels")
	local spotCount = #spots:GetChildren()
	for i = 1, spotCount do Crew.setVisible(spots:WaitForChild(`Spot{i}`), false) end
	local bots: { Bot } = {}
	local fedBots, width = 0, 1 -- how many get carpets; their size

	local function addBot(i: number)
		local mat = spots:WaitForChild(`Spot{i}`) :: Model
		Crew.setVisible(mat, true)
		local model = template:Clone()
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then d.Anchored, d.CanCollide, d.CanQuery, d.CastShadow = true, false, false, false end
		end
		model:ScaleTo(width)
		model.Parent = folder
		local cf, size = mat:GetBoundingBox()
		local body = model:FindFirstChildWhichIsA("BasePart", true) :: BasePart
		Sfx.hum("robotLoop", body, 0.35, 26)
		local sign = Crew.sign(body, "BRAUCHT TEPPICHE", 2.4, 4.6)
		local bot: Bot
		bot = {
			model = model, body = body, mat = mat, cf = cf, size = size, turn = math.random() * 6, cloth = nil, rug = nil, since = 0,
			at = cf.Position * FLAT - V(0, 0, 3), face = cf.Position * FLAT,
			sign = sign,
			swap = function(design: number): number?
				local old = bot.rug
				if bot.cloth then bot.cloth:Destroy() end
				local cloth = (rugModels:WaitForChild(Catalog[design].name) :: Model):Clone()
				cloth:ScaleTo(0.4)
				cloth:PivotTo(cf * C(0, size.Y / 2 + 0.05, 0))
				cloth.Parent = folder
				bot.cloth, bot.rug, bot.since = cloth, design, os.clock()
				return old
			end,
		} :: any
		bot.sign.Enabled = true
		bots[i] = bot
	end
	local function dropCloth(bot: Bot)
		if bot.cloth then bot.cloth:Destroy() end
		bot.cloth, bot.rug = nil, nil
	end
	local function removeBot(i: number)
		dropCloth(bots[i])
		bots[i].model:Destroy()
		Crew.setVisible(bots[i].mat, false)
		bots[i] = nil
	end

	local nextBeep = 0
	local function moveBots(dt: number)
		if #bots > 0 and os.clock() > nextBeep then -- now and then one of them chirps
			local bot = bots[math.random(#bots)]
			if nextBeep > 0 and bot.rug then Sfx.at("robotBeep", bot.body, 0.4, nil, 35) end
			nextBeep = os.clock() + math.random(14, 30)
		end
		local pace, wide = math.min(strength("vacuumRobot", "speed"), 2.5), 0.9 + 0.1 * strength("vacuumRobot", "width")
		if wide ~= width then
			width = wide
			for _, bot in bots do bot.model:ScaleTo(wide) end
		end
		for i, bot in bots do
			bot.sign.Enabled = bot.rug == nil and i > fedBots
			if i <= fedBots and delivered() and (not bot.rug or os.clock() - bot.since > 14) then bot.swap(newDesign()) end
			if bot.rug then bot.turn += dt * pace * 0.63 end
			-- A figure eight keeps both axes continuous at the change of lane.
			local u = bot.turn
			local dx, dz = bot.size.X / 2 - 1.15, bot.size.Z / 2 - 1.15
			local x, z = math.sin(2 * u) * dx, math.sin(u) * dz
			local heading = math.atan2(-2 * math.cos(2 * u) * dx, -math.cos(u) * dz)
			bot.model:PivotTo(bot.cf * C(x, bot.size.Y / 2 + 0.1, z) * CFrame.Angles(0, heading, 0))
			local surface = bot.cloth and bot.cloth.PrimaryPart
			local fabric = surface and surface:FindFirstChildOfClass("SurfaceAppearance")
			if fabric then fabric.Color = MUD:Lerp(Color3.new(1, 1, 1), math.clamp((os.clock() - bot.since) * pace / CLEAN_SECONDS, 0, 1)) end
		end
	end

	---------------------------------------------------------------------------------------------- washing machine

	type Washer = Machine & { model: Model, washing: Part?, sign: BillboardGui, text: TextLabel }
	local washers: { Washer } = {}
	for i, name in WasherBelt.machines do
		local model = area:WaitForChild(name) :: Model
		local belt = model:WaitForChild("BeltFrame") :: BasePart
		local sign, text = Crew.sign(model:WaitForChild("Washer_Steel") :: BasePart, "KAPUTT", 4.6, 5.4)
		local washer: Washer
		washer = {
			model = model, sign = sign, text = text, washing = nil, rug = nil,
			at = belt.CFrame:PointToWorldSpace(V(0, 0, WASHER_STAND)) * FLAT, face = belt.Position * FLAT,
			swap = function(design: number): number?
				local old = washer.rug
				if washer.washing then washer.washing:Destroy() end
				washer.washing, washer.rug = nil, design
				if model:GetAttribute("Busy") ~= true then -- a player's own carpet is on the belt: this one goes in unseen
					local carpet = WasherBelt.newCarpet(design, model:GetScale())
					carpet.Parent = model
					washer.washing = carpet
					task.spawn(WasherBelt.ride, carpet, belt.CFrame, model:GetScale())
				end
				return old
			end,
		} :: any
		washers[i] = washer
	end
	task.spawn(function() -- without workers the machines are filled from the big deliveries
		while true do
			task.wait(15)
			local now = state
			if not now or not delivered() or now.helpers.worker.count > 0 or now.fed.washer <= 0 then continue end
			for i = 1, now.helpers.washer.count do washers[i].swap(newDesign()) end
		end
	end)

	---------------------------------------------------------------------------------------------- workers

	local units: { Unit } = {}

	-- the machines that get carpets right now
	local function supplied(): { Machine }
		local list: { Machine } = {}
		local now = state
		if not now then return list end
		if now.fed.washer > 0 then
			for i = 1, now.helpers.washer.count do table.insert(list, washers[i]) end
		end
		for i = 1, math.min(fedBots, #bots) do table.insert(list, bots[i]) end
		return list
	end

	local function place(unit: Unit)
		local at = unit.at
		local ground = math.max(0.1, math.clamp((at.Z + 50.78) / 5.84, 0, 1)) -- the ramp in the gate
		local feet = CFrame.lookAt(V(at.X, ground, at.Z), V(at.X, ground, at.Z) + unit.look)
		unit.puppet:stand(feet)
		for i, roll in unit.rolls do roll.CFrame = feet * C(0, 2.7 + (i - 1) * 0.92, -1.25) end
	end

	local function hold(unit: Unit)
		unit.puppet:pose(if #unit.rolls > 0 then HOLD else {}, 10)
		place(unit)
	end

	local function addRoll(unit: Unit, design: number, clean: boolean)
		local roll = rollPart(design, clean)
		roll.Parent = folder
		table.insert(unit.rolls, roll)
	end

	-- walks through the points; false when the worker is gone
	local function walk(unit: Unit, points: { Vector3 }): boolean
		local pace = strength("worker", "speed")
		unit.puppet:loop("walk", 1.15 * pace)
		for _, point in points do
			while true do
				local dt = RunService.Heartbeat:Wait()
				if not unit.alive then return false end
				local way = (point - unit.at) * FLAT
				local step = WALK_SPEED * pace * dt
				if way.Magnitude <= step then
					unit.at = point
					break
				end
				unit.look = unit.look:Lerp(way.Unit, math.min(1, dt * 9))
				if unit.look.Magnitude < 0.05 then unit.look = way.Unit end
				unit.at += way.Unit * step
				place(unit)
			end
		end
		return true
	end

	local function pause(unit: Unit, towards: Vector3, seconds: number): boolean
		unit.puppet:loop("idle")
		local look = (towards - unit.at) * FLAT
		if look.Magnitude > 0.1 then unit.look = look.Unit end
		place(unit)
		task.wait(seconds)
		return unit.alive
	end

	local function aisle(at: Vector3): number
		return if at.X < 200 then LEFT_AISLE else RIGHT_AISLE
	end

	local function work(unit: Unit)
		local turn = 0 -- where this worker goes on in the list on the next trip
		local side = V((unit.index % 3 - 1) * 3.2, 0, unit.index // 3 * 2.6) -- nobody stands inside somebody else
		while unit.alive do
			local now, list = state, supplied()
			local mine: { Machine } = {}
			local routes = math.min(#units, #list)
			if unit.index <= routes then
				for i, machine in list do
					if (i - 1) % routes == unit.index - 1 then table.insert(mine, machine) end
				end
			end
			if #mine == 0 or not now or now.finished or now.last then
				if not pause(unit, unit.at + unit.look, 1) then return end
				continue
			end
			local dirty: { number }, visits: { Machine } = {}, {}
			local carries = 1 + now.levels.worker.load
			for i = 1, carries do
				if i <= #mine then visits[i] = mine[(turn + i - 1) % #mine + 1] end
				dirty[i] = newDesign()
			end
			turn = (turn + #visits) % #mine

			if not walk(unit, { PICK + side }) or not pause(unit, PICK + V(0, 0, -20), 0.9 / strength("worker", "grip")) then return end
			for _, design in dirty do addRoll(unit, design, false) end
			hold(unit)
			if not walk(unit, { GATE_IN, V(GATE_IN.X, 0, HALL_Z) }) then return end
			for i, machine in visits do
				local lane = aisle(machine.at)
				local last = unit.at
				local gap = if last.Z > 0 then 15 else last.Z -- between the third and the fourth station
				local crossing = if math.abs(last.X - lane) > 4 then { V(last.X, 0, gap), V(lane, 0, gap) } else {}
				table.insert(crossing, V(lane, 0, machine.at.Z))
				table.insert(crossing, machine.at)
				if not walk(unit, crossing) or not pause(unit, machine.face, 0.6 / strength("worker", "grip")) then return end
				local old = machine.swap(dirty[i])
				-- the last machine gets everything that is left
				local count = if i == #visits then #dirty - i + 1 else 1
				for _ = 1, count do
					local dirtyRoll = table.remove(unit.rolls, 1)
					if dirtyRoll then dirtyRoll:Destroy() end
				end
				for n = 1, if old then count else 0 do addRoll(unit, if n == 1 then old :: number else newDesign(), true) end
				hold(unit)
				if not walk(unit, { V(lane, 0, machine.at.Z) }) then return end
			end
			if not walk(unit, { V(unit.at.X, 0, HALL_Z), V(GATE_OUT.X, 0, HALL_Z), GATE_OUT }) then return end
			if #unit.rolls > 0 then
				if not walk(unit, { SELL + V(-(unit.index % 2) * 2.4, 0, 3 - unit.index * 1.5) }) or not pause(unit, SELL + V(10, 0, 0), 0.6 / strength("worker", "grip")) then return end
				for _, roll in unit.rolls do roll:Destroy() end
				table.clear(unit.rolls)
				Sfx.at("sale", unit.puppet.root, 0.14, nil, 24)
				hold(unit)
			end
			if not pause(unit, unit.at + V(0, 0, -10), 2.4 / strength("worker", "coffee") ^ 1.5) then return end
		end
	end

	local workerTemplate = ReplicatedStorage:WaitForChild("HelperModels"):WaitForChild("Worker") :: Model
	local function addWorker(i: number)
		local model = workerTemplate:Clone()
		model.Name = `Mitarbeiter{i}`
		local shirt = Color3.fromHex(SHIRTS[(i - 1) % #SHIRTS + 1])
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
				if d:GetAttribute("Shirt") then d.Color = shirt end
			end
		end
		model.Parent = folder
		local unit: Unit = {
			puppet = Puppet.new(model), index = i, at = V(204 + i * 1.6, 0, -58), look = V(0, 0, -1), rolls = {}, alive = true,
		}
		units[i] = unit
		place(unit)
		task.spawn(work, unit)
	end
	local function removeWorker(i: number)
		units[i].alive = false
		for _, roll in units[i].rolls do roll:Destroy() end
		units[i].puppet:destroy()
		units[i] = nil
	end

	---------------------------------------------------------------------------------------------- carpets that wait

	local waiting, piled = Instance.new("Folder"), 0
	waiting.Name = "Wartende Teppiche"
	waiting.Parent = folder
	-- share of the brought carpets that no machine can clean -> 0..15 rolls in a neat stack
	local function pile(share: number)
		local n = math.ceil(math.clamp(share, 0, 1) * 15)
		if n == piled then return end
		piled = n
		waiting:ClearAllChildren()
		local layer, slot = 0, 0
		for i = 1, n do
			local roll = CarpetRoll.new(DESIGNS[i % #DESIGNS + 1], false, 3.6, 1.2)
			roll.Anchored = true
			roll.CFrame = WAITING * C(0, 0.6 + layer * 1.04, (slot - (4 - layer) / 2) * 1.2)
			roll.Parent = waiting
			slot += 1
			if slot > 4 - layer then layer, slot = layer + 1, 0 end
		end
	end

	---------------------------------------------------------------------------------------------- from the server

	RunService.Heartbeat:Connect(moveBots)
	RunService.Heartbeat:Connect(function()
		local camera = workspace.CurrentCamera
		for _, unit in units do
			local near = unit.puppet:fade(if player:GetAttribute("Cutscene") ~= true and camera then camera.CFrame.Position else nil)
			for _, roll in unit.rolls do roll.LocalTransparencyModifier = if near then 0.85 else 0 end
		end
	end)
	return function(new: Types.RunSnapshot)
		state = new
		local robots, workers = math.min(new.helpers.vacuumRobot.count, spotCount), new.helpers.worker.count
		fedBots = if new.fed.vacuumRobot > 0 then math.max(1, math.round(robots * new.fed.vacuumRobot)) else 0
		for i = #bots, robots + 1, -1 do removeBot(i) end
		for i = #bots + 1, robots do addBot(i) end
		for i = #units, workers + 1, -1 do removeWorker(i) end
		for i = #units + 1, workers do addWorker(i) end
		if new.carried == 0 then -- a new mountain: nobody brings anything
			for _, bot in bots do dropCloth(bot) end
			for _, washer in washers do
				if washer.washing then washer.washing:Destroy() end
				washer.washing, washer.rug = nil, nil
			end
		end
		pile(if new.carried > 0 and not new.finished and not new.last then 1 - new.cleaned / new.carried else 0)
		for i, washer in washers do
			local broken = new.helpers.washer.count < i
			washer.sign.Enabled = broken or new.fed.washer <= 0
			washer.text.Text = if broken then "KAPUTT" else "BRAUCHT TEPPICHE"
		end
	end
end

return Crew
