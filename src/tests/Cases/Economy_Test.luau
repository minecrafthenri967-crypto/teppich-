--!strict
-- Economy: pure formulas. The Map1 income guardrails return after the play-test (see expectedCarpetSeconds).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

return function(t: any)
	local Shared = ReplicatedStorage.Shared
	local Economy = require(Shared.Economy) :: any
	local Map1 = require(Shared.Config.Map1) :: any
	local Global = require(Shared.Config.Global) :: any

	-- all levels at zero, some of them raised: levels({ tool = { water = 2 } })
	local function levels(raised: any?): any
		local all = {}
		for target, list in Map1.upgrades do
			all[target] = {}
			for _, def in list do all[target][def.id] = raised and raised[target] and raised[target][def.id] or 0 end
		end
		return all
	end
	local function upgrade(target: string, id: string): any
		for _, def in Map1.upgrades[target] do
			if def.id == id then return def end
		end
		error(id)
	end
	local function owned(counts: any): any
		local all = {}
		for _, def in Map1.helpers do all[def.id] = { count = counts[def.id] or 0 } end
		return all
	end
	local function helper(id: string): any
		for _, def in Map1.helpers do
			if def.id == id then return def end
		end
		error(id)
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

	t.test("each upgrade of the set only changes its own device", function()
		local tool = Map1.tools[1]
		local plain = Economy.reach(Map1, tool, levels(), 1)
		for id, device in { water = "hose", soap = "shampoo", brush = "brush", wiper = "squeegee" } do
			local better = Economy.reach(Map1, tool, levels({ tool = { [id] = 3 } }), 1)
			for name, value in better do
				if name == device then t.expect.near(value, plain[name] * (1 + 3 * upgrade("tool", id).step))
				else t.expect.near(value, plain[name]) end
			end
		end
	end)

	t.test("soap, brush and squeegee grow, but stay small: not much more than half of the first play-test", function()
		local full: any = { tool = {} }
		for _, def in Map1.upgrades.tool do full.tool[def.id] = def.maxLevel end
		local start, last = Economy.reach(Map1, Map1.tools[1], levels(), 1), Economy.reach(Map1, Map1.tools[#Map1.tools], levels(full), 1.15)
		for name, before in { shampoo = 94, brush = 55, squeegee = 41 } do -- cells with everything bought, 2026-12-23
			t.expect.truthy(last[name] > start[name] * 1.3)
			t.expect.truthy(last[name] <= before / 1.6)
		end
	end)

	t.test("minWipeSeconds: shorter with a better set", function()
		t.expect.near(Economy.minWipeSeconds(1), Global.minWipeSeconds)
		t.expect.near(Economy.minWipeSeconds(2), Global.minWipeSeconds / 2)
	end)

	t.test("starsFor uses starThresholds", function()
		t.expect.equal(Economy.starsFor(0.94), 0)
		t.expect.equal(Economy.starsFor(0.95), 1)
		t.expect.equal(Economy.starsFor(0.975), 2)
		t.expect.equal(Economy.starsFor(0.99), 3)
		t.expect.equal(Economy.starsFor(1), 3)
	end)

	t.test("starMultiplier is 1 / 1.5 / 2", function()
		t.expect.near(Economy.starMultiplier(1), 1)
		t.expect.near(Economy.starMultiplier(2), 1.5)
		t.expect.near(Economy.starMultiplier(3), 2)
	end)

	t.test("dealing raises money only, the bigger load carpets and money", function()
		local tool = Map1.tools[2]
		local m0, c0 = Economy.carpetReward(tool, levels(), Map1, 1)
		local m1, c1 = Economy.carpetReward(tool, levels({ you = { deal = 3 } }), Map1, 1)
		t.expect.equal(c1, c0)
		t.expect.near(m1, m0 * (1 + 3 * upgrade("you", "deal").step))
		local m2, c2 = Economy.carpetReward(tool, levels({ tool = { amount = 2 } }), Map1, 1)
		t.expect.truthy(c2 > c0)
		t.expect.near(m2 / c2, m0 / c0)
	end)

	t.test("carpetReward floors carpets, at least 1, and applies moneyMult", function()
		local tool = { id = "x", price = 0, brushRadius = 1, payout = 4, amount = 0.2 }
		local money, carpets = Economy.carpetReward(tool, levels(), Map1, 0.5)
		t.expect.equal(carpets, 1)
		t.expect.near(money, 2)
	end)

	t.test("the chain: the weaker half sets the speed, only cleaning earns", function()
		local none = Economy.flow(Map1, owned({ vacuumRobot = 3 }), levels(), 1)
		t.expect.equal(none.carpets, 0) -- nobody brings anything
		t.expect.equal(none.money, 0)
		t.expect.equal(Economy.flow(Map1, owned({ worker = 6, drone = 6, forklift = 4, crane = 2 }), levels(), 1).money, 0)
		local robot, worker = helper("vacuumRobot"), helper("worker")
		local one = Economy.flow(Map1, owned({ vacuumRobot = 1, worker = 1 }), levels(), 1)
		t.expect.near(one.carpets, math.min(robot.rate, worker.rate))
		t.expect.near(one.money, one.carpets * robot.payout)
		local many = Economy.flow(Map1, owned({ vacuumRobot = 12, worker = 1 }), levels(), 1)
		t.expect.near(many.carpets, worker.rate) -- eleven more robots, but one worker
		t.expect.near(many.fed.vacuumRobot, worker.rate / (12 * robot.rate))
	end)

	t.test("the chain: the washer is supplied first, boosts speed up both halves", function()
		local both = Economy.flow(Map1, owned({ vacuumRobot = 4, washer = 1, worker = 6 }), levels(), 1)
		t.expect.truthy(both.fed.washer > 0)
		t.expect.equal(both.fed.vacuumRobot, 0)
		local fast = Economy.flow(Map1, owned({ vacuumRobot = 4, washer = 1, worker = 6 }), levels(), 2)
		t.expect.near(fast.carpets, both.carpets * 2)
	end)

	t.test("every machine has four or five upgrades, and no carrier has one that gives money", function()
		for _, def in Map1.helpers do
			local list = Map1.upgrades[def.id]
			t.expect.truthy(#list >= 4 and #list <= 5)
			for _, up in list do t.expect.truthy(up.effect == "rate" or up.effect == "money" and def.role == "clean") end
			t.expect.equal(def.payout > 0, def.role == "clean")
		end
	end)
end
