--!strict
-- RunState: the group's run (money, carpets, tool, helpers). Pure state, clock injected, no Roblox services.
-- Every number comes from Economy; this module only decides what is allowed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Economy = require(ReplicatedStorage.Shared.Economy)

local MONEY_MULT = 1 -- Phase 1: no money boosts yet

local RunState = {}
RunState.__index = RunState

export type CarpetState = "carrying" | "placed"

type Fields = {
	map: Types.MapConfig,
	now: () -> number,
	startTime: number,
	finishTime: number?,
	money: number,
	carpets: number, -- float: group brake and helpers produce fractions, kept here
	toolIndex: number,
	toolLevels: { width: number, payout: number, amount: number },
	helpers: { [string]: Types.HelperState },
	-- key -> the player's dirty carpet: "carrying" it from the mountain, or "placed" at the station (placedAt)
	players: { [number]: { carpet: CarpetState?, placedAt: number } },
	playerCount: number,
}
export type RunState = typeof(setmetatable({} :: Fields, RunState))

function RunState.new(map: Types.MapConfig, now: () -> number): RunState
	local helpers = {}
	for _, def in map.helpers do
		helpers[def.id] = { count = 0, speed = 0, payout = 0, amount = 0 }
	end
	return setmetatable({
		map = map,
		now = now,
		startTime = now(),
		finishTime = nil,
		money = map.startMoney,
		carpets = 0,
		toolIndex = 1,
		toolLevels = { width = 0, payout = 0, amount = 0 },
		helpers = helpers,
		players = {},
		playerCount = 0,
	}, RunState)
end

local function findHelper(map: Types.MapConfig, id: string): Types.HelperDef?
	for _, def in map.helpers do
		if def.id == id then
			return def
		end
	end
	return nil
end

function RunState.addPlayer(self: RunState, key: number)
	if self.players[key] == nil then
		self.playerCount += 1
		self.players[key] = { carpet = nil, placedAt = 0 }
	end
end

function RunState.removePlayer(self: RunState, key: number)
	if self.players[key] ~= nil then
		self.playerCount -= 1
		self.players[key] = nil
	end
end

function RunState.carpetState(self: RunState, key: number): CarpetState?
	local p = self.players[key]
	return p and p.carpet
end

-- one carpet at a time: only with empty hands and no carpet at the station (distance is checked by the caller)
function RunState.pickUpCarpet(self: RunState, key: number): boolean
	local p = self.players[key]
	if not p or p.carpet ~= nil or self.finishTime ~= nil then
		return false
	end
	p.carpet = "carrying"
	return true
end

-- the carried roll goes onto the station; minWipeSeconds count from here
function RunState.placeCarpet(self: RunState, key: number): boolean
	local p = self.players[key]
	if not p or p.carpet ~= "carrying" then
		return false
	end
	p.carpet = "placed"
	p.placedAt = self.now()
	return true
end

-- death or reset while carrying: the roll is lost (a placed carpet stays)
function RunState.dropCarpet(self: RunState, key: number): boolean
	local p = self.players[key]
	if not p or p.carpet ~= "carrying" then
		return false
	end
	p.carpet = nil
	return true
end

function RunState.isFinished(self: RunState): boolean
	return self.finishTime ~= nil
end

local function brushRadius(self: RunState): number
	return Economy.brushRadius(self.map.tools[self.toolIndex], self.toolLevels.width, self.map.toolUpgrades.width)
end

local function addIncome(self: RunState, money: number, carpets: number)
	self.money += money
	self.carpets += carpets
	if self.carpets >= self.map.goal then
		self.carpets = self.map.goal
		self.finishTime = self.now()
	end
end

local function spend(self: RunState, price: number): boolean
	if self.finishTime ~= nil or self.money < price then
		return false
	end
	self.money -= price
	return true
end

-- stars come from the client unchecked: only whole numbers 1..3 (rejects NaN, strings, nil)
local function validStars(stars: any): boolean
	return type(stars) == "number" and stars >= 1 and stars <= 3 and stars % 1 == 0
