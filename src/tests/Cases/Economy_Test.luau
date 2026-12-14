--!strict
-- Economy: pure formulas plus the Map1 guardrails (§11: no dead phase at start or between tools).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

return function(t: any)
	local Shared = ReplicatedStorage.Shared
	local Economy = require(Shared.Economy) :: any
	local Map1 = require(Shared.Config.Map1) :: any
	local Global = require(Shared.Config.Global) :: any

	local up = Map1.toolUpgrades
	local hu = Map1.helperUpgrades

	-- money per second of hand wiping with a tool at all upgrade levels 0
	local function handIncome(tool: any): number
		local money = Economy.carpetReward(tool, { payout = 0, amount = 0 }, Map1, 1)
		return money / Economy.expectedCarpetSeconds(tool.brushRadius)
	end

	t.test("upgradePrice grows geometrically and floors", function()
		t.expect.equal(Economy.upgradePrice({ basePrice = 10, growth = 2, maxLevel = 5, step = 0.1 }, 3), 80)
		t.expect.equal(Economy.upgradePrice({ basePrice = 5, growth = 1.6, maxLevel = 5, step = 0.1 }, 1), 8)
	end)

	t.test("helperPrice grows with owned count", function()
		local def = { id = "x", price = 50, priceGrowth = 1.15, maxCount = 20, cycleSeconds = 10, payout = 2, amount = 1 }
		t.expect.equal(Economy.helperPrice(def, 0), 50)
		t.expect.equal(Economy.helperPrice(def, 2), 66) -- 50 * 1.3225
	end)

	t.test("groupMultiplier is groupSpeed[n] / n, clamped to 1-4", function()
		t.expect.near(Economy.groupMultiplier(1), 1)
		t.expect.near(Economy.groupMultiplier(2), 0.8)
		t.expect.near(Economy.groupMultiplier(4), 0.625)
		t.expect.near(Economy.groupMultiplier(0), 1)
		t.expect.near(Economy.groupMultiplier(9), 0.625)
	end)

	t.test("brushRadius scales with width level", function()
		local tool = Map1.tools[1]
		t.expect.near(Economy.brushRadius(tool, 0, up.width), tool.brushRadius)
		t.expect.near(Economy.brushRadius(tool, 2, up.width), tool.brushRadius * (1 + 2 * up.width.step))
	end)

	t.test("wider brush => strictly smaller minWipeSeconds", function()
		local tool = Map1.tools[1]
		local prev = math.huge
		for lvl = 0, up.width.maxLevel do
			local s = Economy.minWipeSeconds(Economy.brushRadius(tool, lvl, up.width))
			t.expect.truthy(s < prev)
			prev = s
		end
		t.expect.near(Economy.minWipeSeconds(3), Economy.expectedCarpetSeconds(3) * Global.minWipeFactor)
	end)

	t.test("starsFor uses starThresholds", function()
		t.expect.equal(Economy.starsFor(0.89), 0)
		t.expect.equal(Economy.starsFor(0.9), 1)
		t.expect.equal(Economy.starsFor(0.95), 2)
		t.expect.equal(Economy.starsFor(0.99), 3)
		t.expect.equal(Economy.starsFor(1), 3)
	end)

	t.test("starMultiplier is 1 / 1.5 / 2", function()
		t.expect.near(Economy.starMultiplier(1), 1)
		t.expect.near(Economy.starMultiplier(2), 1.5)
		t.expect.near(Economy.starMultiplier(3), 2)
	end)

	t.test("expectedCarpetSeconds matches the step sum", function()
		local r = 8
		local sum = Global.ritualSeconds
		for _, step in Global.steps do
			sum += step.doneAt * Global.gridSize ^ 2 / (2 * (step.radius or r) * Global.handCellsPerSecond)
		end
		t.expect.near(Economy.expectedCarpetSeconds(r), sum)
	end)

	t.test("wider scrub radius => strictly shorter carpet", function()
		t.expect.truthy(Economy.expectedCarpetSeconds(9) < Economy.expectedCarpetSeconds(8))
		t.expect.truthy(Economy.expectedCarpetSeconds(60) < Economy.expectedCarpetSeconds(30))
	end)

	t.test("guardrail: toothbrush carpet <= 10 s, carpetCleaner 4..6.5 s", function()
		local brush = Economy.expectedCarpetSeconds(Map1.tools[1].brushRadius)
		local cleaner = Economy.expectedCarpetSeconds(Map1.tools[#Map1.tools].brushRadius)
		if brush > 10 or cleaner < 4 or cleaner > 6.5 then
			error(`toothbrush {brush} s, carpetCleaner {cleaner} s`)
		end
	end)

	t.test("payout level raises money only, not carpets", function()
		local tool = Map1.tools[2]
		local m0, c0 = Economy.carpetReward(tool, { payout = 0, amount = 0 }, Map1, 1)
		local m1, c1 = Economy.carpetReward(tool, { payout = 3, amount = 0 }, Map1, 1)
		t.expect.equal(c1, c0)
		t.expect.near(m1, m0 * (1 + 3 * up.payout.step))
	end)

	t.test("amount level raises carpets and money proportionally", function()
		local tool = Map1.tools[2]
		local m0, c0 = Economy.carpetReward(tool, { payout = 0, amount = 0 }, Map1, 1)
		local m1, c1 = Economy.carpetReward(tool, { payout = 0, amount = 2 }, Map1, 1)
		t.expect.truthy(c1 > c0)
		t.expect.near(m1 / c1, m0 / c0)
	end)

	t.test("carpetReward floors carpets, at least 1, and applies moneyMult", function()
		local tool = { id = "x", price = 0, brushRadius = 1, payout = 4, amount = 0.2 }
		local money, carpets = Economy.carpetReward(tool, { payout = 0, amount = 0 }, Map1, 0.5)
		t.expect.equal(carpets, 1)
		t.expect.near(money, 2)
	end)

	t.test("helperRates: zero count gives zero, speed shortens the cycle", function()
		local def = Map1.helpers[1]
		local m, c = Economy.helperRates(def, { count = 0, speed = 5, payout = 5, amount = 5 }, Map1, 1)
		t.expect.equal(m, 0)
		t.expect.equal(c, 0)
		local m0, c0 = Economy.helperRates(def, { count = 3, speed = 0, payout = 0, amount = 0 }, Map1, 1)
		t.expect.near(c0, 3 * def.amount / def.cycleSeconds)
		t.expect.near(m0, c0 * def.payout)
		local m2, c2 = Economy.helperRates(def, { count = 3, speed = 2, payout = 0, amount = 0 }, Map1, 1)
		t.expect.near(c2, c0 * (1 + 2 * hu.speed.step))
		t.expect.near(m2, m0 * (1 + 2 * hu.speed.step))
		local m3 = Economy.helperRates(def, { count = 3, speed = 0, payout = 2, amount = 0 }, Map1, 2)
		t.expect.near(m3, m0 * (1 + 2 * hu.payout.step) * 2)
	end)

	t.test("guardrail: 30 s of toothbrush hand wiping buys the cheapest item", function()
		local cheapest = math.huge
		for _, tool in Map1.tools do
			if tool.price > 0 then
				cheapest = math.min(cheapest, tool.price)
			end
		end
		for _, helper in Map1.helpers do
			cheapest = math.min(cheapest, Economy.helperPrice(helper, 0))
		end
		for _, group in { up, hu } do
			for _, def in group do
				cheapest = math.min(cheapest, Economy.upgradePrice(def, 0))
			end
		end
		t.expect.truthy(30 * handIncome(Map1.tools[1]) >= cheapest)
	end)

	t.test("guardrail: every next tool is affordable within 15 min of the previous tool's income", function()
		for i = 2, #Map1.tools do
			local earned = 900 * handIncome(Map1.tools[i - 1])
			if earned < Map1.tools[i].price then
				error(`{Map1.tools[i].id} costs {Map1.tools[i].price}, 15 min earn only {earned}`)
			end
		end
	end)
end
