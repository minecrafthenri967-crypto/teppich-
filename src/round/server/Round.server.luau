--!strict
-- Round: the game server. Every player has an own run (RunState) and an own saved profile (PlayerData); this script
-- wires the remotes to them, assigns stations, ticks the machines, runs the golden minute and sends the state.
local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net)
local Types = require(ReplicatedStorage.Shared.Types)
local Global = require(ReplicatedStorage.Shared.Config.Global)
local Extras = require(ReplicatedStorage.Shared.Config.Extras)
local Finds = require(ReplicatedStorage.Shared.Config.Finds)
local Story = require(ReplicatedStorage.Shared.Config.Story)
local Economy = require(ReplicatedStorage.Shared.Economy)
local Format = require(ReplicatedStorage.Shared.Format)
local CarpetCatalog = require(ReplicatedStorage.Shared.Config.CarpetCatalog)
local Map1 = require(ReplicatedStorage.Shared.Config.Map1)
local Texts = require(ReplicatedStorage.Shared.Texts)
local CarpetCarry = require(ReplicatedStorage.Shared.CarpetCarry)
local CarpetRoll = require(ReplicatedStorage.Shared.CarpetRoll)
local RunState = require(script.Parent.RunState)
local PlayerData = require(script.Parent.PlayerData)
local Progress = require(script.Parent.Progress)
local Purchases = require(script.Parent.Purchases)
local RateLimit = require(script.Parent.RateLimit)
local CarpetDiscoveries = require(script.Parent.CarpetDiscoveries)
local PayoutStand = require(script.Parent.PayoutStand)

local AUTOSAVE_SECONDS = 60

Net.create()
local stateEvent, metaEvent = Net.get("State"), Net.get("Meta")
local rewardEvent, questEvent = Net.get("Reward"), Net.get("QuestDone")
local LAST_CARPET = #CarpetCatalog -- Grandma's

type Session = {
	player: Player,
	data: PlayerData.Data,
	state: RunState.RunState,
	saving: boolean, -- false: Studio without DataStores
	dirty: boolean,
	metaDirty: boolean,
	friends: number,
	designs: number, -- in the collection
	flowing: boolean, -- the machines earned something since the last snapshot
	questSince: number, -- os.clock() when the running quest began
	lastSale: { at: number, money: number }?, -- for selling together
	washing: { { money: number, carpets: number, gems: number } }, -- in the washing machines, oldest first
	ride: Model?, -- the flying carpet under the feet
	auto: number, -- seconds the auto cleaner has worked on its carpet
	expressEnds: number?, -- server time until which the placed carpet has to be clean
	milestone: number, -- steps of Extras.milestone that are paid already
	savedAt: number,
	replacing: boolean,
}
local sessions: { [Player]: Session } = {}
local buyLimiter = RateLimit.new(Global.buyRateLimit, os.clock)
local carryLimiter = RateLimit.new(Global.carry.rateLimit, os.clock)

local goldenEndsAt = 0 -- server time; 0: no golden minute is running

-- A Humanoid switches the collision of its limbs back on every frame, so only a group keeps players from bumping into
-- Grandpa, the guests and the workers.
PhysicsService:RegisterCollisionGroup("Npc")
PhysicsService:CollisionGroupSetCollidable("Npc", "Default", false)
PhysicsService:CollisionGroupSetCollidable("Npc", "Npc", false)
for _, place in { Workspace, ReplicatedStorage } :: { Instance } do
	for _, humanoid in place:GetDescendants() do
		local npc = if humanoid:IsA("Humanoid") then humanoid.Parent else nil
		if not npc or Players:GetPlayerFromCharacter(npc :: Model) then continue end
		for _, part in npc:GetDescendants() do
			if part:IsA("BasePart") then part.CollisionGroup = "Npc" end
		end
	end
end

---------------------------------------------------------------------------------------------------- state and saving

-- newcomers learn the cleaning first: for them there is no golden minute yet
local function golden(session: Session): boolean
	return goldenEndsAt > 0 and session.data.quest >= Story.eventsFrom
end

local function refreshBoosts(session: Session)
	Progress.applyBoosts(session.data, session.state, {
		friends = session.friends,
		doublePass = session.player:GetAttribute("Pass_doubleMoney") == true,
		goldSet = session.player:GetAttribute("Pass_goldSet") == true,
		golden = golden(session),
		designs = session.designs,
		now = os.time(),
	})
	session.player:SetAttribute("DoubleCashActive", session.player:GetAttribute("Pass_doubleMoney") == true or session.data.boostUntil > os.time())
	session.player:SetAttribute("GoldenEndsAt", if golden(session) then goldenEndsAt else nil)
	session.dirty, session.metaDirty = true, true
end

local function meta(session: Session): Types.Meta
	local data = session.data
	return {
		gems = data.gems,
		gemLevels = data.gemLevels,
		finds = data.finds,
		quest = Progress.quest(data, session.state),
		missions = Progress.missions(data),
		missionDay = data.missionDay,
		prestige = data.prestige,
		moneyMult = session.state.moneyMult,
		friends = session.friends,
		introSeen = data.introSeen,
		saving = session.saving,
		starter = data.starter,
		neon = data.neon,
	}
end

