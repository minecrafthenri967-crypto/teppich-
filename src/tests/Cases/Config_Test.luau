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
		t.expect.deepEqual(ids, { "toothbrush", "sponge", "premiumSponge", "brush", "carpetCleaner" })
		t.expect.equal(Map1.helpers[1].id, "vacuumRobot")
	end)

	t.test("tools strictly increase in price and brushRadius, toothbrush is free", function()
		t.expect.equal(Map1.tools[1].price, 0)
		for i = 2, #Map1.tools do
			t.expect.truthy(Map1.tools[i].price > Map1.tools[i - 1].price)
			t.expect.truthy(Map1.tools[i].brushRadius > Map1.tools[i - 1].brushRadius)
		end
	end)

	t.test("every tool and helper id has a Texts entry", function()
		for _, tool in Map1.tools do
			t.expect.truthy(Texts["tool_" .. tool.id])
		end
		for _, helper in Map1.helpers do
			t.expect.truthy(Texts["helper_" .. helper.id])
		end
	end)

	t.test("all upgrade defs are valid", function()
		local count = 0
		for _, group in { Map1.toolUpgrades, Map1.helperUpgrades } do
			for _, def in group do
				count += 1
				t.expect.truthy(def.basePrice > 0)
				t.expect.truthy(def.growth > 1)
				t.expect.truthy(def.maxLevel >= 1)
				t.expect.truthy(def.step > 0)
			end
		end
		t.expect.equal(count, 6)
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