end

-- returns (accepted, money paid, carpets added); stars only scale the money.
-- Needs a placed carpet; any attempt uses it up (the client rolls it away either way), so a rejected
-- call never leaves the player unable to fetch the next one.
function RunState.completeCarpet(self: RunState, key: number, stars: any): (boolean, number, number)
	local p = self.players[key]
	if not p or p.carpet ~= "placed" then
		return false, 0, 0
	end
	p.carpet = nil
	if
		not validStars(stars)
		or self.finishTime ~= nil
		or self.now() - p.placedAt < Economy.minWipeSeconds(brushRadius(self))
	then
		return false, 0, 0
	end
	local money, carpets = Economy.carpetReward(self.map.tools[self.toolIndex], self.toolLevels, self.map, MONEY_MULT)
	local mult = Economy.groupMultiplier(self.playerCount)
	money *= mult * Economy.starMultiplier(stars)
	carpets *= mult
	addIncome(self, money, carpets)
	return true, money, carpets
end

-- only the next tool in the map's order; equips it
function RunState.buyTool(self: RunState, toolId: string): boolean
	local nextTool = self.map.tools[self.toolIndex + 1]
	if not nextTool or nextTool.id ~= toolId or not spend(self, nextTool.price) then
		return false
	end
	self.toolIndex += 1
	return true
end

-- target "tool" or a helper id with count >= 1
function RunState.buyUpgrade(self: RunState, target: string, stat: string): boolean
	local def: Types.UpgradeDef?, levels: { [string]: number }
	if target == "tool" then
		def = (self.map.toolUpgrades :: any)[stat]
		levels = self.toolLevels :: any
	else
		local helper = self.helpers[target]
		if not helper or helper.count < 1 then
			return false
		end
		def = (self.map.helperUpgrades :: any)[stat]
		levels = helper :: any
	end
	if not def or levels[stat] >= def.maxLevel or not spend(self, Economy.upgradePrice(def, levels[stat])) then
		return false
	end
	levels[stat] += 1
	return true
end

function RunState.buyHelper(self: RunState, helperId: string): boolean
	local def = findHelper(self.map, helperId)
	if not def then
		return false
	end
	local state = self.helpers[helperId]
	if state.count >= def.maxCount or not spend(self, Economy.helperPrice(def, state.count)) then
		return false
	end
	state.count += 1
	return true
end

-- returns (moneyPerSecond, carpetsPerSecond) of all helpers including the group brake
local function helperRates(self: RunState): (number, number)
	local mult = Economy.groupMultiplier(self.playerCount)
	local money, carpets = 0, 0
	for _, def in self.map.helpers do
		local m, c = Economy.helperRates(def, self.helpers[def.id], self.map, MONEY_MULT)
		money += m * mult
		carpets += c * mult
	end
	return money, carpets
end

-- helper income; returns true when the state changed
function RunState.tick(self: RunState, dt: number): boolean
	if self.finishTime ~= nil then
		return false
	end
	local money, carpets = helperRates(self)
	if carpets <= 0 and money <= 0 then
		return false
	end
	addIncome(self, money * dt, carpets * dt)
	return true
end

function RunState.snapshot(self: RunState): Types.RunSnapshot
	local helpers = {}
	for id, h in self.helpers do
		helpers[id] = table.clone(h)
	end
	local moneyPerSecond, carpetsPerSecond = helperRates(self)
	local radius = brushRadius(self)
	return {
		money = self.money,
		carpets = self.carpets,
		goal = self.map.goal,
		toolId = self.map.tools[self.toolIndex].id,
		toolLevels = table.clone(self.toolLevels),
		helpers = helpers,
		moneyPerSecond = moneyPerSecond,
		carpetsPerSecond = carpetsPerSecond,
		finished = self.finishTime ~= nil,
		elapsed = (self.finishTime or self.now()) - self.startTime,
		minWipeSeconds = Economy.minWipeSeconds(radius),
		brushRadius = radius,
	}
end

return RunState
