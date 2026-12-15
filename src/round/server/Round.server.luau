--!strict
-- Round: owns the run on this server. Wires the client remotes to RunState, assigns stations,
-- ticks helpers and broadcasts the state (throttled to Global.snapshotRate).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net)
local Global = require(ReplicatedStorage.Shared.Config.Global)
local Map1 = require(ReplicatedStorage.Shared.Config.Map1)
local RunState = require(script.Parent.RunState)
local RateLimit = require(script.Parent.RateLimit)
local CarpetCarry = require(ReplicatedStorage.Shared.CarpetCarry)

Net.create()
local state = RunState.new(Map1, os.clock)
local buyLimiter = RateLimit.new(Global.buyRateLimit, os.clock)

local stateEvent = Net.get("State")
local rewardEvent = Net.get("Reward")
local finishedEvent = Net.get("RunFinished")

local dirty = false
local announced = false
local warnedNoStation = false

local function afterChange()
	dirty = true
	if not announced and state:isFinished() then
		announced = true
		finishedEvent:FireAllClients(state:snapshot().elapsed)
	end
end

-- first Station whose OwnerUserId is unset; nil (with one warning) if the hall is missing or full
local function assignStation(player: Player)
	local hall = Workspace:FindFirstChild("Hall")
	local stations = hall and hall:FindFirstChild("Stations")
	if stations then
		local i = 1
		while true do
			local station = stations:FindFirstChild(`Station{i}`)
			if not station then
				break
			end
			local owner = station:GetAttribute("OwnerUserId")
			if owner == nil or owner == 0 then
				station:SetAttribute("OwnerUserId", player.UserId)
				return
			end
			i += 1
		end
	end
	if not warnedNoStation then
		warnedNoStation = true
		warn(`Round: no free Workspace.Hall.Stations.StationN for {player.Name}; player has no station`)
	end
end

local function freeStation(player: Player)
	local hall = Workspace:FindFirstChild("Hall")
	local stations = hall and hall:FindFirstChild("Stations")
	if not stations then
		return
	end
	for _, station in stations:GetChildren() do
		if station:GetAttribute("OwnerUserId") == player.UserId then
			station:SetAttribute("OwnerUserId", nil)
		end
	end
end

local function onPlayerAdded(player: Player)
	state:addPlayer(player.UserId)
	assignStation(player)
	stateEvent:FireClient(player, state:snapshot())
	dirty = true -- player count changed the group brake for everyone
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
Players.PlayerRemoving:Connect(function(player)
	state:removePlayer(player.UserId)
	freeStation(player)
	buyLimiter.windows[player.UserId] = nil
	dirty = true
end)

-- only players who own a station can wipe (also keeps the group total at the 4-player brake)
local function ownedStation(player: Player): Instance?
	local hall = Workspace:FindFirstChild("Hall")
	local stations = hall and hall:FindFirstChild("Stations")
	if not stations then
		return nil
	end
	for _, station in stations:GetChildren() do
		if station:GetAttribute("OwnerUserId") == player.UserId then
			return station
		end
	end
	return nil
end

-- Carrying: a dirty roll from the carpet mountain under the right arm. RunState decides, this part shows it:
-- the player attribute CarpetState ("carrying" | "placed" | nil) for the client, the welded roll, the walk speed.
local CARRY = Global.carry
local carryLimiter = RateLimit.new(CARRY.rateLimit, os.clock)
local mountain = Workspace:FindFirstChild("IndustrialHallArea") and Workspace.IndustrialHallArea:FindFirstChild("CarpetMountain")
local industrialHall = mountain and Workspace.IndustrialHallArea:FindFirstChild("IndustrialHall")
local pickupPoint: Vector3? = nil
if mountain and industrialHall and mountain:IsA("Model") and industrialHall:IsA("Model") then
	local cf, size = mountain:GetBoundingBox()
	pickupPoint = CarpetCarry.pickupPoint(cf, size, industrialHall:GetPivot().Position)
	Workspace:SetAttribute("CarpetPickupPoint", pickupPoint) -- the client shows its prompt from the same point
