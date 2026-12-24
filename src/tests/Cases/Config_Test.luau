--!strict
-- Config: sanity rules for Global and Map1 that all later tasks rely on.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

return function(t: any)
	local Shared = ReplicatedStorage.Shared
	local Global = require(Shared.Config.Global) :: any
	local Map1 = require(Shared.Config.Map1) :: any
	local Texts = require(Shared.Texts) :: any

	t.test("Map1 has the planned ids and goal", function()
		t.expect.equal(Map1.id, "Map1")
		t.expect.equal(Map1.goal, 1_000_000)
		local ids = {}
		for _, tool in Map1.tools do
			table.insert(ids, tool.id)
		end
		t.expect.deepEqual(ids, { "handBrush", "deckBrush", "powerBrush", "polisher", "rideOn" })
		local machines = {}
		for _, helper in Map1.helpers do table.insert(machines, helper.id) end
		t.expect.deepEqual(machines, { "vacuumRobot", "worker", "washer", "drone", "forklift", "crane" })
	end)

	t.test("tools strictly increase in price, brushRadius and pace, the first one is free", function()
		t.expect.equal(Map1.tools[1].price, 0)
		t.expect.equal(Map1.tools[1].pace, 1)
		for i = 2, #Map1.tools do
			t.expect.truthy(Map1.tools[i].price > Map1.tools[i - 1].price)
			t.expect.truthy(Map1.tools[i].brushRadius > Map1.tools[i - 1].brushRadius)
			t.expect.truthy(Map1.tools[i].pace > Map1.tools[i - 1].pace)
		end
	end)

	t.test("finds: unique ids, names and lines that fit on the screen", function()
		local Finds = require(Shared.Config.Finds) :: any
		local seen = {}
		for _, find in Finds.list do
			t.expect.falsy(seen[find.id])
			seen[find.id] = true
			t.expect.truthy(utf8.len(find.name) <= 20 and utf8.len(find.text) <= 60)
		end
	end)

	t.test("every sound has an asset", function()
		for _, id in Global.sounds do t.expect.truthy(string.match(id, "^rbxassetid://%d+$")) end
	end)

	t.test("every tool and helper id has a Texts entry", function()
		for _, tool in Map1.tools do
			t.expect.truthy(Texts["tool_" .. tool.id])
		end
		for _, helper in Map1.helpers do
			t.expect.truthy(Texts["helper_" .. helper.id])
		end
	end)

	t.test("all upgrades are valid, have their own id and a text that fits", function()
		for _, list in Map1.upgrades do
			local seen = {}
			for _, def in list do
				t.expect.falsy(seen[def.id])
				seen[def.id] = true
				t.expect.truthy(def.basePrice > 0 and def.growth > 1 and def.maxLevel >= 1 and def.step > 0)
				t.expect.truthy(utf8.len(def.name) <= 20 and utf8.len(string.format(def.text, 100)) <= 40)
			end
		end
	end)

	t.test("every quest points at something that exists", function()
		local Story = require(Shared.Config.Story) :: any
		local counters = { sold = true, gold = true, stars3 = true, upgrades = true, carpets = true, finds = true, express = true, carry = true }
		for index, quest in Story.quests do
			t.expect.truthy(quest.target > 0)
			t.expect.equal(#quest.lines > 0, index > 1) -- the film tells the first quest
			local helper = string.match(quest.metric, "^helper:(.+)$")
			if helper then
				t.expect.truthy(Texts["helper_" .. helper])
			elseif quest.metric == "tool" then
				t.expect.truthy(Map1.tools[quest.target])
			else
				t.expect.truthy(counters[quest.metric])
			end
		end
		t.expect.equal(Story.quests[#Story.quests].target, Map1.goal)
	end)

	t.test("the combo starts at x1 and ends at its highest level, whatever a client claims", function()
		local Extras = require(Shared.Config.Extras) :: any
		t.expect.near(Extras.comboMult(1), 1)
		t.expect.near(Extras.comboMult(3), 1.3)
		t.expect.near(Extras.comboMult(99), 1.6)
		t.expect.near(Extras.comboMult(-5), 1)
	end)

	t.test("every helper price grows with each purchase", function()
		for _, helper in Map1.helpers do
			t.expect.truthy(helper.priceGrowth > 1)
		end
	end)

	t.test("carpet steps, stars and money multipliers are consistent", function()
		local ids = {}
		for i, step in Global.steps do
			ids[i] = step.id
			t.expect.truthy(Texts["wipe_" .. step.id])
			t.expect.truthy(i == #Global.steps or (step.doneAt > 0 and step.doneAt <= 1))
		end
		t.expect.deepEqual(ids, { "hose", "shampoo", "brush", "squeegee" })
		t.expect.equal(Global.steps[#Global.steps].metric, "clean")
		for i = 2, #Global.starThresholds do
			t.expect.truthy(Global.starThresholds[i] > Global.starThresholds[i - 1])
		end
		t.expect.equal(#Global.starMoneyMult, 3)
	end)

	t.test("groupSpeed has 4 entries starting at 1", function()
		t.expect.equal(#Global.groupSpeed, 4)
		t.expect.equal(Global.groupSpeed[1], 1)
	end)
end
