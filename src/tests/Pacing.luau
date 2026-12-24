--!strict
-- Pacing: plays the whole run with the real RunState, Progress and numbers, as three kinds of players. They clean, sell,
-- buy the best thing they can afford after a sale, save up for the running quest and catch some of the surprises.
-- Used by Cases/Pacing_Test and for tuning (Studio, Edit): print(require(game.ServerStorage.UnitTest.Pacing).report())
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Shared = ReplicatedStorage.Shared
local Map1 = require(Shared.Config.Map1) :: any
local Economy = require(Shared.Economy) :: any
local Extras = require(Shared.Config.Extras) :: any
local Finds = require(Shared.Config.Finds) :: any
local Story = require(Shared.Config.Story) :: any
local RunState = require(ServerScriptService.Round.RunState) :: any
local Progress = require(ServerScriptService.Round.Progress) :: any
local PlayerData = require(ServerScriptService.Round.PlayerData) :: any

-- skill: how much longer than a perfect player one carpet takes; stars: money factor of the usual stars;
-- luck: share of the express orders that are clean in time; combo: usual level while cleaning
export type Profile = { name: string, skill: number, stars: number, luck: number, combo: number }
export type Result = {
	minutes: number,
	news: { { at: number, text: string } }, -- seconds; everything big enough for a banner
	gap: number, gapAt: number, -- longest time without news and when it began, in minutes
	carpets: number, -- cleaned by hand
	hand: number, -- share of the money that was earned by hand
	half: number, -- minutes until half of the mountain is gone
}

local Pacing = {}

Pacing.profiles = {
	pro = { name = "Profi", skill = 1, stars = 2, luck = 0.9, combo = 4.4 },
	normal = { name = "Normal", skill = 1.45, stars = 1.6, luck = 0.65, combo = 3 },
	slow = { name = "Langsam", skill = 2.1, stars = 1.2, luck = 0.4, combo = 1.8 },
} :: { [string]: Profile }