else
	warn("Round: Workspace.IndustrialHallArea.CarpetMountain/IndustrialHall missing, carpet pickup disabled")
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return nil
	end
	return root
end

local function buildRoll(): Part
	local roll = Instance.new("Part")
	roll.Name = "CarriedCarpet"
	roll.Shape = Enum.PartType.Cylinder -- axis along X
	roll.Size = Vector3.new(CARRY.rollLength, CARRY.rollDiameter, CARRY.rollDiameter)
	roll.Material = Enum.Material.Fabric
	roll.Color = Color3.fromRGB(96, 76, 58)
	roll.Massless = true
	roll.CanCollide = false
	roll.CanQuery = false
	roll.CanTouch = false
	-- the dirty carpet on the curved outside (the four side faces of a cylinder wrap around it)
	for _, face in { Enum.NormalId.Top, Enum.NormalId.Bottom, Enum.NormalId.Front, Enum.NormalId.Back } do
		for _, image in { Global.images.carpetClean, Global.images.dirtCrust } do
			local texture = Instance.new("Texture")
			texture.Texture = image
			texture.Face = face
			texture.StudsPerTileU = CARRY.rollLength
			texture.StudsPerTileV = CARRY.rollDiameter * 1.6
			texture.Parent = roll
		end
	end
	return roll
end

local function syncCarpet(player: Player)
	local carpet = state:carpetState(player.UserId)
	player:SetAttribute("CarpetState", carpet)
	local character = player.Character
	if not character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
	local roll = character:FindFirstChild("CarriedCarpet")
	if carpet == "carrying" and not roll and torso and torso:IsA("BasePart") then
		local part = buildRoll()
		-- under the right arm, pointing forward: the cylinder's X axis turned onto the torso's -Z
		part.CFrame = torso.CFrame * CFrame.new(1.25, -0.35, -0.7) * CFrame.Angles(0, math.pi / 2, 0)
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = torso
		weld.Part1 = part
		weld.Parent = part
		part.Parent = character
	elseif carpet ~= "carrying" and roll then
		roll:Destroy()
	end
	if humanoid then
		-- shortcut: Humanoid.WalkSpeed; switch to an ability attribute if the place moves to the Character Controller Library
		local base = game:GetService("StarterPlayer").CharacterWalkSpeed
		humanoid.WalkSpeed = if carpet == "carrying" then base * CARRY.walkSpeedMult else base
	end
end

Net.get("CarpetPickup").OnServerEvent:Connect(function(player)
	local root = rootOf(player)
	if
		not pickupPoint
		or not root
		or not carryLimiter:allow(player.UserId)
		or CarpetCarry.rectDistance(CFrame.new(pickupPoint), 0, 0, root.Position) > CARRY.pickupRange + 2 -- +2: latency
	then
		return
	end
	if state:pickUpCarpet(player.UserId) then
		syncCarpet(player)
	end
end)

Net.get("CarpetPlaced").OnServerEvent:Connect(function(player)
	local station = ownedStation(player)
	local anchor = station and station:FindFirstChild("Carpet")
	local root = rootOf(player)
	if not anchor or not anchor:IsA("BasePart") or not root or not carryLimiter:allow(player.UserId) then
		return
	end
	local carpetCfg = Global.carpet
	if CarpetCarry.rectDistance(anchor.CFrame, carpetCfg.width, carpetCfg.depth, root.Position) > CARRY.placeRange + 2 then
		return
	end
	if state:placeCarpet(player.UserId) then
		syncCarpet(player)
	end
end)

