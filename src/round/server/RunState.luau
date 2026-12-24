--!strict
-- RunState: one player's run (money, carpets, tool, machines). Pure state, clock injected, no Roblox services.
-- Every number comes from Economy; this module only decides what is allowed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Economy = require(ReplicatedStorage.Shared.Economy)

local RunState = {}
RunState.__index = RunState

-- carrying: dirty rolls in the hands. placed: they lie at the station and are cleaned one after the other.
-- clean: all of them are clean and in the hands again
export type CarpetState = "carrying" | "placed" | "clean"
-- one roll of a batch; last: Grandma's carpet, cleaning it finishes the run. variant, rarity, find, express and paid (a bought neon carpet) belong to the caller, stars, payout and credit are set when it is clean
export type Item = { mult: number, variant: number?, rarity: string?, find: string?, express: boolean?, paid: boolean?, last: boolean?, stars: number?, payout: number, credit: number }

type Fields = {
	map: Types.MapConfig,
	now: () -> number,
	startTime: number,
	finishTime: number?,
	money: number,
	carpets: number, -- float: group brake and helpers produce fractions, kept here
	toolIndex: number,
	levels: Types.Levels,
	helpers: { [string]: { count: number } },
	players: { [number]: { carpet: CarpetState?, placedAt: number, items: { Item }, index: number } }, -- index: the item being cleaned
	playerCount: number,
	moneyMult: number, -- all lasting money boosts together (gems, prestige, friends, collection, passes)
	goldenMult: number, -- the golden minute: counts when the money comes in, not when a carpet gets clean
	helperMult: number, -- machine speed boosts
	toolMult: number, -- brush size boost
}
-- what a save keeps of a run
export type Saved = {
	money: number,
	carpets: number,
	toolIndex: number,
	levels: { [string]: { [string]: number } },
	helpers: { [string]: { count: number } },
	elapsed: number,
}
export type RunState = typeof(setmetatable({} :: Fields, RunState))

-- a stored number, or the fallback for anything broken (NaN, negative, missing, wrong type)
local function number(value: any, fallback: number, max: number?): number
	if type(value) ~= "number" or value ~= value or value < 0 then return fallback end
	return math.min(value, max or 1e18)
end

