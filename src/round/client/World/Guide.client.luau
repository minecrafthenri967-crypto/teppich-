--!strict
-- Guide: leads the way. The first carpet is the tutorial: four steps, each with one sentence, one big arrow and glowing
-- chevrons on the ground, and a drawn hand that shows every cleaning movement. After the first sale the player is free:
-- the way is only shown when something new can be bought or nothing has happened for a while.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").Shared

local Economy = require(Shared.Economy)
local Global = require(Shared.Config.Global)
local Catalog = require(Shared.Config.CarpetCatalog)
local CarpetCarry = require(Shared.CarpetCarry)
local Map = require(Shared.Config.Map1)
local Net = require(Shared.Net)
local Story = require(Shared.Config.Story)
local Texts = require(Shared.Texts)
local Types = require(Shared.Types)
local Ui = require(script.Parent.Parent.Hud.Ui)
local Sfx = require(script.Parent.Parent.Wipe.Sfx)
local HandHint = require(script.Parent.HandHint)

local STUCK_WALKING, STUCK_CLEANING = 15, 9 -- seconds without progress until help comes back after the tutorial
local DOOR = Vector3.new(200, 1, -49)
local INSIDE_Z = -46 -- the hall is north of this line
local ARROWS, GAP = 14, 4.2

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local gui = playerGui:WaitForChild("CarpetGameHUD") :: ScreenGui
local hud = gui:WaitForChild("HUD") :: Frame
local controls = hud:WaitForChild("CarpetControls")

-- the tutorial card: icon, one sentence, four marks for the four steps
local cue, cueFace = Ui.card(controls, UDim2.new(0.5, 0, 0, 0), UDim2.fromOffset(680, 104), "blue")
cue.Name = "Wegweiser"
cue.AnchorPoint = Vector2.new(0.5, 0)
cue.Visible = false
local icon = Ui.icon(cue, "home", UDim2.fromOffset(12, 8), 88)
local title = Ui.text(cueFace, "", UDim2.fromOffset(108, 6), UDim2.new(1, -122, 0, 56), 43, Ui.white, Enum.TextXAlignment.Left)
local marks: { Frame } = {}
for i = 1, 4 do
	local mark = Ui.frame(cueFace, UDim2.fromOffset(110 + (i - 1) * 136, 70), UDim2.fromOffset(124, 16))
	mark.BackgroundTransparency = 0
	Ui.round(mark, 100)
	marks[i] = mark
end
local handHint = HandHint.new(controls :: Frame)
-- the tutorial's goal is behind the player: this sign at the edge of the screen shows which way to turn
local turnSign, turnFace = Ui.card(controls, UDim2.new(), UDim2.fromOffset(136, 136), "blue", 68)
turnSign.Name = "Umdrehen"
turnSign.AnchorPoint = Vector2.new(0.5, 0.5)
turnSign.Visible = false
local turnArrow = Ui.glyph(turnFace, "upgrades", UDim2.fromScale(0.5, 0.5), 84, Ui.accent)
turnArrow.AnchorPoint = Vector2.new(0.5, 0.5)