local writing = 0 -- saves on their way; the server waits for them before it closes
local function save(session: Session, release: boolean?): boolean
	session.data.run = session.state:export()
	session.data.seenAt = os.time()
	Progress.keepQuest(session.data)
	session.savedAt = os.clock()
	writing += 1
	local ok = PlayerData.save(session.player.UserId, release)
	writing -= 1
	return ok
end

---------------------------------------------------------------------------------------------------- stations

local function stationList(): { Instance }
	local hall = Workspace:FindFirstChild("Hall")
	local folder = hall and hall:FindFirstChild("Stations")
	local list = {}
	local i = 1
	while folder do
		local station = folder:FindFirstChild(`Station{i}`)
		if not station then break end
		table.insert(list, station)
		i += 1
	end
	return list
end

local function assignStation(player: Player)
	for _, station in stationList() do
		if (station:GetAttribute("OwnerUserId") or 0) == 0 then
			station:SetAttribute("OwnerUserId", player.UserId)
			player:SetAttribute("WaitingForStation", nil)
			return
		end
	end
	player:SetAttribute("WaitingForStation", true) -- more players than stations: the guide says so
	warn(`Round: no free station for {player.Name}, set the server size to {#stationList()}`)
end

local function ownedStation(player: Player): Instance?
	for _, station in stationList() do
		if station:GetAttribute("OwnerUserId") == player.UserId then return station end
	end
	return nil
end

---------------------------------------------------------------------------------------------------- carrying a carpet

local CARRY = Global.carry
local area = Workspace:FindFirstChild("IndustrialHallArea")
local mountain = area and area:FindFirstChild("CarpetMountain")
local industrialHall = area and area:FindFirstChild("IndustrialHall")
local pickupPoint: Vector3? = nil
if mountain and industrialHall and mountain:IsA("Model") and industrialHall:IsA("Model") then
	local cf, size = mountain:GetBoundingBox()
	local point = CarpetCarry.pickupPoint(cf, size, industrialHall:GetPivot().Position)
	-- The mountain's skirt extends under the yard. Keep the pickup on the walkable surface.
	local platform = area and area:FindFirstChild("HallPlatform")
	pickupPoint = if platform and platform:IsA("BasePart")
		then Vector3.new(point.X, platform.Position.Y + platform.Size.Y / 2, point.Z) else point
	Workspace:SetAttribute("CarpetPickupPoint", pickupPoint) -- the client shows its prompt from the same point
else
	warn("Round: Workspace.IndustrialHallArea.CarpetMountain/IndustrialHall missing, carpet pickup disabled")
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then return nil end
	return root
end

local function buildRoll(variant: number, clean: boolean, rarity: string?): Part
	local rare = rarity and (Extras.rarities :: any)[rarity]
	local roll = CarpetRoll.new(variant, clean, CARRY.rollLength, CARRY.rollDiameter, rare and rare.color)
	roll.Name = "CarriedCarpet"
	if not clean then
		for i = 1, 7 do
			local spot = Instance.new("Part")
			spot.Name = "Mud"
			spot.Shape = Enum.PartType.Ball
			spot.Size = Vector3.one * (0.3 + (i * 37 % 10) * 0.025)
			spot.Color = Color3.fromRGB(118, 72, 40)
			spot.Material = Enum.Material.SmoothPlastic
			spot.Massless, spot.CanCollide, spot.CanQuery, spot.CanTouch = true, false, false, false
			local angle = i * 2.4
			local weld = Instance.new("Weld")
			weld.C0 = CFrame.new((i - 4) * 0.24, math.cos(angle) * CARRY.rollDiameter * 0.44, math.sin(angle) * CARRY.rollDiameter * 0.44)
			weld.Part0, weld.Part1 = roll, spot
			weld.Parent = spot
			spot.Parent = roll
		end
	end
	if rare then
		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparkle.Color = ColorSequence.new(rare.color)
		sparkle.LightEmission = 0.8
		sparkle.Rate = 18
		sparkle.Lifetime = NumberRange.new(0.5, 0.9)
		sparkle.Speed = NumberRange.new(0.5, 1.5)
		sparkle.SpreadAngle = Vector2.new(180, 180)
		sparkle.Size = NumberSequence.new(0.35, 0)
		sparkle.Parent = roll
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = rare.color, 9, 1.4
		light.Parent = roll
	end
	return roll
end

