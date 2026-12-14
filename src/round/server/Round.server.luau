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
local function ownsStation(player: Player): boolean
	local hall = Workspace:FindFirstChild("Hall")
	local stations = hall and hall:FindFirstChild("Stations")
	if not stations then
		return false
	end
	for _, station in stations:GetChildren() do
		if station:GetAttribute("OwnerUserId") == player.UserId then
			return true
		end
	end
	return false
end

-- stars are validated by RunState.completeCarpet (tested there)
Net.get("CarpetDone").OnServerEvent:Connect(function(player, stars)
	if not ownsStation(player) then
		return
	end
	local ok, money, carpets = state:completeCarpet(player.UserId, stars)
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
