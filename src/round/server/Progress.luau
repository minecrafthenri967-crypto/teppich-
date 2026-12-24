--!strict
-- Progress: story quests, daily missions, gems and boosts on top of a player's saved data. Pure logic, no services.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Story = require(ReplicatedStorage.Shared.Config.Story)
local Extras = require(ReplicatedStorage.Shared.Config.Extras)
local Finds = require(ReplicatedStorage.Shared.Config.Finds)
local Types = require(ReplicatedStorage.Shared.Types)
local PlayerData = require(script.Parent.PlayerData)
local RunState = require(script.Parent.RunState)

type Data = PlayerData.Data
type Run = RunState.RunState

local Progress = {}

function Progress.count(data: Data, counter: string, amount: number?)
	data.counters[counter] = (data.counters[counter] or 0) + (amount or 1)
end

-- states of the run are absolute, everything else is a counter that counts from the quest's start
local function measure(data: Data, run: Run, metric: string): (number, boolean)
	if metric == "carpets" then return run.carpets, true end
	if metric == "tool" then return run.toolIndex, true end
	if metric == "carry" then return run:capacity(), true end
	local helper = string.match(metric, "^helper:(.+)$")
	if helper then
		local state = run.helpers[helper]
		return if state then state.count else 0, true
	end
	return data.counters[metric] or 0, false
end

function Progress.quest(data: Data, run: Run): Types.QuestState?
	local quest = Story.quests[data.quest]
	if not quest then return nil end
	local value, absolute = measure(data, run, quest.metric)
	if not absolute then value -= data.questBase end
	-- "get the deck brush" is a yes/no goal, not "tool 1 of 2"
	if quest.metric == "tool" then return { index = data.quest, value = if value >= quest.target then 1 else 0, target = 1 } end
	return { index = data.quest, value = math.clamp(math.floor(value), 0, quest.target), target = quest.target }
end

-- The story may be rearranged after somebody has played it: the save knows the quest by its id, too.
function Progress.keepQuest(data: Data)
	local quest = Story.quests[data.quest]
	data.questId = if quest then quest.id else "end"