-- the next designs the player has not sold yet; afterwards simply the next ones in the catalogue
local function nextVariants(player: Player, count: number): { number }
	local collected = player:GetAttribute("CarpetDiscovered")
	local discovered: { [string]: boolean } = {}
	if type(collected) == "string" then
		for _, name in string.split(collected, ",") do discovered[name] = true end
	end
	local list: { number } = {}
	for index, entry in CarpetCatalog do
		if #list < count and index ~= LAST_CARPET and not discovered[entry.name] then table.insert(list, index) end
	end
	local last = list[#list] or tonumber(player:GetAttribute("CarpetVariant")) or 0
	while #list < count do
		last = last % (LAST_CARPET - 1) + 1
		table.insert(list, last)
	end
	return list
end

local function walkSpeed(session: Session, carrying: boolean): number
	local speed = CARRY.walkSpeed * (1 + Progress.gemBonus(session.data, "speed")) * Economy.bonus(Map1, session.state.levels, "you", "walk")
	if session.ride then speed *= Extras.ride.speed end
	return if carrying then speed * CARRY.walkSpeedMult else speed
end

-- where the rolls sit on the body: one under each arm, the others on the back
local function rollPlace(i: number): CFrame
	if i <= 2 then return CFrame.new(if i == 1 then 1.25 else -1.25, -0.35, -0.7) * CFrame.Angles(0, math.pi / 2, 0) end
	return CFrame.new(0, -0.6 + (i - 3) * CARRY.rollDiameter * 0.95, 1.15)
end

-- Shows the run's carpet state: player attributes for the client, the welded rolls, the walk speed.
-- CarpetBatch: the designs of all rolls, CarpetIndex: which one is being cleaned.
local function syncCarpet(session: Session)
	local player = session.player
	local mine = session.state.players[player.UserId]
	local carpet, items = mine.carpet, mine.items
	local variants = {}
	for i, item in items do variants[i] = tostring(item.variant or 1) end
	player:SetAttribute("CarpetBatch", if carpet then table.concat(variants, ",") else nil)
	player:SetAttribute("CarpetIndex", if carpet then mine.index else nil)
	player:SetAttribute("CarpetState", carpet)
	local character = player.Character
	if not character then return end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
	local carrying = carpet == "carrying" or carpet == "clean"
	local shown = `{carpet} {player:GetAttribute("CarpetBatch")}`
	if carrying and character:GetAttribute("Rolls") ~= shown or not carrying then
		character:SetAttribute("Rolls", if carrying then shown else nil)
		for _, old in character:GetChildren() do
			if old.Name == "CarriedCarpet" then old:Destroy() end
		end
		if carrying and torso and torso:IsA("BasePart") then
			for i, item in items do
				local part = buildRoll(item.variant or 1, carpet == "clean", item.rarity)
				part.CFrame = torso.CFrame * rollPlace(i)
				local weld = Instance.new("WeldConstraint")
				weld.Part0, weld.Part1 = torso, part
				weld.Parent = part
				part.Parent = character
			end
		end
	end
	if humanoid then humanoid.WalkSpeed = walkSpeed(session, carrying) end
end

-- gets on or off the flying carpet; everybody sees it, it wears the design the player had last
local function ride(session: Session, on: boolean)
	local player = session.player
	local root = rootOf(player)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local old = session.ride
	if old then
		session.ride = nil
		if humanoid and old.Parent == player.Character then humanoid.HipHeight -= Extras.ride.height end
		old:Destroy()
	elseif on and root and humanoid then
		local variant = tonumber(player:GetAttribute("CarpetVariant")) or 1
		local models = ReplicatedStorage:FindFirstChild("RugModels")
		local source = models and models:FindFirstChild(CarpetCatalog[variant].name)
		if not source or not source:IsA("Model") then return end
		local rug = source:Clone()
		rug.Name = "FlyingRug"
		rug:ScaleTo(0.5)
		rug:PivotTo(root.CFrame * CFrame.new(0, -root.Size.Y / 2 - humanoid.HipHeight - 0.15, 0) * CFrame.Angles(0, math.pi / 2, 0))
		for _, part in rug:GetDescendants() do
			if not part:IsA("BasePart") then continue end
			part.Anchored, part.Massless, part.CanCollide, part.CanQuery, part.CanTouch = false, true, false, false, false
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = root, part
			weld.Parent = part
		end
		rug.Parent = player.Character
		humanoid.HipHeight += Extras.ride.height
		session.ride = rug
	end
	player:SetAttribute("Riding", if session.ride then true else nil)
	if humanoid then humanoid.WalkSpeed = walkSpeed(session, session.state:carpetState(player.UserId) == "carrying" or session.state:carpetState(player.UserId) == "clean") end
end
Net.get("RideRug").OnServerEvent:Connect(function(player)
	local session = sessions[player]
	if not session or not carryLimiter:allow(player.UserId) then return end
	if player:GetAttribute("Pass_flyingRug") ~= true or session.state:carpetState(player.UserId) == "placed" then return end
	ride(session, session.ride == nil)
end)

-- the order of the carpet in work is over
local function endExpress(session: Session)
	session.expressEnds = nil
	session.player:SetAttribute("CarpetExpress", nil)
	session.player:SetAttribute("ExpressEndsAt", nil)
end

-- what the client may know about the roll that is cleaned next; design first: everything else is shown on top of it
local function describeCurrent(session: Session)
	local player = session.player
	local item = session.state:current(player.UserId)
	endExpress(session)
	if item then player:SetAttribute("CarpetVariant", item.variant) end -- the last design stays: the catalogue goes on from there
	player:SetAttribute("CarpetRarity", item and item.rarity)
	player:SetAttribute("CarpetFind", item and item.find)
	player:SetAttribute("CarpetExpress", item and item.express)
end

-- the clock of an express order runs from the moment its carpet is unrolled
local function startExpress(session: Session)
	if not session.player:GetAttribute("CarpetExpress") then return end
	local pace = Map1.tools[session.state.toolIndex].pace
	session.expressEnds = Workspace:GetServerTimeNow() + Extras.expressSeconds(pace) + Global.unrollSeconds
	session.player:SetAttribute("ExpressEndsAt", session.expressEnds)
end

Net.get("CarpetPickup").OnServerEvent:Connect(function(player)
	local session, root = sessions[player], rootOf(player)
	if
		not session or not pickupPoint or not root or not ownedStation(player)
		or not carryLimiter:allow(player.UserId)
		or CarpetCarry.rectDistance(CFrame.new(pickupPoint), 0, 0, root.Position) > CARRY.pickupRange + 2 -- +2: latency
	then
		return
	end
	local items: { RunState.Item } = {}
	local last = session.state:isLast()
	if last then items[1] = { mult = 1, variant = LAST_CARPET, last = true, payout = 0, credit = 0 } end
	for i, variant in nextVariants(player, if last then 0 else session.state:capacity()) do
		local rarity, extra = Progress.rarity(session.data, math.random(), i > 1), i > 1
		local paid = session.data.neon >= i -- bought in the shop
		if paid then rarity = "neon" end
		local rare = (Extras.rarities :: any)[rarity]
		items[i] = {
			mult = if rare then rare.mult else 1, variant = variant, rarity = if rare then rarity else nil,
			find = Progress.findFor(session.data, math.random(), math.random(), extra),
			express = if Progress.isExpress(session.data, math.random(), extra) then true else nil,
			paid = if paid then true else nil, -- used up when it is sold: nobody loses it by falling over or leaving
			payout = 0, credit = 0,
		}
	end
	if not session.state:pickUpCarpet(player.UserId, items) then return end
	session.dirty = true
	describeCurrent(session)
	syncCarpet(session)
	for _, item in items do
		if item.rarity ~= "neon" then continue end
		for other in sessions do
			if other ~= player then Net.get("RareFound"):FireClient(other, player.DisplayName, item.rarity) end
		end
	end
end)

Net.get("CarpetPlaced").OnServerEvent:Connect(function(player)
	local session, root = sessions[player], rootOf(player)
	local station = ownedStation(player)
	local anchor = station and station:FindFirstChild("Carpet")
	if not session or not anchor or not anchor:IsA("BasePart") or not root or not carryLimiter:allow(player.UserId) then return end
	local cfg = Global.carpet
	if CarpetCarry.rectDistance(anchor.CFrame, cfg.width, cfg.depth, root.Position) > CARRY.placeRange + 2 then return end
	if session.state:placeCarpet(player.UserId) then
		if session.ride then ride(session, false) end -- cleaning is done on foot
		startExpress(session)
		syncCarpet(session)
	end
end)

-- the mud above a hidden thing is gone: pays once per carpet, only what the server itself has hidden there
Net.get("Uncovered").OnServerEvent:Connect(function(player)
	local session, id = sessions[player], player:GetAttribute("CarpetFind")
	if not session or type(id) ~= "string" or session.state:carpetState(player.UserId) ~= "placed" then return end
	player:SetAttribute("CarpetFind", nil)
	local item = session.state:current(player.UserId)
	if item then item.find = nil end
	local money = math.max(Finds.minMoney, session.state:handReward() * Finds.share)
	session.state:grant(money, 0)
	local gems = Progress.found(session.data, id)
	session.dirty, session.metaDirty = true, true
	Net.get("Found"):FireClient(player, id, money, gems)
end)

-- lihfolk-ignore: remote-unvalidated-args stars are checked in RunState.prepareCarpetSale (validStars), combo right here
Net.get("CarpetDone").OnServerEvent:Connect(function(player, stars, combo)
	local session = sessions[player]
	if not session or not ownedStation(player) then return end
	local run = session.state.players[player.UserId]
	local item, seconds = session.state:current(player.UserId), os.clock() - run.placedAt
	local bonus = if type(combo) == "number" and combo == combo then Extras.comboMult(math.floor(combo)) else 1
	if not item or not session.state:prepareCarpetSale(player.UserId, stars, bonus) then return end
	if session.expressEnds then
		local inTime = Workspace:GetServerTimeNow() <= session.expressEnds
		if inTime then
			item.payout *= Extras.express.mult
			Progress.count(session.data, "express")
			session.metaDirty = true
		end
		Net.get("Express"):FireClient(player, inTime)
	end
	if stars == 3 and (session.data.best == 0 or seconds < session.data.best) then
		session.data.best = seconds
		player:SetAttribute("BestTime", seconds)
	end
	if item.last then
		CarpetDiscoveries.discover(player, CarpetCatalog[LAST_CARPET].name)
		session.dirty = true
	end
	if session.state:carpetState(player.UserId) == "placed" then -- the next one of the batch
		describeCurrent(session)
		startExpress(session)
	else
		endExpress(session)
	end
	syncCarpet(session)
end)

---------------------------------------------------------------------------------------------------- washing machine

local function usePaid(session: Session)
	session.data.neon = math.max(0, session.data.neon - 1)
end

-- Washer.server.luau: one carried roll goes into the washing machine with this number; returns its design ...
local consumeCarried = Instance.new("BindableFunction")
consumeCarried.Name = "ConsumeCarriedCarpet"
consumeCarried.OnInvoke = function(player: Player, machine: number): number?
	local session = sessions[player]
	if not session or session.state.helpers.washer.count < machine then return nil end
	local first = session.state:current(player.UserId)
	if first and first.last then return nil end -- Grandma's carpet is washed by hand
	local item = session.state:takeCarried(player.UserId)
	if not item then return nil end
	if item.paid then usePaid(session) end
	local rare = (Extras.rarities :: any)[item.rarity or ""]
	local money, carpets = session.state:handReward()
	table.insert(session.washing, { money = money * item.mult, carpets = carpets, gems = if rare then rare.gems else 0 })
	describeCurrent(session)
	syncCarpet(session)
	return item.variant
end
consumeCarried.Parent = script.Parent
-- ... and pays like a 1-star carpet when it comes out clean
local washerDone = Instance.new("BindableEvent")
washerDone.Name = "WasherDone"
washerDone.Event:Connect(function(player: Player)
	local session = sessions[player]
	local result = session and table.remove(session.washing, 1)
	if not session or not result or session.state:isFinished() then return end
	local money = result.money * session.state.goldenMult
	session.state:grant(money, result.carpets)
	if result.gems > 0 then -- only rare carpets have gems
		session.data.gems += result.gems
		Progress.count(session.data, "gold")
	end
	session.dirty, session.metaDirty = true, true
	rewardEvent:FireClient(player, money, result.carpets, 1)
end)
washerDone.Parent = script.Parent

---------------------------------------------------------------------------------------------------- selling

local stand: PayoutStand.Stand?
local function sell(player: Player)
	local session = sessions[player]
	if not session then return end
	local firstSale = player:GetAttribute("CarpetTutorialSold") ~= true
	local minimum = if firstSale then Economy.upgradePrice(Map1.upgrades.tool[1], 0) else nil
	local now = Workspace:GetServerTimeNow()
	local ok, money, carpets, items = session.state:sellCarpet(player.UserId, minimum)
	if not ok then return end
	player:SetAttribute("CarpetRarity", nil)
	syncCarpet(session)
	player:SetAttribute("CarpetTutorialSold", true)
	for _, item in items do
		local entry = CarpetCatalog[item.variant or 1]
		if stand then stand:playSale(buildRoll(item.variant or 1, true, item.rarity), money / #items) end
		Progress.count(session.data, "sold")
		if item.stars == 3 then Progress.count(session.data, "stars3") end
		if item.paid then usePaid(session) end
		local rare = (Extras.rarities :: any)[item.rarity or ""]
		if rare then
			Progress.count(session.data, "gold")
			session.data.gems += rare.gems
		end
		if CarpetDiscoveries.discover(player, entry.name) then session.data.gems += Extras.designGems end
	end
	-- somebody else sold a moment ago: both get a bit more
	local extra, cfg = 0, Extras.together
	for other, theirs in sessions do
		local sale = theirs.lastSale
		if other == player or not sale or now - sale.at > cfg.seconds then continue end
		extra = money * cfg.share
		theirs.lastSale = nil -- paid once
		theirs.state:grant(sale.money * cfg.share, 0)
		theirs.dirty = true
		rewardEvent:FireClient(other, sale.money * cfg.share, 0, 0, sale.money * cfg.share)
	end
	session.state:grant(extra, 0)
	session.lastSale = { at = now, money = money }
	session.dirty, session.metaDirty = true, true
	rewardEvent:FireClient(player, money + extra, carpets, #items, extra)
end
stand = PayoutStand.new(sell)

-- the carpet cannon next to the own station shoots the clean batch over to the stand
Net.get("ShootCarpets").OnServerEvent:Connect(function(player)
	local session, root, station = sessions[player], rootOf(player), ownedStation(player)
	local anchor = station and station:FindFirstChild("Carpet")
	if not session or not root or not anchor or not anchor:IsA("BasePart") or not carryLimiter:allow(player.UserId) then return end
	if player:GetAttribute("Pass_rugCannon") ~= true or session.state:carpetState(player.UserId) ~= "clean" then return end
	if CarpetCarry.rectDistance(anchor.CFrame, Global.carpet.width, Global.carpet.depth, root.Position) > CARRY.placeRange + 2 then return end
	Net.get("RugShot"):FireAllClients(anchor.CFrame, player:GetAttribute("CarpetBatch"))
	sell(player)
end)

-- carpet rain: a second at a time everybody on the server gets his part
local function rain(name: string)
	local cfg = Extras.rain
	Net.get("Rain"):FireAllClients(name, cfg.seconds)
	for _ = 1, cfg.seconds do
		task.wait(1)
		for _, session in sessions do
			local money, carpets = session.state:handReward()
			local income = session.state:snapshot()
			session.state:grant((money * cfg.carpets * session.state.goldenMult + income.moneyPerSecond * cfg.incomeMinutes * 60) / cfg.seconds,
				carpets * cfg.carpets / cfg.seconds)
			session.dirty = true
		end
	end
end

---------------------------------------------------------------------------------------------------- buying

local function bought(session: Session, counter: string?)
	if counter then Progress.count(session.data, counter) end
	session.dirty, session.metaDirty = true, true
end

-- tools are only sold at the workbench next to the washing machine
local BENCH_RANGE = 14
local bench = area and area:FindFirstChild("UpgradeBench")
local benchAnchor: Part? = nil
if bench and bench:IsA("Model") then
	local cf = bench:GetBoundingBox()
	local anchor = Instance.new("Part")
	anchor.Name = "BenchPrompt"
	anchor.Size, anchor.Transparency, anchor.Anchored = Vector3.one, 1, true
	anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = false, false, false
	anchor.CFrame = cf * CFrame.new(0, -0.8, 0)
	anchor.Parent = area
	local prompt = Instance.new("ProximityPrompt") -- the client opens the window (Hud)
	prompt.Name = "Prompt"
	prompt.ActionText, prompt.ObjectText = Texts.bench_open, Texts.bench_name
	prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight = 0, 11, false
	prompt.Parent = anchor
	benchAnchor = anchor
else
	warn("Round: Workspace.IndustrialHallArea.UpgradeBench missing, tools cannot be bought")
end

local function buyTool(session: Session, id: string): boolean
	local root = rootOf(session.player)
	if not benchAnchor or not root or (root.Position - benchAnchor.Position).Magnitude > BENCH_RANGE then return false end
	local ok = session.state:buyTool(id)
	if ok then bought(session) end
	return ok
end
local function buyHelper(session: Session, id: string): boolean
	local ok = session.state:buyHelper(id)
	if ok then bought(session) end
	return ok
end

-- buy handlers: type-check every argument, then rate-limit per player
local function onBuy(name: string, argCount: number, buy: (Session, ...string) -> ())
	Net.get(name).OnServerEvent:Connect(function(player, ...)
		local args = { ... }
		for i = 1, argCount do
			if typeof(args[i]) ~= "string" then return end
		end
		local session = sessions[player]
		if session and buyLimiter:allow(player.UserId) then buy(session, table.unpack(args, 1, argCount)) end
	end)
end
onBuy("BuyTool", 1, buyTool :: any)
onBuy("BuyHelper", 1, buyHelper :: any)
onBuy("BuyUpgrade", 2, function(session, target, stat)
	if not session.state:buyUpgrade(target, stat) then return end
	bought(session, "upgrades")
	if target == "you" then syncCarpet(session) end -- walk speed
end)
onBuy("BuyGemUpgrade", 1, function(session, id)
	if Progress.buyGemUpgrade(session.data, id) then
		refreshBoosts(session)
		syncCarpet(session) -- walk speed
	end
end)
-- lihfolk-ignore: remote-unvalidated-args index is type- and range-checked in Progress.claimMission
Net.get("ClaimMission").OnServerEvent:Connect(function(player, index)
	local session = sessions[player]
	if session and buyLimiter:allow(player.UserId) and Progress.claimMission(session.data, index) then session.metaDirty = true end
end)
Net.get("IntroSeen").OnServerEvent:Connect(function(player)
	local session = sessions[player]
	if session and not session.data.introSeen then
		session.data.introSeen = true
		session.metaDirty = true
	end
end)

-- a new mountain after the finale: the run starts again, everything permanent stays, +50 % money
Net.get("NewMountain").OnServerEvent:Connect(function(player)
	local session = sessions[player]
	if not session or not session.state:isFinished() or session.replacing then return end
	session.replacing = true
	session.data.prestige += 1
	session.state = RunState.new(Map1, os.clock)
	session.state:addPlayer(player.UserId)
	session.milestone, session.washing, session.lastSale = 0, {}, nil
	endExpress(session)
	session.replacing = false
	refreshBoosts(session)
	syncCarpet(session)
	task.spawn(save, session)
end)

-- machines: Workspace.Hall.Shop.Items.<id> with the attribute ItemType "helper" gets a "Kaufen" prompt
local shop = Workspace:FindFirstChild("Hall") and (Workspace :: any).Hall:FindFirstChild("Shop")
local shopItems = shop and shop:FindFirstChild("Items")
if shopItems then
	for _, item in shopItems:GetChildren() do
		local kind = item:GetAttribute("ItemType")
		local anchor = item:FindFirstChild("PromptAnchor")
		if kind == "helper" and anchor and anchor:IsA("BasePart") then
			local prompt = Instance.new("ProximityPrompt")
			prompt.ActionText = Texts.button_buy
			prompt.ObjectText = (Texts :: any)[`{kind}_{item.Name}`] or item.Name
			prompt.HoldDuration = 0
			prompt.MaxActivationDistance = 9
			prompt.RequiresLineOfSight = false
			prompt.Parent = anchor
			prompt.Triggered:Connect(function(player)
				local session = sessions[player]
				if not session or not buyLimiter:allow(player.UserId) then return end
				buyHelper(session, item.Name)
			end)
		end
	end
else
	warn("Round: Workspace.Hall.Shop.Items missing, wall shop disabled")
end

---------------------------------------------------------------------------------------------------- the golden minute

local nextGoldenAt = 0 -- os.clock(); 0: nobody is far enough yet

local function setGolden(on: boolean)
	goldenEndsAt = if on then Workspace:GetServerTimeNow() + Extras.golden.seconds else 0
	nextGoldenAt = os.clock() + Extras.golden.gap + (if on then Extras.golden.seconds else 0)
	for _, session in sessions do refreshBoosts(session) end
end

local function goldenTick()
	if goldenEndsAt > 0 then
		if Workspace:GetServerTimeNow() >= goldenEndsAt then setGolden(false) end
		return
	end
	local ready = false
	for _, session in sessions do
		if session.data.quest >= Story.eventsFrom and not session.state:isFinished() then ready = true end
	end
	if not ready then return end
	if nextGoldenAt == 0 then nextGoldenAt = os.clock() + Extras.golden.first end
	if os.clock() >= nextGoldenAt then setGolden(true) end
end

-- Studio only: test codes "test" = +1000 money, "test <n>" = +n money, "carpets <n>" = +n carpets, "gems <n>", "quest <n>" = jump, "golden", "finish", "pass <n>" = the n-th game pass, "neon", "rain"
Net.get("RedeemCode").OnServerEvent:Connect(function(player, code)
	local session = sessions[player]
	if not RunService:IsStudio() or not session or typeof(code) ~= "string" or not buyLimiter:allow(player.UserId) then return end
	local word, amount = string.match(string.lower(code), "^(%a+)%s*(%d*)$")
	local n = tonumber(amount) or 1000
	if word == "test" then session.state:grant(n, 0)
	elseif word == "carpets" then session.state:grant(0, n)
	elseif word == "gems" then session.data.gems += n
	elseif word == "quest" then session.data.quest, session.data.questBase = math.clamp(n, 1, #Story.quests), 0
	elseif word == "golden" then setGolden(true)
	elseif word == "neon" then session.data.neon += 1
	elseif word == "rain" then task.spawn(rain, player.DisplayName)
	elseif word == "pass" and Extras.passes[n] then
		player:SetAttribute("Pass_" .. Extras.passes[n].key, true)
		refreshBoosts(session)
	elseif word == "finish" then session.state:finish() end
	session.dirty, session.metaDirty = true, true
end)

---------------------------------------------------------------------------------------------------- players

-- death or reset while carrying: the roll goes with the old character, the hands are free again
local function onCharacter(session: Session, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if sessions[session.player] ~= session then return end
	if humanoid and humanoid:IsA("Humanoid") then
		humanoid.Died:Connect(function()
			if session.state:dropCarpet(session.player.UserId) then
				session.dirty = true
				session.player:SetAttribute("CarpetState", session.state:carpetState(session.player.UserId))
			end
		end)
	end
	session.ride = nil
	session.player:SetAttribute("Riding", nil)
	session.state:dropCarpet(session.player.UserId) -- respawned without dying (LoadCharacter): the roll stayed on the old body
	syncCarpet(session)
end

local function countFriends(session: Session)
	local n = 0
	for other in sessions do
		if other ~= session.player then
			local ok, friends = pcall(session.player.IsFriendsWithAsync, session.player, other.UserId)
			if ok and friends then n += 1 end
		end
	end
	if n ~= session.friends and sessions[session.player] == session then
		session.friends = n
		refreshBoosts(session)
	end
end
local function recountFriends()
	for _, session in sessions do task.spawn(countFriends, session) end
end

local function leaderstats(player: Player): (IntValue, IntValue, StringValue)
	local folder = Instance.new("Folder")
	folder.Name = "leaderstats"
	local carpets, mountains = Instance.new("IntValue"), Instance.new("IntValue")
	carpets.Name, mountains.Name = "Teppiche", "Berge"
	local best = Instance.new("StringValue")
	best.Name = "Bestzeit"
	carpets.Parent, mountains.Parent, best.Parent = folder, folder, folder
	folder.Parent = player
	return carpets, mountains, best
end
local stats: { [Player]: { carpets: IntValue, mountains: IntValue, best: StringValue } } = {}

local function onPlayerAdded(player: Player)
	if sessions[player] then return end
	local data, saving = PlayerData.load(player.UserId)
	if not data then
		player:Kick("Dein Spielstand konnte gerade nicht geladen werden. Bitte komm gleich noch einmal rein!")
		return
	end
	if player.Parent ~= Players then
		PlayerData.save(player.UserId, true) -- left while loading: give the lock back
		return
	end
	Progress.restoreQuest(data)
	local state = RunState.new(Map1, os.clock, data.run)
	state:addPlayer(player.UserId)
	Progress.rollMissions(data, Extras.today())
	local session: Session = {
		player = player, data = data, state = state, saving = saving, dirty = true, metaDirty = true, friends = 0, designs = data.designs,
		flowing = false, questSince = 0, washing = {}, ride = nil, auto = 0,
		expressEnds = nil, milestone = math.floor(state.carpets / Extras.milestone.carpets), savedAt = os.clock(), replacing = false,
	}
	sessions[player] = session
	player:SetAttribute("CarpetTutorialSold", if data.quest > 1 then true else nil)
	local carpets, mountains, best = leaderstats(player)
	stats[player] = { carpets = carpets, mountains = mountains, best = best }
	assignStation(player)
	refreshBoosts(session)
	local away = Progress.awayMoney(data, state, os.time())
	if away > 0 then
		state:grant(away, 0)
		player:SetAttribute("AwayMoney", away) -- Grandpa tells it (StoryView)
	end
	local function countDesigns()
		local names = player:GetAttribute("CarpetDiscovered")
		local n = if type(names) == "string" and names ~= "" then #string.split(names, ",") else 0
		data.designs = math.max(n, data.designs) -- the list arrives after the first boosts, or not at all when its store is down
		session.designs = data.designs
		refreshBoosts(session)
	end
	player:GetAttributeChangedSignal("CarpetDiscovered"):Connect(countDesigns)
	Purchases.loadPasses(player, function()
		if sessions[player] ~= session then return end
		refreshBoosts(session)
		syncCarpet(session)
	end)
	task.spawn(CarpetDiscoveries.load, player)
	player.CharacterAdded:Connect(function(character) onCharacter(session, character) end)
	if player.Character then task.spawn(onCharacter, session, player.Character) end
	recountFriends()
end

Players.PlayerRemoving:Connect(function(player)
	local session = sessions[player]
	sessions[player] = nil
	stats[player] = nil
	for _, station in stationList() do
		if station:GetAttribute("OwnerUserId") == player.UserId then station:SetAttribute("OwnerUserId", nil) end
	end
	for other in sessions do -- somebody without a station gets the free one
		if other:GetAttribute("WaitingForStation") then
			assignStation(other)
			break
		end
	end
	buyLimiter.windows[player.UserId] = nil
	carryLimiter.windows[player.UserId] = nil
	if session then
		save(session, true)
		recountFriends()
	end
	CarpetDiscoveries.release(player)
end)
Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do task.spawn(onPlayerAdded, player) end

game:BindToClose(function()
	for _, session in sessions do task.spawn(save, session, true) end
	local deadline = os.clock() + 25
	while writing > 0 and os.clock() < deadline do task.wait(0.1) end
end)

Purchases.start(function(player: Player): Purchases.Buyer?
	local session = sessions[player]
	if not session then return nil end
	return {
		data = session.data,
		addMoney = function(amount) session.state:grant(amount, 0) end,
		incomePerSecond = function() return session.state:snapshot().moneyPerSecond end,
		finished = function() return session.state:isFinished() or session.state:isLast() end,
		rain = function() task.spawn(rain, player.DisplayName) end,
		changed = function()
			refreshBoosts(session)
			syncCarpet(session)
		end,
		save = function() return save(session) end,
	}
end)

---------------------------------------------------------------------------------------------------- main loop

local sinceBroadcast, sinceProgress, broadcasts = 0, 0, 0
local keepalive = 0

local function progressTick(session: Session)
	local index = Progress.advance(session.data, session.state)
	if index then
		local quest = Story.quests[index]
		session.dirty, session.metaDirty = true, true
		local silent = os.clock() - session.questSince < 1 -- the player had done it before it was asked for: no fanfare
		session.questSince = os.clock()
		questEvent:FireClient(session.player, index, quest.money, quest.gems, silent)
		if index + 1 == Story.eventsFrom then refreshBoosts(session) end -- a golden minute may be running
	end
	-- the auto cleaner works on the station whenever its owner does not
	if session.player:GetAttribute("Pass_autoCleaner") == true and session.state:carpetState(session.player.UserId) ~= "placed" then
		session.auto += 0.25
		if session.auto >= Extras.autoCleaner.seconds then
			session.auto = 0
			local money, carpets = session.state:handReward()
			session.state:grant(money * session.state.goldenMult, carpets)
			session.dirty = true
		end
	end
	local step = math.floor(session.state.carpets / Extras.milestone.carpets)
	if step > session.milestone and not session.state:isFinished() then
		session.milestone = step
		local money = session.state:snapshot().moneyPerSecond * Extras.milestone.seconds + session.state:handReward()
		session.state:grant(money, 0)
		session.data.gems += Extras.milestone.gems
		session.dirty, session.metaDirty = true, true
		Net.get("Milestone"):FireClient(session.player, step * Extras.milestone.carpets, money, Extras.milestone.gems)
	end
	if Progress.rollMissions(session.data, Extras.today()) then session.metaDirty = true end
	if session.data.boostUntil ~= 0 and session.data.boostUntil <= os.time() then
		session.data.boostUntil = 0
		refreshBoosts(session)
	end
	local values = stats[session.player]
	if values then
		values.carpets.Value = math.floor(session.state.carpets)
		values.mountains.Value = session.data.prestige
		values.best.Value = if session.data.best > 0 then Format.time(session.data.best) else "–"
	end
	local quest = Story.quests[session.data.quest]
	if quest and quest.metric == "carpets" and session.state:snapshot().carpetsPerSecond > 0 then session.metaDirty = true end
	if os.clock() - session.savedAt >= AUTOSAVE_SECONDS then task.spawn(save, session) end
	if PlayerData.isLost(session.player.UserId) then
		session.player:Kick("Dein Spielstand ist auf einem anderen Server offen. Bitte komm noch einmal rein!")
	end
end

RunService.Heartbeat:Connect(function(dt)
	for _, session in sessions do
		if session.state:tick(dt) then session.flowing = true end
	end
	sinceBroadcast += dt
	sinceProgress += dt
	keepalive += dt
	if sinceProgress >= 0.25 then
		sinceProgress = 0
		for _, session in sessions do progressTick(session) end
		goldenTick()
	end
	if sinceBroadcast >= 1 / Global.snapshotRate then
		sinceBroadcast = 0
		-- keepalive every 2 s: a client whose scripts connected after the first send still gets everything
		local all = keepalive >= 2
		if all then keepalive = 0 end
		broadcasts += 1
		local slow = broadcasts % 3 == 0 -- running income is news three times a second, a purchase at once
		for player, session in sessions do
			if session.dirty or all or slow and session.flowing then
				session.dirty, session.flowing = false, false
				stateEvent:FireClient(player, session.state:snapshot())
			end
			if session.metaDirty or all then
				session.metaDirty = false
				metaEvent:FireClient(player, meta(session))
			end
		end
	end
end)