-- death or reset while carrying: the roll goes with the old character, the hands are free again
local function onCharacter(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and humanoid:IsA("Humanoid") then
		humanoid.Died:Connect(function()
			if state:dropCarpet(player.UserId) then
				player:SetAttribute("CarpetState", state:carpetState(player.UserId))
			end
		end)
	end
	state:dropCarpet(player.UserId) -- respawned without dying (LoadCharacter): the roll stayed on the old body
	syncCarpet(player)
end
local function watchCharacters(player: Player)
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
end
Players.PlayerAdded:Connect(watchCharacters)
for _, player in Players:GetPlayers() do
	watchCharacters(player)
end

-- stars are validated by RunState.completeCarpet (tested there)
-- lihfolk-ignore: remote-unvalidated-args stars are type- and range-checked in RunState.completeCarpet (validStars)
Net.get("CarpetDone").OnServerEvent:Connect(function(player, stars)
	if not ownedStation(player) then
		return
	end
	local ok, money, carpets = state:completeCarpet(player.UserId, stars)
	syncCarpet(player) -- any attempt uses the placed carpet up
	if ok then
		rewardEvent:FireClient(player, money, carpets)
		afterChange()
	end
end)

-- buy handlers: type-check every argument, then rate-limit per player
local function onBuy(name: string, argCount: number, buy: (...string) -> boolean)
	Net.get(name).OnServerEvent:Connect(function(player, ...)
		local args = { ... }
		for i = 1, argCount do
			if typeof(args[i]) ~= "string" then
				return
			end
		end
		if buyLimiter:allow(player.UserId) and buy(table.unpack(args, 1, argCount)) then
			afterChange()
		end
	end)
end
onBuy("BuyTool", 1, function(toolId)
	return state:buyTool(toolId)
end)
onBuy("BuyUpgrade", 2, function(target, stat)
	return state:buyUpgrade(target, stat)
end)
onBuy("BuyHelper", 1, function(helperId)
	return state:buyHelper(helperId)
end)

-- Wall shop: each Workspace.Hall.Shop.Items.<toolId|helperId> (attribute ItemType "tool"|"helper")
-- gets a "Kaufen" ProximityPrompt on its PromptAnchor part. The engine enforces the distance.
local Texts = require(ReplicatedStorage.Shared.Texts)
local shop = Workspace:FindFirstChild("Hall") and Workspace.Hall:FindFirstChild("Shop")
local shopItems = shop and shop:FindFirstChild("Items")
if shopItems then
	for _, item in shopItems:GetChildren() do
		local kind = item:GetAttribute("ItemType")
		local anchor = item:FindFirstChild("PromptAnchor")
		if (kind == "tool" or kind == "helper") and anchor and anchor:IsA("BasePart") then
			local prompt = Instance.new("ProximityPrompt")
			prompt.ActionText = Texts.button_buy
			prompt.ObjectText = Texts[`{kind}_{item.Name}`] or item.Name
			prompt.HoldDuration = 0
			prompt.MaxActivationDistance = 9
			prompt.RequiresLineOfSight = false
			prompt.Parent = anchor
			prompt.Triggered:Connect(function(player)
				if not buyLimiter:allow(player.UserId) then
					return
				end
				local ok = if kind == "tool" then state:buyTool(item.Name) else state:buyHelper(item.Name)
				if ok then
					afterChange()
				end
			end)
		end
	end
else
	warn("Round: Workspace.Hall.Shop.Items missing, wall shop disabled")
end

-- shortcut: test code "Test" = +1000 money, Studio only; replace with a real code system before release.
Net.get("RedeemCode").OnServerEvent:Connect(function(player, code)
	if not RunService:IsStudio() or typeof(code) ~= "string" or not buyLimiter:allow(player.UserId) then
		return
	end
	if string.lower(code) == "test" and not state:isFinished() then
		state.money += 1000
		afterChange()
	end
end)

local sinceBroadcast = math.huge
RunService.Heartbeat:Connect(function(dt)
	if state:tick(dt) then
		afterChange()
	end
	sinceBroadcast += dt
	-- Keepalive every 2 s: a client whose LocalScript connected after its join snapshot still gets state.
	if (dirty and sinceBroadcast >= 1 / Global.snapshotRate) or sinceBroadcast >= 2 then
		dirty = false
		sinceBroadcast = 0
		stateEvent:FireAllClients(state:snapshot())
	end
end)