local folder = Instance.new("Folder")
folder.Name = "LocalGuide"
folder.Parent = workspace
local function part(name: string, size: Vector3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
	p.Parent = folder
	return p
end
local marker = part("Ziel", Vector3.one)
marker.Transparency = 1
local pin = Instance.new("BillboardGui")
pin.Name = "ZielPin"
pin.Adornee = marker
pin.Size = UDim2.fromOffset(200, 104)
pin.AlwaysOnTop = true
pin.LightInfluence = 0
pin.MaxDistance = 650
pin.Enabled = false
pin.ResetOnSpawn = false
pin.Parent = playerGui
local badge, badgeFace = Ui.card(pin, UDim2.new(0.5, -38, 0, 0), UDim2.fromOffset(76, 76), "blue", 36)
badge.Name = "Badge"
local pinIcon = Ui.icon(badgeFace, "home", UDim2.fromScale(0.5, 0.5), 70)
pinIcon.AnchorPoint = Vector2.new(0.5, 0.5)
local distanceText = Ui.text(pin, "", UDim2.new(0, 0, 1, -24), UDim2.new(1, 0, 0, 26), 23, Ui.white)

-- the big tutorial arrow, visible through everything
local bigArrow = Instance.new("Model")
bigArrow.Name = "Zeiger"
do
	local shaft = part("Schaft", Vector3.new(0.95, 1.5, 0.7))
	shaft.CFrame = CFrame.new(0, 0.72, 0)
	shaft.Parent = bigArrow
	for _, side in { -1, 1 } do
		local half = Instance.new("WedgePart")
		half.Size = Vector3.new(0.7, 1.35, 1.2)
		half.CFrame = CFrame.fromMatrix(Vector3.new(side * 0.6, -0.675, 0), Vector3.new(0, 0, -side), Vector3.new(0, -1, 0), Vector3.new(-side, 0, 0))
		half.Anchored = true
		half.CanCollide, half.CanTouch, half.CanQuery, half.CastShadow = false, false, false, false
		half.Parent = bigArrow
	end
	for _, p in bigArrow:GetChildren() do
		if p:IsA("BasePart") then p.Color, p.Material = Ui.colors.orange[1], Enum.Material.SmoothPlastic end
	end
	bigArrow.WorldPivot = CFrame.new(0, -1.35, 0) -- the tip
	local glow = Instance.new("Highlight")
	glow.FillColor, glow.FillTransparency = Ui.colors.orange[1], 0.1
	glow.OutlineColor = Ui.ink
	glow.Parent = bigArrow
end

-- the very first carpet waits visibly at the foot of the pile
local firstRoll = part("ErsterTeppich", Vector3.new(4, 1.5, 1.5))
firstRoll.Shape = Enum.PartType.Cylinder
firstRoll.Color = Ui.colors.orange[1]
for _, face in { Enum.NormalId.Top, Enum.NormalId.Bottom, Enum.NormalId.Front, Enum.NormalId.Back } do
	local texture = Instance.new("Texture")
	texture.Texture, texture.Face = Catalog[1].texture, face
	texture.StudsPerTileU, texture.StudsPerTileV = 4, 2.4
	texture.Parent = firstRoll
end
local shimmer = Instance.new("Highlight")
shimmer.FillTransparency, shimmer.OutlineColor = 1, Ui.colors.yellow[1]
shimmer.Parent = firstRoll
firstRoll.Parent = nil

-- each arrow on the ground is a pair of glowing bars
local arrows: { { Part } } = {}
for i = 1, ARROWS do
	local pair = {}
	for k = 1, 2 do
		local bar = part("Pfeil", Vector3.new(0.55, 0.1, 1.9))
		bar.Material = Enum.Material.Neon
		bar.Color = Color3.new(1, 1, 1)
		bar.Transparency = 1
		pair[k] = bar
	end
	arrows[i] = pair
end

local snapshot: Types.RunSnapshot?
local meta: Types.Meta?
Net.get("State").OnClientEvent:Connect(function(state) snapshot = state end)
Net.get("Meta").OnClientEvent:Connect(function(value) meta = value end)

local function rootPart(): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then root else nil
end

local function stationCarpet(): BasePart?
	local hall = workspace:FindFirstChild("Hall")
	local stations = hall and hall:FindFirstChild("Stations")
	for _, station in if stations then stations:GetChildren() else {} do
		if station:GetAttribute("OwnerUserId") == player.UserId then
			local carpet = station:FindFirstChild("Carpet")
			return if carpet and carpet:IsA("BasePart") then carpet else nil
		end
	end
	return nil
end

local function shopItem(id: string): Vector3?
	local hall = workspace:FindFirstChild("Hall")
	local item = hall and hall:FindFirstChild(id, true)
	local anchor = item and item:FindFirstChild("PromptAnchor")
	return if anchor and anchor:IsA("BasePart") then anchor.Position else nil
end

-- step: 1..4 while it is part of the tutorial's way; urgent: worth showing at once, also after the tutorial
type Goal = { step: number?, icon: string, title: string, at: Vector3?, near: number, urgent: boolean? }

local function cheapestUpgrade(state: Types.RunSnapshot): number
	local best = math.huge
	for _, target in { "you", "tool" } do
		for _, def in Map.upgrades[target] do
			local level = state.levels[target][def.id]
			if level < def.maxLevel then best = math.min(best, Economy.upgradePrice(def, level)) end
		end
	end
	return best
end

local function nextGoal(root: BasePart): Goal?
	local state, info = snapshot, meta
	if not state or not info or state.finished then return nil end
	if player:GetAttribute("WaitingForStation") then
		return { icon = "wait", title = "Gleich wird ein Waschplatz frei", at = nil, near = 0, urgent = true }
	end
	local carpet = player:GetAttribute("CarpetState")
	local station = stationCarpet()
	if carpet == "clean" then
		local stand = workspace:FindFirstChild("PayoutStandInteraction")
		local sell = stand and stand:FindFirstChild("Sell")
		return { step = 4, icon = "sell", title = if state.capacity > 1 then "Verkauf die Teppiche" else "Verkauf den Teppich", at = if sell and sell:IsA("BasePart") then sell.Position else nil, near = 6 }
	elseif carpet == "placed" then
		local away = if station then CarpetCarry.rectDistance(station.CFrame, Global.carpet.width, Global.carpet.depth, root.Position) else 0
		-- next to the carpet the step tracker and the drawn hand take over
		local gone = away > Global.work.equipDistance
		return { step = 3, icon = "scrub", title = if gone then "Zurück zum Teppich" else "", at = if station and gone then station.Position else nil, near = 7 }
	elseif carpet == "carrying" then
		return { step = 2, icon = "home", title = "Leg ihn auf deinen Waschplatz", at = if station then station.Position else nil, near = 8 }
	end
	local pickup = workspace:GetAttribute("CarpetPickupPoint")
	if state.last then return { icon = "ring", title = "Hol Omas Teppich", at = if typeof(pickup) == "Vector3" then pickup else nil, near = 5, urgent = true } end
	local quest = info.quest and Story.quests[info.quest.index]
	if quest then
		if quest.metric == "upgrades" and state.money >= cheapestUpgrade(state) then
			return { icon = "upgrades", title = "Verbesserung kaufen", at = nil, near = 0 }
		elseif quest.metric == "tool" then
			local tool = Map.tools[quest.target]
			if state.money >= tool.price then
				local bench = workspace:FindFirstChild("BenchPrompt", true)
				return { icon = tool.id, title = `Hol dir: {(Texts :: any)["tool_" .. tool.id]}`, at = if bench and bench:IsA("BasePart") then bench.Position else nil, near = 6, urgent = true }
			end
		else
			local id = string.match(quest.metric, "^helper:(.+)$")
			for _, def in Map.helpers do
				if def.id == id and state.money >= Economy.helperPrice(def, state.helpers[def.id].count) then
					return { icon = def.id, title = `Hol dir: {(Texts :: any)["helper_" .. def.id]}`, at = shopItem(def.id), near = 5, urgent = true }
				end
			end
		end
	end
	return { step = 1, icon = "mountain", title = "Hol einen Teppich vom Berg", at = if typeof(pickup) == "Vector3" then pickup else nil, near = 7 }
end

local function placeCue()
	-- while cleaning, the step tracker sits at the top: go below it
	local top = controls:GetAttribute("StepTop") or 76
	local steps = controls:FindFirstChild("StepHud")
	cue.Position = UDim2.new(0.5, 0, 0, top + (if steps and steps:IsA("GuiObject") and steps.Visible and controls:GetAttribute("StepsBelow") ~= true then 100 else 6))
end

local goal: Goal?
local function hideArrows()
	for _, pair in arrows do pair[1].Transparency, pair[2].Transparency = 1, 1 end
end

-- the walking route: through the hall door when start and goal are on different sides of the front wall
local function route(from: Vector3, to: Vector3): { Vector3 }
	if (from.Z > INSIDE_Z) ~= (to.Z > INSIDE_Z) then return { from, DOOR, to } end
	return { from, to }
end

-- the arrows march from the player's feet along the route
local function drawArrows(root: BasePart, at: Vector3)
	local points = route(root.Position, at)
	local shift = (os.clock() * 3.4) % GAP
	local leg, legStart = 1, 0 -- current stretch of the route and its distance from the player
	for i, pair in arrows do
		local along = 3 + (i - 1) * GAP + shift
		local a, b, dir, length
		while leg < #points do
			a, b = points[leg] * Vector3.new(1, 0, 1), points[leg + 1] * Vector3.new(1, 0, 1)
			length = (b - a).Magnitude
			if along - legStart < length then break end
			legStart += length
			leg += 1
		end
		if leg >= #points or not a or not b then
			pair[1].Transparency, pair[2].Transparency = 1, 1
			continue
		end
		dir = (b - a) / length
		local p = a + dir * (along - legStart)
		local y = if p.Z > INSIDE_Z then 1.12 else 0.2
		local frame = CFrame.lookAt(Vector3.new(p.X, y, p.Z), Vector3.new(p.X + dir.X, y, p.Z + dir.Z))
		for k, bar in pair do
			local side = if k == 1 then 1 else -1
			bar.CFrame = frame * CFrame.new(side * 0.5, 0, 0.35) * CFrame.Angles(0, side * 0.75, 0)
			bar.Transparency = 0.15 + i / ARROWS * 0.7
		end
	end
end

local shownStep = 0
local goalKey, goalSince = "", os.clock()
local cleanStep: string?, cleanFrom, cleanBest, movedAt = nil, 0, 0, os.clock()

-- which cleaning movement needs to be shown: in the tutorial until the player gets going, later only when stuck
local function movementHint(tutorial: boolean, cleaning: boolean): string?
	local now = os.clock()
	local step, progress = controls:GetAttribute("CleanStep") :: string?, tonumber(controls:GetAttribute("CleanProgress")) or 0
	if step ~= cleanStep or progress < cleanBest - 0.02 then cleanStep, cleanFrom, cleanBest, movedAt = step, progress, progress, now end
	if progress > cleanBest + 0.003 then cleanBest, movedAt = progress, now end
	if not cleaning then
		movedAt = now
		return nil
	end
	if tutorial and progress - cleanFrom < 0.08 then return step end
	return if now - movedAt > (if tutorial then STUCK_CLEANING / 2 else STUCK_CLEANING) then step else nil
end

local function seen(parent: Instance, name: string): boolean
	local thing = parent:FindFirstChild(name)
	return thing ~= nil and thing:IsA("GuiObject") and thing.Visible
end

local function refresh()
	local root = rootPart()
	local blocked = not gui.Enabled or controls:GetAttribute("PanelOpen") == true or player:GetAttribute("Cutscene") == true
	goal = if root and not blocked then nextGoal(root) else nil
	local tutorial = meta ~= nil and meta.quest ~= nil and meta.quest.index == 1
	local step = goal and goal.step or 0

	-- the card at the top
	cue.Visible = goal ~= nil and goal.title ~= "" and not seen(controls, "StepHud") and (tutorial or player:GetAttribute("WaitingForStation") == true)
	if goal and cue.Visible then
		placeCue()
		Ui.setIcon(icon, goal.icon)
		title.Text = goal.title
		for i, mark in marks do
			mark.Visible = tutorial
			mark.BackgroundColor3 = if i < step then Ui.colors.green[1] elseif i == step then Ui.words else Ui.colors.white[3]
		end
	end
	if tutorial and step > shownStep then
		if shownStep > 0 and (Global.sounds :: any).stepOk then Sfx.play("stepOk", 0.6, 1) end
		if cue.Visible then Ui.pop(cue, 0.7) end
		shownStep = step
	end
	handHint(movementHint(tutorial, not blocked and seen(controls, "StepHud") and not seen(controls, "RollUp") and not seen(hud, "Dialogue")))

	-- the way
	local key = if goal then goal.icon .. goal.title else ""
	if key ~= goalKey then goalKey, goalSince = key, os.clock() end
	local wanted = goal ~= nil and (tutorial or goal.urgent == true or os.clock() - goalSince > STUCK_WALKING)
	local far = false
	if goal and goal.at and root and wanted then
		local distance = ((goal.at - root.Position) * Vector3.new(1, 0, 1)).Magnitude
		far = distance > goal.near
		distanceText.Text = `{math.floor(distance)} m`
		marker.Position = goal.at
		Ui.setIcon(pinIcon, goal.icon)
		bigArrow:ScaleTo(math.clamp(distance / 20, 1, 3.4))
	end
	pin.Enabled = far and not tutorial
	bigArrow.Parent = if far and tutorial then folder else nil
	local waiting = tutorial and step == 1 and goal ~= nil and goal.at ~= nil
	firstRoll.Parent = if waiting then folder else nil
	if waiting and goal and goal.at then firstRoll.CFrame = CFrame.new(goal.at + Vector3.new(0, 0.8, 0.4)) * CFrame.Angles(0, 0.35, 0) end
	if not far then
		goal = nil
		hideArrows()
	end
end

local function drawTurnSign(root: BasePart?)
	turnSign.Visible = false
	local camera, at = workspace.CurrentCamera, goal and goal.at
	if not camera or not root or not at or not bigArrow.Parent then return end
	local points = route(root.Position, at)
	local atDoor = #points > 2 and (points[2] - root.Position).Magnitude < 8
	local ahead = camera.CFrame:PointToObjectSpace(points[if atDoor then 3 else 2])
	local angle = math.atan2(ahead.X, -ahead.Z) -- 0: straight ahead, positive: to the right
	if math.abs(angle) < 0.8 then return end
	local side = math.sign(angle)
	turnSign.Position = UDim2.new(0.5 + side * 0.5, side * (math.abs(math.sin(os.clock() * 5)) * 26 - 100), 0.42, 0)
	turnArrow.Rotation = side * 90 -- the icon points up
	turnSign.Visible = true
end

local elapsed = 1
RunService.Heartbeat:Connect(function(dt)
	elapsed += dt
	if elapsed >= 0.15 then
		elapsed = 0
		refresh()
	end
	local root = rootPart()
	drawTurnSign(root)
	if goal and goal.at and root then
		local t = os.clock()
		drawArrows(root, goal.at)
		pin.StudsOffsetWorldSpace = Vector3.new(0, 3.6 + math.sin(t * 4) * 0.4, 0)
		if bigArrow.Parent then
			bigArrow:PivotTo(CFrame.new(goal.at + Vector3.new(0, 3 + math.abs(math.sin(t * 3.4)) * 1.3, 0)) * CFrame.Angles(0, t * 1.4, 0))
		end
	end
end)
