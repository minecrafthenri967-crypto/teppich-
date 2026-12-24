--!strict
-- Progress + PlayerData: quests, missions, gems, boosts, and a profile that is never lost or overwritten.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

return function(t: any)
	local Shared = ReplicatedStorage.Shared
	local Map1 = require(Shared.Config.Map1) :: any
	local Story = require(Shared.Config.Story) :: any
	local Extras = require(Shared.Config.Extras) :: any
	-- a clone of the module folder: the fake store must never reach the running game's PlayerData
	local folder = Instance.new("Folder")
	for _, name in { "RunState", "PlayerData", "Progress" } do
		(ServerScriptService.Round:FindFirstChild(name) :: ModuleScript):Clone().Parent = folder
	end
	local RunState = require(folder:FindFirstChild("RunState") :: ModuleScript) :: any
	local PlayerData = require(folder:FindFirstChild("PlayerData") :: ModuleScript) :: any
	local Progress = require(folder:FindFirstChild("Progress") :: ModuleScript) :: any

	local function fresh()
		local run = RunState.new(Map1, function() return 0 end)
		run:addPlayer(1)
		return PlayerData.template(), run
	end

	t.test("rarities: the rarest first, and only after the first quests", function()
		local data = fresh()
		t.expect.equal(Progress.rarity(data, 0), "normal")
		data.quest = 8
		t.expect.equal(Progress.rarity(data, 0), "neon")
		t.expect.equal(Progress.rarity(data, 0.005), "rainbow")
		t.expect.equal(Progress.rarity(data, 0.03), "gold")
		t.expect.equal(Progress.rarity(data, 0.5), "normal")
	end)

	t.test("a quest finishes once, pays once and starts the next with a fresh count", function()
		local data, run = fresh()
		t.expect.equal(Progress.advance(data, run), nil)
		Progress.count(data, "upgrades") -- too early: must not count for quest 2
		Progress.count(data, "sold")
		t.expect.equal(Progress.advance(data, run), 1)
		t.expect.equal(data.quest, 2)
		t.expect.equal(data.gems, Story.quests[1].gems)
		t.expect.equal(Progress.quest(data, run).value, 0)
		t.expect.equal(Progress.advance(data, run), nil)
		Progress.count(data, "upgrades")
		t.expect.equal(Progress.advance(data, run), 2)
		t.expect.equal(run.money, Story.quests[2].money)
	end)

	t.test("the whole story can be finished", function()
		local data, run = fresh()
		for index, quest in Story.quests do
			local helper = string.match(quest.metric, "^helper:(.+)$")
			if helper then run.helpers[helper].count = quest.target
			elseif quest.metric == "tool" then run.toolIndex = quest.target
			elseif quest.metric == "carpets" then run.carpets = quest.target
			elseif quest.metric == "carry" then run.levels.you.load = quest.target - 1
			else Progress.count(data, quest.metric, quest.target) end
			t.expect.equal(Progress.advance(data, run), index)
		end
		t.expect.equal(Progress.quest(data, run), nil)
		t.expect.equal(Progress.advance(data, run), nil)
	end)

	t.test("the save finds its quest again when the story was rearranged", function()
		local data = fresh()
		data.quest, data.questBase, data.counters.sold = 5, 77, 40
		Progress.keepQuest(data)
		Progress.restoreQuest(data)
		t.expect.equal(data.quest, 5) -- nothing moved: the count goes on
		t.expect.equal(data.questBase, 77)
		data.quest = 9 -- as if four quests had been taken out before it
		Progress.restoreQuest(data)
		t.expect.equal(data.quest, 5)
		data.quest = #Story.quests + 1
		Progress.keepQuest(data)
		data.quest = 3
		Progress.restoreQuest(data)
		t.expect.equal(data.quest, #Story.quests + 1)
		data.quest, data.questId = 500, "gone"
		Progress.restoreQuest(data)
		t.expect.equal(data.quest, #Story.quests + 1)
	end)

	t.test("missions: claim only when done, only once, new ones the next day", function()
		local data = fresh()
		Progress.rollMissions(data, 100)
		t.expect.falsy(Progress.claimMission(data, 1))
		local mission = Extras.missionsOfDay(100)[1]
		Progress.count(data, mission.metric, mission.target)
		t.expect.truthy(Progress.claimMission(data, 1))
		t.expect.equal(data.gems, mission.gems)
		t.expect.falsy(Progress.claimMission(data, 1))
		for _, bad in { 0, 4, 1.5, 0 / 0, "1" } :: { any } do t.expect.falsy(Progress.claimMission(data, bad)) end
		t.expect.falsy(Progress.rollMissions(data, 100))
		t.expect.truthy(Progress.rollMissions(data, 101))
		for _, state in Progress.missions(data) do
			t.expect.equal(state.value, 0)
			t.expect.falsy(state.claimed)
		end
	end)

	t.test("missions: no two of a day ask for the same", function()
		for day = 0, 5 do
			local seen = {}
			for _, mission in Extras.missionsOfDay(day) do
				t.expect.falsy(seen[mission.metric])
				seen[mission.metric] = true
			end
		end
	end)

	t.test("a quest never waits for luck: gold, finds and express orders come at once, but only one per batch", function()
		for index, quest in Story.quests do
			local data = fresh()
			data.quest = index
			data.counters.finds = 1
			if quest.metric == "gold" then t.expect.equal(Progress.rarity(data, 0.999), "gold") end
			t.expect.equal(Progress.rarity(data, 0.999, true), "normal")
			t.expect.falsy(Progress.isExpress(data, 0.999, true))
			t.expect.equal(Progress.findFor(data, 0.999, 0, true), nil)
			if quest.metric == "finds" then t.expect.truthy(Progress.findFor(data, 0.999, 0)) end
			t.expect.equal(Progress.isExpress(data, 0.999), quest.metric == "express")
		end
	end)

	t.test("finds: none in the first carpet, always until the first real tool, gems only for new ones", function()
		local data = fresh()
		t.expect.equal(Progress.findFor(data, 0, 0), nil)
		data.quest = 2
		local id = Progress.findFor(data, 0.99, 0) :: string
		t.expect.truthy(id)
		t.expect.truthy(Progress.found(data, id) > 0)
		t.expect.equal(Progress.found(data, id), 0)
		t.expect.truthy(Progress.findFor(data, 0.99, 0))
		data.quest = 4
		t.expect.equal(Progress.findFor(data, 0.99, 0), nil)
		t.expect.truthy(Progress.findFor(data, 0, 0.9999999))
	end)

	t.test("gem upgrades cost gems, stop at the maximum and change the run", function()
		local data, run = fresh()
		t.expect.falsy(Progress.buyGemUpgrade(data, "money"))
		data.gems = 1e6
		local def = Extras.gemUpgrades[1]
		for _ = 1, def.maxLevel do t.expect.truthy(Progress.buyGemUpgrade(data, def.id)) end
		t.expect.falsy(Progress.buyGemUpgrade(data, def.id))
		t.expect.falsy(Progress.buyGemUpgrade(data, "nonsense"))
		data.prestige = 1
		Progress.applyBoosts(data, run, { friends = 1, doublePass = false, goldSet = false, golden = true, designs = 10, now = 0 })
		t.expect.near(run.moneyMult, 2 * 1.5 * 1.1 * (1 + 10 * Extras.designMoney))
		t.expect.equal(run.goldenMult, Extras.golden.mult)
	end)

	t.test("a saved run comes back identical; broken values fall back", function()
		local _, run = fresh()
		run.money, run.carpets, run.toolIndex = 123.5, 4567, 3
		run.helpers.drone.count, run.levels.drone.speed, run.levels.tool.water = 2, 4, 5
		local copy = RunState.new(Map1, function() return 50 end, run:export())
		t.expect.deepEqual(copy:export(), run:export())
		local broken = RunState.new(Map1, os.clock, { money = 0 / 0, carpets = -5, toolIndex = 99, levels = { tool = "x", drone = { speed = 99, load = -1 } }, helpers = { drone = { count = 1e9 } } } :: any)
		t.expect.equal(broken.money, 0)
		t.expect.equal(broken.carpets, 0)
		t.expect.equal(broken.toolIndex, #Map1.tools)
		t.expect.equal(broken.helpers.drone.count, Map1.helpers[4].maxCount)
		t.expect.equal(broken.levels.drone.speed, Map1.upgrades.drone[1].maxLevel)
		t.expect.equal(broken.levels.drone.load, 0)
		t.expect.equal(broken.levels.tool.water, 0)
	end)

	t.test("away: the machines earn a small share, not at once, not without end", function()
		local data, run = fresh()
		run.helpers.vacuumRobot.count, run.helpers.worker.count = 2, 1
		local perSecond = run:snapshot().moneyPerSecond
		t.expect.truthy(perSecond > 0)
		local cfg = Extras.away
		t.expect.equal(Progress.awayMoney(data, run, 1e9), 0) -- never saved before
		data.seenAt = 1e9
		t.expect.equal(Progress.awayMoney(data, run, 1e9 + cfg.minSeconds - 1), 0)
		t.expect.equal(Progress.awayMoney(data, run, 1e9 - 50), 0) -- a clock that runs backwards
		t.expect.equal(Progress.awayMoney(data, run, 1e9 + 3600), math.floor(perSecond * 3600 * cfg.share))
		t.expect.equal(Progress.awayMoney(data, run, 1e9 + 1e7), math.floor(perSecond * cfg.maxSeconds * cfg.share))
		run.finishTime = 1
		t.expect.equal(Progress.awayMoney(data, run, 1e9 + 3600), 0)
	end)

	t.test("a rare carpet multiplies the payout", function()
		local clock = 0
		local run = RunState.new(Map1, function() return clock end)
		run:addPlayer(1)
		run:pickUpCarpet(1, { { mult = 5, payout = 0, credit = 0 } })
		run:placeCarpet(1)
		clock = 100
		run:prepareCarpetSale(1, 1)
		local _, money = run:sellCarpet(1)
		t.expect.near(money, Map1.tools[1].payout * Map1.tools[1].amount * 5)
	end)

	-- a data store in memory; fail = number of calls that error first
	local function fakeStore()
		local store = { values = {} :: { [string]: any }, fail = 0 }
		function store.UpdateAsync(self: any, key: string, change: (any) -> any)
			if self.fail > 0 then
				self.fail -= 1
				error("fake outage")
			end
			local new = change(self.values[key])
			if new ~= nil then self.values[key] = new end
			return self.values[key]
		end
		return store
	end

	t.test("profile: saved, released, loaded again; survives short outages", function()
		local store = fakeStore()
		PlayerData.retryDelay = 0
		PlayerData._setStore(store)
		store.fail = 2
		local data, stored = PlayerData.load(7)
		t.expect.truthy(stored)
		data.gems = 42
		store.fail = 2
		t.expect.truthy(PlayerData.save(7, true))
		t.expect.equal(store.values.User_7.lock, nil)
		t.expect.equal(PlayerData.load(7).gems, 42)
	end)

	t.test("profile: a late save of the old visit does not delete the new one", function()
		local store = fakeStore()
		PlayerData.retryDelay = 0
		PlayerData._setStore(store)
		local old = PlayerData.load(11)
		old.gems = 5
		store.fail = 2 -- the leaving save has to try again and yields
		task.spawn(PlayerData.save, 11, true)
		local new = PlayerData.load(11)
		t.expect.equal(new.gems, 5)
		new.gems = 9
		t.expect.truthy(PlayerData.save(11))
		t.expect.equal(store.values.User_11.data.gems, 9)
	end)

	t.test("profile: a total outage gives no data instead of an empty profile", function()
		local store = fakeStore()
		PlayerData.retryDelay = 0
		PlayerData._setStore(store)
		store.fail = 100
		t.expect.equal((PlayerData.load(8)), nil)
	end)

	t.test("profile: a server that lost the lock never overwrites the other one", function()
		local store = fakeStore()
		PlayerData.retryDelay = 0
		PlayerData._setStore(store)
		local data = PlayerData.load(9)
		store.values.User_9 = { lock = { server = "other", time = os.time() }, data = { gems = 500 } }
		data.gems = 1
		t.expect.falsy(PlayerData.save(9))
		t.expect.truthy(PlayerData.isLost(9))
		t.expect.equal(store.values.User_9.data.gems, 500)
	end)
end