end
function Progress.restoreQuest(data: Data)
	local index = if data.questId == "end" then #Story.quests + 1 else nil
	for i, quest in Story.quests do
		if quest.id == data.questId then index = i end
	end
	if not index then index = math.clamp(data.quest, 1, #Story.quests + 1) end
	if index == data.quest then return end
	data.quest = index :: number
	local quest = Story.quests[data.quest]
	data.questBase = if quest then data.counters[quest.metric] or 0 else 0
end

-- Finishes the running quest when its goal is reached: pays it and starts the next one.
-- Returns the finished quest's index, or nil. One quest per call, so every one is announced.
function Progress.advance(data: Data, run: Run): number?
	local state = Progress.quest(data, run)
	if not state or state.value < state.target then return nil end
	local quest = Story.quests[data.quest]
	run.money += quest.money
	data.gems += quest.gems
	local finished = data.quest
	data.quest += 1
	local following = Story.quests[data.quest]
	data.questBase = if following then data.counters[following.metric] or 0 else 0
	return finished
end

-- new day, new missions
function Progress.rollMissions(data: Data, day: number): boolean
	if data.missionDay == day and #data.missions == #Extras.missions then return false end
	data.missionDay = day
	data.missions = {}
	for i, mission in Extras.missionsOfDay(day) do
		data.missions[i] = { base = data.counters[mission.metric] or 0, claimed = false }
	end
	return true
end

function Progress.missions(data: Data): { Types.MissionState }
	local list = {}
	for i, mission in Extras.missionsOfDay(data.missionDay) do
		local state = data.missions[i]
		if state then
			list[i] = { value = math.clamp((data.counters[mission.metric] or 0) - state.base, 0, mission.target), claimed = state.claimed }
		end
	end
	return list
end

function Progress.claimMission(data: Data, index: any): boolean
	if type(index) ~= "number" then return false end
	local mission, state = Extras.missionsOfDay(data.missionDay)[index], data.missions[index]
	if not mission or not state or state.claimed then return false end
	if (data.counters[mission.metric] or 0) - state.base < mission.target then return false end
	state.claimed = true
	data.gems += mission.gems
	return true
end

function Progress.buyGemUpgrade(data: Data, id: any): boolean
	for _, def in Extras.gemUpgrades do
		if def.id == id then
			local level = data.gemLevels[def.id] or 0
			local price = Extras.gemPrice(def, level)
			if level >= def.maxLevel or data.gems < price then return false end
			data.gems -= price
			data.gemLevels[def.id] = level + 1
			return true
		end
	end
	return false
end

function Progress.gemBonus(data: Data, id: string): number
	for _, def in Extras.gemUpgrades do
		if def.id == id then return def.step * math.min(data.gemLevels[id] or 0, def.maxLevel) end
	end
	return 0
end

export type Boosts = { friends: number, doublePass: boolean, goldSet: boolean, golden: boolean, designs: number, now: number }

-- writes the current multipliers into the run
function Progress.applyBoosts(data: Data, run: Run, boosts: Boosts)
	local money = (1 + Progress.gemBonus(data, "money")) * (1 + Extras.prestigeMoney * data.prestige) * (1 + Extras.friendBoost * boosts.friends)
	money *= 1 + Extras.designMoney * boosts.designs
	if boosts.doublePass then money *= 2 end
	if data.boostUntil > boosts.now then money *= 2 end
	run.moneyMult = money
	run.goldenMult = if boosts.golden then Extras.golden.mult else 1
	run.helperMult = 1 + Progress.gemBonus(data, "machines")
	run.toolMult = (1 + Progress.gemBonus(data, "tool")) * (if boosts.goldSet then Extras.goldSize else 1)
end

-- what the machines earned since the last save (Extras.away)
function Progress.awayMoney(data: Data, run: Run, now: number): number
	local cfg, seconds = Extras.away, now - data.seenAt
	if data.seenAt <= 0 or seconds < cfg.minSeconds or run:isFinished() then return 0 end
	return math.floor(run:snapshot().moneyPerSecond / run.goldenMult * math.min(seconds, cfg.maxSeconds) * cfg.share)
end

-- The next three decide about one roll of a batch. roll, chance and choice are random numbers 0..1; extra: not the first
-- roll of the batch, so what the running quest asks for is already in it and only luck counts.

-- which rarity it has
function Progress.rarity(data: Data, roll: number, extra: boolean?): Extras.Rarity
	local quest = Story.quests[data.quest]
	if quest and quest.metric == "gold" and not extra then return "gold" end
	if data.quest <= 3 then return "normal" end -- the first carpets teach the normal loop
	for _, rarity in { "neon", "rainbow", "gold" } :: { Extras.Rarity } do
		roll -= (Extras.rarities :: any)[rarity].chance
		if roll < 0 then return rarity end
	end
	return "normal"
end

-- Until the first real tool (quest number SAVING) every carpet hides something: slow players would otherwise see nothing
-- new for six minutes, and that is where they leave.
local SAVING = 3

-- the running quest counts this: then luck is not needed
local function asks(data: Data, metric: string): boolean
	local quest = Story.quests[data.quest]
	return quest ~= nil and quest.metric == metric
end

-- is it an express order (Extras.express)?
function Progress.isExpress(data: Data, roll: number, extra: boolean?): boolean
	return asks(data, "express") and not extra or data.quest > 3 and roll < Extras.express.chance
end

-- what it hides under its mud (nil: nothing)
function Progress.findFor(data: Data, chance: number, choice: number, extra: boolean?): string?
	if data.quest <= 1 then return nil end -- the very first carpet teaches the cleaning
	local wanted = not extra and (data.quest <= SAVING or asks(data, "finds"))
	if chance >= Finds.chance and not wanted then return nil end
	-- things that are still missing come up three times as often
	local pool: { string } = {}
	for _, find in Finds.list do
		for _ = 1, if data.finds[find.id] then 1 else 3 do table.insert(pool, find.id) end
	end
	return pool[math.min(#pool, math.floor(choice * #pool) + 1)]
end

-- the player uncovered it: returns the gems (0: known already)
function Progress.found(data: Data, id: string): number
	Progress.count(data, "finds")
	if data.finds[id] then return 0 end
	data.finds[id] = true
	data.gems += Finds.gems
	return Finds.gems
end

return Progress
