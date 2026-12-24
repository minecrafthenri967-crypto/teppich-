--!strict
-- RunState: server-authoritative run state with an injected fake clock (Review Focus 1, 2, 4).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

return function(t: any)
	local Shared = ReplicatedStorage.Shared
	local Economy = require(Shared.Economy) :: any
	local Map1 = require(Shared.Config.Map1) :: any
	local Global = require(Shared.Config.Global) :: any
	local RunState = require(ServerScriptService.Round.RunState) :: any

	local handBrush = Map1.tools[1]
	local robot = Map1.helpers[1]
	local minWipe = Economy.minWipeSeconds(1)
	local reward = handBrush.payout * handBrush.amount -- one carpet, 1 star, no upgrades

	-- returns a fresh run with one player (key 1) whose dirty carpet is placed at time 0, and a controllable clock
	local function newRun()
		local clock = { time = 0 }
		local state = RunState.new(Map1, function()
			return clock.time
		end)
		state:addPlayer(1)
		state:pickUpCarpet(1)
		state:placeCarpet(1)
		return state, clock
	end

	local function setMoney(state: any, money: number)
		state.money = money
	end

	local function cleanAndSell(state: any, key: number, stars: any): (boolean, number, number)
		if not state:prepareCarpetSale(key, stars) then return false, 0, 0 end
		return state:sellCarpet(key)
	end

	t.test("only the stand sale pays and releases a clean carpet exactly once", function()
		local state, clock = newRun()
		clock.time = minWipe
		t.expect.falsy((state:sellCarpet(1)))
		t.expect.truthy(state:prepareCarpetSale(1, 3, 1.5))
		t.expect.equal(state:carpetState(1), "clean")
		t.expect.equal(state:snapshot().money, 0)
		t.expect.equal(state:snapshot().carpets, 0)
		t.expect.falsy(state:pickUpCarpet(1))
		t.expect.falsy(state:dropCarpet(1))
		t.expect.falsy(state:prepareCarpetSale(1, 3))
		local sold, money, carpets = state:sellCarpet(1, 5)
		t.expect.truthy(sold)
		local paid = math.max(5, reward * 2 * 1.5) -- 3 stars, first-sale minimum 5, combo x1.5
		t.expect.near(money, paid)
		t.expect.equal(carpets, handBrush.amount)
		t.expect.falsy((state:sellCarpet(1)))
		t.expect.near(state:snapshot().money, paid)
		t.expect.truthy(state:pickUpCarpet(1))
	end)

	t.test("new run starts with map start money, no carpets, handBrush", function()
		local state = newRun()
		local snap = state:snapshot()
		t.expect.equal(snap.money, Map1.startMoney)
		t.expect.equal(snap.carpets, 0)
		t.expect.equal(snap.toolId, "handBrush")
		t.expect.equal(snap.goal, Map1.goal)
		t.expect.falsy(snap.finished)
		t.expect.near(snap.minWipeSeconds, minWipe)
		t.expect.near(snap.reach.brush, Global.reach.brush)
		t.expect.equal(snap.capacity, 1)
	end)

	t.test("completeCarpet before minWipeSeconds is rejected and pays nothing", function()
		local state, clock = newRun()
		clock.time = minWipe * 0.9
		local ok, money, carpets = cleanAndSell(state, 1, 1)
		t.expect.falsy(ok)
		t.expect.equal(money, 0)
		t.expect.equal(carpets, 0)
		t.expect.equal(state:snapshot().money, 0)
	end)

	t.test("100 calls within one minWipeSeconds window pay at most once", function()
		local state, clock = newRun()
		clock.time = minWipe
		local accepted = 0
		for i = 1, 100 do
			clock.time = minWipe + (i - 1) * minWipe / 100 * 0.99
			if cleanAndSell(state, 1, 1) then
				accepted += 1
			end
		end
		t.expect.equal(accepted, 1)
		t.expect.near(state:snapshot().money, reward)
	end)

	t.test("completeCarpet after minWipeSeconds pays Economy.carpetReward", function()
		local state, clock = newRun()
		clock.time = minWipe
		local ok, money, carpets = cleanAndSell(state, 1, 1)
		local expMoney, expCarpets = reward, handBrush.amount
		t.expect.truthy(ok)
		t.expect.near(money, expMoney)
		t.expect.near(carpets, expCarpets)
		t.expect.near(state:snapshot().money, expMoney)
		t.expect.near(state:snapshot().carpets, expCarpets)
		-- the next carpet needs another full minWipeSeconds from its placement
		t.expect.truthy(state:pickUpCarpet(1))
		t.expect.truthy(state:placeCarpet(1))
		clock.time = minWipe * 1.5
		t.expect.falsy((cleanAndSell(state, 1, 1)))
		clock.time = minWipe * 2
		t.expect.truthy((cleanAndSell(state, 1, 1)))
	end)

	t.test("completeCarpet without a picked-up and placed carpet is rejected", function()
		local clock = { time = 0 }
		local state = RunState.new(Map1, function()
			return clock.time
		end)
		state:addPlayer(1)
		clock.time = minWipe * 10
		t.expect.falsy((cleanAndSell(state, 1, 1)))
		t.expect.truthy(state:pickUpCarpet(1))
		t.expect.falsy((cleanAndSell(state, 1, 1))) -- carried, not placed
		t.expect.equal(state:carpetState(1), "carrying")
		t.expect.equal(state:snapshot().money, Map1.startMoney)
	end)

	t.test("one carpet at a time: no pickup while carrying or while one is placed", function()
		local state = newRun()
		t.expect.equal(state:carpetState(1), "placed")
		t.expect.falsy(state:pickUpCarpet(1))
		t.expect.falsy(state:placeCarpet(1))
		local fresh = RunState.new(Map1, os.clock)
		fresh:addPlayer(1)
		t.expect.falsy(fresh:placeCarpet(1)) -- nothing carried
		t.expect.truthy(fresh:pickUpCarpet(1))
		t.expect.falsy(fresh:pickUpCarpet(1))
		t.expect.falsy(fresh:pickUpCarpet(2)) -- unknown player
	end)

	t.test("minWipeSeconds count from placement, not from pickup or join", function()
		local clock = { time = 0 }
		local state = RunState.new(Map1, function()
			return clock.time
		end)
		state:addPlayer(1)
		state:pickUpCarpet(1)
		clock.time = minWipe * 5 -- a long walk from the mountain
		state:placeCarpet(1)
		clock.time = minWipe * 5.9
		t.expect.falsy((cleanAndSell(state, 1, 1)))
		t.expect.equal(state:carpetState(1), "placed") -- a rejected attempt changes nothing
		clock.time = minWipe * 6
		t.expect.truthy((cleanAndSell(state, 1, 1)))
		t.expect.equal(state:carpetState(1), nil)
	end)

	t.test("dropping a carried carpet (death) frees the hands; a placed carpet stays", function()
		local state = newRun()
		t.expect.falsy(state:dropCarpet(1)) -- placed carpets are not dropped
		t.expect.equal(state:carpetState(1), "placed")
		local fresh = RunState.new(Map1, os.clock)
		fresh:addPlayer(1)
		fresh:pickUpCarpet(1)
		t.expect.truthy(fresh:dropCarpet(1))
		t.expect.equal(fresh:carpetState(1), nil)
		t.expect.truthy(fresh:pickUpCarpet(1))
	end)

	t.test("no pickup after the run is finished", function()
		local clock = { time = 0 }
		local state = RunState.new(Map1, function()
			return clock.time
		end)
		state:addPlayer(1)
		state.finishTime = 1
		t.expect.falsy(state:pickUpCarpet(1))
	end)

	t.test("3 stars pay exactly twice 1 star", function()
		local one, clockA = newRun()
		local three, clockB = newRun()
		clockA.time = minWipe
		clockB.time = minWipe
		local _, oneMoney, oneCarpets = cleanAndSell(one, 1, 1)
		local _, threeMoney, threeCarpets = cleanAndSell(three, 1, 3)
		t.expect.near(threeMoney, oneMoney * 2)
		t.expect.near(threeCarpets, oneCarpets)
	end)

	t.test("invalid stars are rejected and pay nothing", function()
		local cases = table.pack(0, 4, 2.5, 0 / 0, "3", nil, math.huge, -1) -- pack keeps the nil
		for i = 1, cases.n do
			local stars: any = cases[i]
			local state, clock = newRun()
			clock.time = minWipe * 10
			local ok, money, carpets = cleanAndSell(state, 1, stars)
			t.expect.falsy(ok)
			t.expect.equal(money, 0)
			t.expect.equal(carpets, 0)
			t.expect.equal(state:snapshot().money, 0)
		end
	end)

	t.test("stars do not bypass minWipeSeconds", function()
		local state, clock = newRun()
		clock.time = minWipe * 0.9
		t.expect.falsy((cleanAndSell(state, 1, 3)))
		t.expect.equal(state:snapshot().money, 0)
	end)

	t.test("completeCarpet for unknown or removed key is rejected", function()
		local state, clock = newRun()
		clock.time = minWipe * 10
		t.expect.falsy((cleanAndSell(state, 2, 1)))
		state:removePlayer(1)
		t.expect.falsy((cleanAndSell(state, 1, 1)))
		t.expect.equal(state:snapshot().money, 0)
	end)

	t.test("buyTool with too little money returns false and money is unchanged", function()
		local state = newRun()
		setMoney(state, Map1.tools[2].price - 1)
		t.expect.falsy(state:buyTool("deckBrush"))
		t.expect.equal(state:snapshot().money, Map1.tools[2].price - 1)
		t.expect.equal(state:snapshot().toolId, "handBrush")
	end)

	t.test("buyTool buys only the next tool and equips it", function()
		local state = newRun()
		setMoney(state, 1e9)
		t.expect.falsy(state:buyTool("carpetCleaner"))
		t.expect.falsy(state:buyTool("handBrush"))
		t.expect.equal(state:snapshot().money, 1e9)
		t.expect.truthy(state:buyTool("deckBrush"))
		local snap = state:snapshot()
		t.expect.equal(snap.toolId, "deckBrush")
		t.expect.equal(snap.money, 1e9 - Map1.tools[2].price)
		t.expect.near(snap.reach.hose, Global.hose.radius * Map1.tools[2].brushRadius / 8)
	end)

	t.test("unknown ids and stats return false without error", function()
		local state = newRun()
		setMoney(state, 1e9)
		t.expect.falsy(state:buyTool("doesNotExist"))
		t.expect.falsy(state:buyUpgrade("tool", "nonsense"))
		t.expect.falsy(state:buyUpgrade("nobody", "speed"))
		t.expect.falsy(state:buyUpgrade("tool", "speed"))
		t.expect.falsy(state:buyUpgrade("worker", "coffee")) -- nobody hired yet
		t.expect.falsy(state:buyHelper(""))
		t.expect.equal(state:snapshot().money, 1e9)
	end)

	t.test("buyUpgrade charges upgradePrice and stops at maxLevel", function()
		local state = newRun()
		setMoney(state, 1e12)
		local def = Map1.upgrades.tool[1]
		local spent = 0
		for level = 0, def.maxLevel - 1 do
			spent += Economy.upgradePrice(def, level)
			t.expect.truthy(state:buyUpgrade("tool", def.id))
		end
		t.expect.falsy(state:buyUpgrade("tool", def.id))
		local snap = state:snapshot()
		t.expect.equal(snap.levels.tool[def.id], def.maxLevel)
		t.expect.near(snap.money, 1e12 - spent)
		t.expect.near(snap.reach.hose, Global.hose.radius * (1 + def.step * def.maxLevel))
	end)

	t.test("buyUpgrade on a helper with 0 owned returns false", function()
		local state = newRun()
		setMoney(state, 1e9)
		t.expect.falsy(state:buyUpgrade("vacuumRobot", "speed"))
		t.expect.truthy(state:buyHelper("vacuumRobot"))
		t.expect.truthy(state:buyUpgrade("vacuumRobot", "speed"))
		t.expect.equal(state:snapshot().levels.vacuumRobot.speed, 1)
	end)

	t.test("buyHelper respects maxCount and growing price", function()
		local state = newRun()
		setMoney(state, 1e12)
		local spent = 0
		for owned = 0, robot.maxCount - 1 do
			spent += Economy.helperPrice(robot, owned)
			t.expect.truthy(state:buyHelper("vacuumRobot"))
		end
		t.expect.falsy(state:buyHelper("vacuumRobot"))
		t.expect.equal(state:snapshot().helpers.vacuumRobot.count, robot.maxCount)
		t.expect.near(state:snapshot().money, 1e12 - spent)
	end)

	t.test("double buy with money for one: second fails, money never negative", function()
		local state = newRun()
		setMoney(state, Map1.tools[2].price)
		t.expect.truthy(state:buyTool("deckBrush"))
		t.expect.falsy(state:buyTool("powerBrush"))
		setMoney(state, robot.price)
		t.expect.truthy(state:buyHelper("vacuumRobot"))
		t.expect.falsy(state:buyHelper("vacuumRobot"))
		t.expect.truthy(state:snapshot().money >= 0)
	end)

	t.test("tick with robots adds carpets and keeps fractions", function()
		local a = newRun()
		local b = newRun()
		for _, s in { a, b } do
			setMoney(s, 1e9)
			s:buyHelper("vacuumRobot")
			s:buyHelper("worker")
		end
		for _ = 1, 10 do
			a:tick(0.1)
		end
		b:tick(1.0)
		local sa, sb = a:snapshot(), b:snapshot()
		local cps = robot.rate
		t.expect.truthy(sa.carpets > 0)
		t.expect.near(sa.carpets, sb.carpets)
		t.expect.near(sa.carpets, cps)
		t.expect.near(sa.money, sb.money)
		t.expect.near(sa.carpetsPerSecond, cps)
	end)

	t.test("machines stand still until somebody brings carpets; a carrier alone earns nothing", function()
		local state = newRun()
		setMoney(state, 1e12)
		state:buyHelper("vacuumRobot")
		state:buyHelper("washer")
		t.expect.equal(state:snapshot().moneyPerSecond, 0)
		state:buyHelper("drone")
		local snap = state:snapshot()
		t.expect.truthy(snap.moneyPerSecond > 0)
		t.expect.near(snap.carpetsPerSecond, math.min(snap.carried, snap.cleaned))
		local fresh = newRun()
		setMoney(fresh, 1e12)
		fresh:buyHelper("drone")
		t.expect.equal(fresh:snapshot().moneyPerSecond, 0)
	end)

	t.test("a batch: only as many rolls as the player can carry, cleaned one after the other, sold together", function()
		local state, clock = RunState.new(Map1, os.clock), { time = 0 }
		state.now = function() return clock.time end
		state:addPlayer(1)
		local function rolls(n: number): any
			local items = {}
			for i = 1, n do items[i] = { mult = i, variant = i, payout = 0, credit = 0 } end
			return items
		end
		t.expect.falsy(state:pickUpCarpet(1, rolls(2)))
		t.expect.falsy(state:pickUpCarpet(1, {}))
		state.levels.you.load = 2
		t.expect.equal(state:capacity(), 3)
		t.expect.falsy(state:pickUpCarpet(1, rolls(4)))
		t.expect.truthy(state:pickUpCarpet(1, rolls(3)))
		t.expect.truthy(state:placeCarpet(1))
		for i = 1, 3 do
			t.expect.equal(state:current(1).variant, i)
			t.expect.falsy(state:prepareCarpetSale(1, 1)) -- every single one needs its time
			t.expect.falsy((state:sellCarpet(1)))
			clock.time += minWipe
			t.expect.truthy(state:prepareCarpetSale(1, 1))
			t.expect.equal(state:carpetState(1), if i < 3 then "placed" else "clean")
		end
		local ok, money, carpets, items = state:sellCarpet(1)
		t.expect.truthy(ok)
		t.expect.near(money, reward * (1 + 2 + 3))
		t.expect.equal(carpets, 3 * handBrush.amount)
		t.expect.equal(#items, 3)
		t.expect.equal(state:carpetState(1), nil)
	end)

	t.test("the washing machine takes one roll of the batch at a time", function()
		local state = RunState.new(Map1, os.clock)
		state:addPlayer(1)
		state.levels.you.load = 1
		state:pickUpCarpet(1, { { mult = 1, variant = 5, payout = 0, credit = 0 }, { mult = 1, variant = 6, payout = 0, credit = 0 } })
		t.expect.equal(state:takeCarried(1).variant, 6)
		t.expect.equal(state:carpetState(1), "carrying")
		t.expect.equal(state:takeCarried(1).variant, 5)
		t.expect.equal(state:carpetState(1), nil)
		t.expect.equal(state:takeCarried(1), nil)
	end)

	t.test("machines and sales stop one carpet before the goal; Grandma's carpet has to be cleaned by hand", function()
		local state, clock = newRun()
		setMoney(state, 1e12)
		for _ = 1, robot.maxCount do
			state:buyHelper("vacuumRobot")
		end
		state:buyHelper("worker")
		state.carpets = Map1.goal - 3
		t.expect.falsy(state:isLast())
		clock.time = 50
		state:tick(1e6)
		t.expect.truthy(state:isLast())
		t.expect.falsy(state:isFinished())
		local snap = state:snapshot()
		t.expect.equal(snap.carpets, Map1.goal - 1)
		t.expect.truthy(snap.last)
		t.expect.equal(snap.moneyPerSecond, 0) -- nothing left to bring
		t.expect.falsy(state:tick(100))
		-- the batch from before can still be sold, but it does not finish the run
		t.expect.truthy((cleanAndSell(state, 1, 1)))
		t.expect.equal(state:snapshot().carpets, Map1.goal - 1)
		t.expect.falsy(state:pickUpCarpet(1)) -- there are no ordinary carpets any more
		t.expect.truthy(state:pickUpCarpet(1, { { mult = 1, last = true, payout = 0, credit = 0 } }))
		t.expect.truthy(state:placeCarpet(1))
		t.expect.falsy(state:prepareCarpetSale(1, 1)) -- also this one takes its time
		clock.time = 500
		t.expect.truthy(state:prepareCarpetSale(1, 1))
		t.expect.truthy(state:isFinished())
		t.expect.equal(state:carpetState(1), nil)
		local after = state:snapshot()
		t.expect.equal(after.carpets, Map1.goal)
		t.expect.falsy(after.last)
		t.expect.falsy(state:buyHelper("washer"))
		clock.time = 900
		t.expect.near(state:snapshot().elapsed, 500) -- the time freezes at the finishing moment
	end)

	t.test("Grandma's carpet cannot be fetched before its time", function()
		local fresh = RunState.new(Map1, os.clock)
		fresh:addPlayer(1)
		t.expect.falsy(fresh:pickUpCarpet(1, { { mult = 1, last = true, payout = 0, credit = 0 } }))
	end)

	t.test("the golden minute counts at the counter, not at the carpet", function()
		local state, clock = newRun()
		clock.time = minWipe
		state:prepareCarpetSale(1, 1)
		state.goldenMult = 2
		local _, money = state:sellCarpet(1)
		t.expect.near(money, reward * 2)
	end)

	t.test("group brake: with 2 players one carpet pays 0.8x of solo", function()
		local solo, clockA = newRun()
		local duo, clockB = newRun()
		duo:addPlayer(2)
		clockA.time = minWipe
		clockB.time = minWipe
		local _, soloMoney, soloCarpets = cleanAndSell(solo, 1, 1)
		local _, duoMoney, duoCarpets = cleanAndSell(duo, 1, 1)
		t.expect.near(duoMoney, soloMoney * 0.8)
		t.expect.near(duoCarpets, soloCarpets * 0.8)
	end)
end