function Pacing.play(profile: Profile, seed: number, map: any?): Result
	map = map or Map1
	local random = Random.new(seed)
	local clock = 0
	local run = RunState.new(map, function() return clock end)
	run:addPlayer(1)
	local data = PlayerData.template()
	local news: { { at: number, text: string } } = {}
	local function tell(text: string) table.insert(news, { at = clock, text = text }) end

	local goldenEnds, nextGolden = 0, 0
	local function boosts()
		Progress.applyBoosts(data, run, { friends = 0, doublePass = false, goldSet = false, golden = goldenEnds > 0, designs = math.min(data.counters.sold or 0, 40), now = 0 })
	end
	-- One batch: walking and carrying, then every carpet with what its four devices reach (a carpet has 12288 cells; the
	-- hand moves about 130 cells a second)
	local function loopSeconds(): number
		local now = run:snapshot()
		local reach, bonus = now.reach, Extras.comboMult(profile.combo)
		local speed = (1 + Progress.gemBonus(data, "speed")) * Economy.bonus(map, run.levels, "you", "walk")
		local clean = 2.6 + (3 * (10 / reach.hose) ^ 0.5
			+ 12288 * 1.35 / (1.8 * reach.shampoo) / 130
			+ 12288 * 1.4 / (1.7 * reach.brush) / 130
			+ 12288 * 2 / (2 * reach.squeegee) / 150) / bonus
		return (6 + 14 / speed + now.capacity * clean) * profile.skill
	end
	-- what the money is worth: the chain counts a little for its stronger half, or nobody would ever extend it
	local function income(): number
		local now = run:snapshot()
		local spare = math.max(now.carried, now.cleaned) - now.carpetsPerSecond
		local perCarpet = if now.carpetsPerSecond > 0 then now.moneyPerSecond / now.carpetsPerSecond else 4
		return now.moneyPerSecond + math.min(spare, now.carpetsPerSecond) * perCarpet * 0.15 + run:handReward() * now.capacity * profile.stars * Extras.comboMult(profile.combo) / loopSeconds()
	end
	local hand, machines = 0, 0
	local function earn(money: number, carpets: number)
		run:grant(money, carpets)
		hand += money
	end

	-- one purchase: a new tool or machine first, then the best value for money, but never what the quest is saving for
	local function shop(): boolean
		local tool = map.tools[run.toolIndex + 1]
		if tool and run:buyTool(tool.id) then
			tell("Werkzeug " .. tool.id)
			return true
		end
		local quest = Story.quests[data.quest]
		local limit, asked = math.huge, if quest then string.match(quest.metric, "^helper:(.+)$") else nil
		if quest and quest.metric == "tool" and run.toolIndex < quest.target then limit = map.tools[quest.target].price * 0.25 end
		for _, def in map.helpers do
			local count = run.helpers[def.id].count
			if (count == 0 or def.id == asked and count < quest.target) and run:buyHelper(def.id) then
				if count == 0 then tell("Maschine " .. def.id) end
				return true
			end
			if def.id == asked and count < quest.target then limit = Economy.helperPrice(def, count) * 0.25 end
		end
		local before = income()
		local best, bestValue = nil :: (() -> ())?, 0
		local function try(price: number, levels: any, id: string, buy: () -> ())
			if run.money < price or price > limit then return end
			levels[id] += 1
			local value = (income() - before) / price
			levels[id] -= 1
			if value > bestValue then best, bestValue = buy, value end
		end
		for target, list in map.upgrades do
			local owned = run.helpers[target]
			if owned and owned.count == 0 then continue end
			for _, def in list do
				local level = run.levels[target][def.id]
				if level >= def.maxLevel then continue end
				local function buy() if run:buyUpgrade(target, def.id) then Progress.count(data, "upgrades") end end
				if quest and quest.metric == "carry" and def.effect == "carry" and run.money >= Economy.upgradePrice(def, level) then
					buy()
					return true
				end
				try(Economy.upgradePrice(def, level), run.levels[target], def.id, buy)
			end
		end
		for _, def in map.helpers do
			local owned = run.helpers[def.id]
			if owned.count > 0 and owned.count < def.maxCount then try(Economy.helperPrice(def, owned.count), owned, "count", function() run:buyHelper(def.id) end) end
		end
		if best then best() end
		return best ~= nil
	end

	local nextSale = loopSeconds() + 15 * profile.skill -- the first carpet is the tutorial
	local milestone, half, nextShop = 0, 0, nextSale
	while not run:isFinished() and clock < 4 * 3600 do
		clock += 1
		machines += run:snapshot().moneyPerSecond
		run:tick(1)
		if run:isLast() then -- Grandma's carpet: walk, clean, done
			clock += loopSeconds()
			run:finish()
		end
		if half == 0 and run.carpets >= map.goal / 2 then half = clock / 60 end

		if goldenEnds > 0 and clock >= goldenEnds then
			goldenEnds, nextGolden = 0, clock + Extras.golden.gap
			boosts()
		elseif goldenEnds == 0 and data.quest >= Story.eventsFrom then
			if nextGolden == 0 then nextGolden = clock + Extras.golden.first end
			if clock >= nextGolden then
				goldenEnds = clock + Extras.golden.seconds
				tell("Goldene Minute")
				boosts()
			end
		end

		if clock >= nextSale then
			local money, carpets = run:handReward()
			local batch, total = run:capacity(), 0
			for i = 1, batch do
				local rarity = Progress.rarity(data, random:NextNumber(), i > 1)
				local rare = Extras.rarities[rarity]
				local pay = money * profile.stars * (if rare then rare.mult else 1)
				if Progress.isExpress(data, random:NextNumber(), i > 1) and random:NextNumber() < profile.luck then
					pay *= Extras.express.mult
					Progress.count(data, "express")
					tell("Eilauftrag")
				end
				pay *= Extras.comboMult(profile.combo)
				local find = Progress.findFor(data, random:NextNumber(), random:NextNumber(), i > 1)
				if find then
					pay += math.max(Finds.minMoney, money * Finds.share)
					if Progress.found(data, find) > 0 then tell("Fund") end
				end
				Progress.count(data, "sold")
				if profile.stars >= 1.6 or random:NextNumber() < 0.4 then Progress.count(data, "stars3") end
				if rare then
					tell("selten " .. rarity)
					Progress.count(data, "gold")
					data.gems += rare.gems
				end
				if data.counters.sold <= 40 then data.gems += Extras.designGems end
				total += pay * run.goldenMult
			end
			if data.counters.sold == batch then total = math.max(total, Economy.upgradePrice(map.upgrades.tool[1], 0)) end
			earn(total, carpets * batch)
			nextSale = clock + loopSeconds()
			for _, def in Extras.gemUpgrades do
				if data.quest >= Story.unlocks.gem then Progress.buyGemUpgrade(data, def.id) end
			end
			boosts()
		end

		if clock >= nextShop then
			nextShop = clock + 10 * profile.skill
			for _ = 1, 3 do
				if not shop() then break end
				nextSale += 1.5
			end
		end

		local step = math.floor(run.carpets / Extras.milestone.carpets)
		if step > milestone then
			milestone = step
			tell(`{step * 100}.000 Teppiche`)
			run:grant(run:snapshot().moneyPerSecond * Extras.milestone.seconds, 0)
			data.gems += Extras.milestone.gems
		end
		local done = Progress.advance(data, run)
		if done then tell("Aufgabe " .. Story.quests[done].id) end
	end

	local gap, gapAt, last = 0, 0, 0
	for _, item in news do
		if item.at - last > gap then gap, gapAt = item.at - last, last end
		last = item.at
	end
	return { minutes = clock / 60, news = news, gap = gap / 60, gapAt = gapAt / 60, carpets = data.counters.sold, hand = hand / (hand + machines), half = half }
end

-- several runs of one kind of player, sorted by length: the middle one is the typical one
function Pacing.runs(profile: Profile, count: number, map: any?): { Result }
	local list = {}
	for seed = 1, count do list[seed] = Pacing.play(profile, seed, map) end
	table.sort(list, function(a, b) return a.minutes < b.minutes end)
	return list
end

function Pacing.report(map: any?, count: number?): string
	local lines = {}
	for _, key in { "pro", "normal", "slow" } do
		local runs = Pacing.runs(Pacing.profiles[key], count or 9, map)
		local worst = 0
		for _, r in runs do worst = math.max(worst, r.gap) end
		local r = runs[math.ceil(#runs / 2)]
		table.insert(lines, string.format("== %s: %.0f min (%.0f-%.0f), longest gap %.1f (worst %.1f), news every %.1f min, %d carpets by hand, %.0f %% of the money by hand, half gone after %.0f min",
			Pacing.profiles[key].name, r.minutes, runs[1].minutes, runs[#runs].minutes, r.gap, worst, r.minutes / #r.news, r.carpets, r.hand * 100, r.half))
		if key == "normal" then
			for _, item in r.news do table.insert(lines, string.format("%5.1f  %s", item.at / 60, item.text)) end
		end
		task.wait()
	end
	return table.concat(lines, "\n")
end

return Pacing