function RunState.new(map: Types.MapConfig, now: () -> number, saved: Saved?): RunState
	local helpers = {}
	for _, def in map.helpers do helpers[def.id] = { count = 0 } end
	local levels: Types.Levels = {}
	for target, list in map.upgrades do
		levels[target] = {}
		for _, def in list do levels[target][def.id] = 0 end
	end
	local self: RunState = setmetatable({
		map = map,
		now = now,
		startTime = now(),
		finishTime = nil,
		money = map.startMoney,
		carpets = 0,
		toolIndex = 1,
		levels = levels,
		helpers = helpers,
		players = {},
		playerCount = 0,
		moneyMult = 1,
		goldenMult = 1,
		helperMult = 1,
		toolMult = 1,
	}, RunState)
	if type(saved) == "table" then
		local function inside(value: any, key: string): any
			return if type(value) == "table" then value[key] else nil
		end
		self.money = number(saved.money, map.startMoney)
		self.carpets = number(saved.carpets, 0, map.goal)
		self.toolIndex = math.clamp(math.floor(number(saved.toolIndex, 1)), 1, #map.tools)
		for target, list in map.upgrades do
			for _, def in list do
				levels[target][def.id] = math.floor(number(inside(inside(saved.levels, target), def.id), 0, def.maxLevel))
			end
		end
		for _, def in map.helpers do
			helpers[def.id].count = math.floor(number(inside(inside(saved.helpers, def.id), "count"), 0, def.maxCount))
		end
		self.startTime = now() - number(saved.elapsed, 0)
		if self.carpets >= map.goal then self.finishTime = now() end
	end
	return self
end

-- a copy two levels deep: { a = { b = 1 } }
local function copy(source: { [string]: any }): any
	local result = {}
	for key, value in source do result[key] = table.clone(value) end
	return result
end

function RunState.export(self: RunState): Saved
	return {
		money = self.money,
		carpets = self.carpets,
		toolIndex = self.toolIndex,
		levels = copy(self.levels),
		helpers = copy(self.helpers),
		elapsed = (self.finishTime or self.now()) - self.startTime,
	}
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
		self.players[key] = { carpet = nil, placedAt = 0, items = {}, index = 1 }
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

-- how many carpets the player can carry at once
function RunState.capacity(self: RunState): number
	local extra = 0
	for _, def in self.map.upgrades.you do
		if def.effect == "carry" then extra += def.step * self.levels.you[def.id] end
	end
	return 1 + extra
end

-- the roll that is cleaned right now, or the first one in the hands
function RunState.current(self: RunState, key: number): Item?
	local p = self.players[key]
	return p and p.items[p.index]
end

-- one batch at a time: only with empty hands and no carpet at the station (distance is checked by the caller)
-- items: up to capacity() rolls; without them one plain carpet
function RunState.pickUpCarpet(self: RunState, key: number, items: { Item }?): boolean
	local p = self.players[key]
	local batch: { Item } = items or { { mult = 1, payout = 0, credit = 0 } :: Item }
	if not p or p.carpet ~= nil or self.finishTime ~= nil or #batch < 1 or #batch > self:capacity() then
		return false
	end
	if self:isLast() ~= (batch[1].last == true) then return false end -- the bottom of the mountain has exactly one roll
	p.carpet, p.items, p.index = "carrying", batch, 1
	return true
end

-- one roll out of the hands (the washing machine takes it): returns it
function RunState.takeCarried(self: RunState, key: number): Item?
	local p = self.players[key]
	if not p or p.carpet ~= "carrying" then return nil end
	local item = table.remove(p.items)
	if #p.items == 0 then p.carpet = nil end
	return item
end

-- the carried rolls go to the station, the first one is unrolled; its minWipeSeconds count from here
function RunState.placeCarpet(self: RunState, key: number): boolean
	local p = self.players[key]
	if not p or p.carpet ~= "carrying" then
		return false
	end
	p.carpet = "placed"
	p.placedAt = self.now()
	return true
end

-- death or reset while carrying: the rolls are lost (what lies at the station stays)
function RunState.dropCarpet(self: RunState, key: number): boolean
	local p = self.players[key]
	if not p or p.carpet ~= "carrying" then
		return false
	end
	p.carpet, p.items = nil, {}
	return true
end

function RunState.isFinished(self: RunState): boolean
	return self.finishTime ~= nil
end

-- Everything is clean except one carpet: machines and sales never take the last one, the player cleans it by hand.
function RunState.isLast(self: RunState): boolean
	return self.finishTime == nil and self.carpets >= self.map.goal - 1
end

function RunState.finish(self: RunState)
	if self.finishTime then return end
	self.carpets, self.finishTime = self.map.goal, self.now()
end

local function tool(self: RunState): Types.ToolDef
	return self.map.tools[self.toolIndex]
end

local function addIncome(self: RunState, money: number, carpets: number)
	self.money += money
	self.carpets = math.min(self.carpets + carpets, self.map.goal - 1)
end

-- money and carpets from outside the hand-cleaning loop (washing machine, finds, purchases)
function RunState.grant(self: RunState, money: number, carpets: number)
	if self.finishTime == nil then addIncome(self, money, carpets) end
end

-- what one carpet cleaned by hand is worth right now with 1 star
function RunState.handReward(self: RunState): (number, number)
	return Economy.carpetReward(tool(self), self.levels, self.map, self.moneyMult)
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

-- Locks in the quote when the carpet at the station is clean; the next one of the batch is unrolled. After the last one
-- all of them are in the hands and must still be brought to the stand. A rejected attempt changes nothing.
-- bonus: money factor on top (combo)
function RunState.prepareCarpetSale(self: RunState, key: number, stars: any, bonus: number?): boolean
	local p = self.players[key]
	if
		not p or p.carpet ~= "placed" or not validStars(stars) or self.finishTime ~= nil
		or self.now() - p.placedAt < Economy.minWipeSeconds(tool(self).pace)
	then
		return false
	end
	if p.items[p.index].last then
		p.carpet, p.items = nil, {}
		self:finish()
		return true
	end
	local money, carpets = self:handReward()
	local mult = Economy.groupMultiplier(self.playerCount)
	local item = p.items[p.index]
	item.payout = money * mult * Economy.starMultiplier(stars) * item.mult * (bonus or 1)
	item.credit, item.stars = carpets * mult, stars
	if p.index < #p.items then
		p.index += 1
		p.placedAt = self.now()
	else
		p.carpet, p.index = "clean", 1
	end
	return true
end

-- sells the whole batch. Returns the items so the caller can count them.
function RunState.sellCarpet(self: RunState, key: number, minimum: number?): (boolean, number, number, { Item })
	local p = self.players[key]
	if not p or p.carpet ~= "clean" or self.finishTime ~= nil then
		return false, 0, 0, {}
	end
	local money, carpets, items = 0, 0, p.items
	for _, item in items do
		money += item.payout
		carpets += item.credit
	end
	money = math.max(money * self.goldenMult, minimum or 0)
	p.carpet, p.items = nil, {}
	addIncome(self, money, carpets)
	return true, money, carpets, items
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

-- target: "you", "tool" or the id of a machine that is owned; id: one of its upgrades
function RunState.buyUpgrade(self: RunState, target: string, id: string): boolean
	local list, machine = self.map.upgrades[target], self.helpers[target]
	if not list or machine and machine.count < 1 then return false end
	for _, def in list do
		if def.id ~= id then continue end
		local levels = self.levels[target]
		if levels[id] >= def.maxLevel or not spend(self, Economy.upgradePrice(def, levels[id])) then return false end
		levels[id] += 1
		return true
	end
	return false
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

-- the chain of carriers and cleaning machines including all boosts and the group brake
local function flow(self: RunState): Economy.Flow
	local now = Economy.flow(self.map, self.helpers, self.levels, self.helperMult * Economy.groupMultiplier(self.playerCount))
	now.money *= self.moneyMult * self.goldenMult
	if self:isLast() then now.carpets, now.money = 0, 0 end -- nothing left to bring
	return now
end

-- helper income; returns true when the state changed
function RunState.tick(self: RunState, dt: number): boolean
	if self.finishTime ~= nil then
		return false
	end
	local now = flow(self)
	if now.carpets <= 0 then
		return false
	end
	addIncome(self, now.money * dt, now.carpets * dt)
	return true
end

function RunState.snapshot(self: RunState): Types.RunSnapshot
	local now, set = flow(self), tool(self)
	return {
		money = self.money,
		carpets = self.carpets,
		goal = self.map.goal,
		toolId = set.id,
		levels = copy(self.levels),
		helpers = copy(self.helpers),
		moneyPerSecond = now.money,
		carpetsPerSecond = now.carpets,
		carried = now.carried,
		cleaned = now.cleaned,
		fed = now.fed,
		last = self:isLast(),
		finished = self.finishTime ~= nil,
		elapsed = (self.finishTime or self.now()) - self.startTime,
		minWipeSeconds = Economy.minWipeSeconds(set.pace),
		reach = Economy.reach(self.map, set, self.levels, self.toolMult),
		capacity = self:capacity(),
	}
end

return RunState
