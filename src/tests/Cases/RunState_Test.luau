--!strict
-- RunState: server-authoritative run state with an injected fake clock (Review Focus 1, 2, 4).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

return function(t: any)
	local Shared = ReplicatedStorage.Shared
	local Economy = require(Shared.Economy) :: any
	local Map1 = require(Shared.Config.Map1) :: any
	local RunState = require(ServerScriptService.Round.RunState) :: any

	local toothbrush = Map1.tools[1]
	local robot = Map1.helpers[1]
	local minWipe = Economy.minWipeSeconds(Economy.brushRadius(toothbrush, 0, Map1.toolUpgrades.width))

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

	t.test("new run starts with map start money, no carpets, toothbrush", function()
		local state = newRun()
		local snap = state:snapshot()
		t.expect.equal(snap.money, Map1.startMoney)
		t.expect.equal(snap.carpets, 0)
		t.expect.equal(snap.toolId, "toothbrush")
		t.expect.equal(snap.goal, Map1.goal)
		t.expect.falsy(snap.finished)
		t.expect.near(snap.minWipeSeconds, minWipe)
		t.expect.near(snap.brushRadius, toothbrush.brushRadius)
	end)

	t.test("completeCarpet before minWipeSeconds is rejected and pays nothing", function()
		local state, clock = newRun()
		clock.time = minWipe * 0.9
		local ok, money, carpets = state:completeCarpet(1, 1)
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
			if state:completeCarpet(1, 1) then
				accepted += 1
			end
		end
		local reward = Economy.carpetReward(toothbrush, { payout = 0, amount = 0 }, Map1, 1)
		t.expect.equal(accepted, 1)
		t.expect.near(state:snapshot().money, reward)
	end)

	t.test("completeCarpet after minWipeSeconds pays Economy.carpetReward", function()
		local state, clock = newRun()
		clock.time = minWipe
		local ok, money, carpets = state:completeCarpet(1, 1)
		local expMoney, expCarpets = Economy.carpetReward(toothbrush, { payout = 0, amount = 0 }, Map1, 1)
		t.expect.truthy(ok)
		t.expect.near(money, expMoney)
		t.expect.near(carpets, expCarpets)
		t.expect.near(state:snapshot().money, expMoney)
		t.expect.near(state:snapshot().carpets, expCarpets)
		-- the next carpet needs another full minWipeSeconds from its placement
		t.expect.truthy(state:pickUpCarpet(1))
		t.expect.truthy(state:placeCarpet(1))
		clock.time = minWipe * 1.5
		t.expect.falsy((state:completeCarpet(1, 1)))
		t.expect.truthy(state:pickUpCarpet(1))
		t.expect.truthy(state:placeCarpet(1))
		clock.time = minWipe * 2.5
		t.expect.truthy((state:completeCarpet(1, 1)))
	end)

	t.test("completeCarpet without a picked-up and placed carpet is rejected", function()
		local clock = { time = 0 }
		local state = RunState.new(Map1, function()
			return clock.time
		end)
		state:addPlayer(1)
		clock.time = minWipe * 10
		t.expect.falsy((state:completeCarpet(1, 1)))
		t.expect.truthy(state:pickUpCarpet(1))
		t.expect.falsy((state:completeCarpet(1, 1))) -- carried, not placed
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
		t.expect.falsy((state:completeCarpet(1, 1)))
		t.expect.equal(state:carpetState(1), nil) -- a rejected attempt uses the carpet up
		state:pickUpCarpet(1)
		state:placeCarpet(1)
		clock.time = minWipe * 6.9 + 1e-6
		t.expect.truthy((state:completeCarpet(1, 1)))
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
		local _, oneMoney, oneCarpets = one:completeCarpet(1, 1)
		local _, threeMoney, threeCarpets = three:completeCarpet(1, 3)
		t.expect.near(threeMoney, oneMoney * 2)
		t.expect.near(threeCarpets, oneCarpets)
	end)

	t.test("invalid stars are rejected and pay nothing", function()
		local cases = table.pack(0, 4, 2.5, 0 / 0, "3", nil, math.huge, -1) -- pack keeps the nil
		for i = 1, cases.n do
			local stars: any = cases[i]
			local state, clock = newRun()
			clock.time = minWipe * 10
			local ok, money, carpets = state:completeCarpet(1, stars)
			t.expect.falsy(ok)
			t.expect.equal(money, 0)
			t.expect.equal(carpets, 0)
			t.expect.equal(state:snapshot().money, 0)
		end
	end)

	t.test("stars do not bypass minWipeSeconds", function()
		local state, clock = newRun()
		clock.time = minWipe * 0.9
		t.expect.falsy((state:completeCarpet(1, 3)))
		t.expect.equal(state:snapshot().money, 0)
	end)

	t.test("completeCarpet for unknown or removed key is rejected", function()
		local state, clock = newRun()
		clock.time = minWipe * 10
		t.expect.falsy((state:completeCarpet(2, 1)))
		state:removePlayer(1)
		t.expect.falsy((state:completeCarpet(1, 1)))
		t.expect.equal(state:snapshot().money, 0)
	end)

	t.test("buyTool with too little money returns false and money is unchanged", function()
		local state = newRun()
		setMoney(state, Map1.tools[2].price - 1)
		t.expect.falsy(state:buyTool("sponge"))
		t.expect.equal(state:snapshot().money, Map1.tools[2].price - 1)
		t.expect.equal(state:snapshot().toolId, "toothbrush")
	end)

	t.test("buyTool buys only the next tool and equips it", function()
		local state = newRun()
		setMoney(state, 1e9)
		t.expect.falsy(state:buyTool("carpetCleaner"))
		t.expect.falsy(state:buyTool("toothbrush"))
		t.expect.equal(state:snapshot().money, 1e9)
		t.expect.truthy(state:buyTool("sponge"))
		local snap = state:snapshot()
		t.expect.equal(snap.toolId, "sponge")
		t.expect.equal(snap.money, 1e9 - Map1.tools[2].price)
		t.expect.near(snap.brushRadius, Map1.tools[2].brushRadius)
	end)

	t.test("unknown ids and stats return false without error", function()
		local state = newRun()
		setMoney(state, 1e9)
		t.expect.falsy(state:buyTool("doesNotExist"))
		t.expect.falsy(state:buyUpgrade("tool", "nonsense"))
		t.expect.falsy(state:buyUpgrade("nobody", "speed"))
		t.expect.falsy(state:buyUpgrade("tool", "speed"))
		t.expect.falsy(state:buyHelper(""))
		t.expect.equal(state:snapshot().money, 1e9)
	end)

	t.test("buyUpgrade charges upgradePrice and stops at maxLevel", function()
		local state = newRun()
		setMoney(state, 1e12)
		local def = Map1.toolUpgrades.width
		local spent = 0
		for level = 0, def.maxLevel - 1 do
			spent += Economy.upgradePrice(def, level)
			t.expect.truthy(state:buyUpgrade("tool", "width"))
		end
		t.expect.falsy(state:buyUpgrade("tool", "width"))
		local snap = state:snapshot()
		t.expect.equal(snap.toolLevels.width, def.maxLevel)
		t.expect.near(snap.money, 1e12 - spent)
		t.expect.near(snap.brushRadius, Economy.brushRadius(toothbrush, def.maxLevel, def))
	end)

	t.test("buyUpgrade on a helper with 0 owned returns false", function()
		local state = newRun()
		setMoney(state, 1e9)
		t.expect.falsy(state:buyUpgrade("vacuumRobot", "speed"))
		t.expect.truthy(state:buyHelper("vacuumRobot"))
		t.expect.truthy(state:buyUpgrade("vacuumRobot", "speed"))
		t.expect.equal(state:snapshot().helpers.vacuumRobot.speed, 1)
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
		t.expect.truthy(state:buyTool("sponge"))
		t.expect.falsy(state:buyTool("premiumSponge"))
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
		end
		for _ = 1, 10 do
			a:tick(0.1)
		end
		b:tick(1.0)
		local sa, sb = a:snapshot(), b:snapshot()
		local _, cps = Economy.helperRates(robot, sa.helpers.vacuumRobot, Map1, 1)
		t.expect.truthy(sa.carpets > 0)
		t.expect.near(sa.carpets, sb.carpets)
		t.expect.near(sa.carpets, cps)
		t.expect.near(sa.money, sb.money)
		t.expect.near(sa.carpetsPerSecond, cps)
	end)

	t.test("goal overshoot clamps carpets to goal and freezes the run", function()
		local state, clock = newRun()
		setMoney(state, 1e12)
		for _ = 1, robot.maxCount do
			state:buyHelper("vacuumRobot")
		end
		state.carpets = Map1.goal - 3
		clock.time = 50
		state:tick(100)
		t.expect.truthy(state:isFinished())
		local snap = state:snapshot()
		t.expect.equal(snap.carpets, Map1.goal)
		t.expect.truthy(snap.finished)
		clock.time = 1000
		state:tick(100)
		t.expect.falsy((state:completeCarpet(1, 1)))
		t.expect.falsy(state:buyHelper("vacuumRobot"))
		local after = state:snapshot()
		t.expect.equal(after.carpets, Map1.goal)
		t.expect.equal(after.money, snap.money)
	end)

	t.test("elapsed freezes at the finishing moment", function()
		local state, clock = newRun()
		clock.time = 12
		t.expect.near(state:snapshot().elapsed, 12)
		state.carpets = Map1.goal - 0.5
		clock.time = minWipe + 20
		t.expect.truthy((state:completeCarpet(1, 1)))
		t.expect.truthy(state:isFinished())
		clock.time = minWipe + 500
		t.expect.near(state:snapshot().elapsed, minWipe + 20)
	end)

	t.test("group brake: with 2 players one carpet pays 0.8x of solo", function()
		local solo, clockA = newRun()
		local duo, clockB = newRun()
		duo:addPlayer(2)
		clockA.time = minWipe
		clockB.time = minWipe
		local _, soloMoney, soloCarpets = solo:completeCarpet(1, 1)
		local _, duoMoney, duoCarpets = duo:completeCarpet(1, 1)
		t.expect.near(duoMoney, soloMoney * 0.8)
		t.expect.near(duoCarpets, soloCarpets * 0.8)
	end)
end
