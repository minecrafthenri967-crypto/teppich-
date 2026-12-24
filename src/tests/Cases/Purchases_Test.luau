--!strict
-- Purchases: every product of the Robux shop really gives something, and exactly what the shop says.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

return function(t: any)
	local Extras = require(ReplicatedStorage.Shared.Config.Extras) :: any
	local PlayerData = require(ServerScriptService.Round.PlayerData) :: any
	local Purchases = require(ServerScriptService.Round.Purchases) :: any

	local function buy(key: string, income: number?): (any, { money: number, rains: number })
		local got = { money = 0, rains = 0 }
		local buyer = {
			data = PlayerData.template(),
			addMoney = function(amount) got.money += amount end,
			incomePerSecond = function() return income or 0 end,
			finished = function() return false end,
			rain = function() got.rains += 1 end,
			changed = function() end,
			save = function() return true end,
		}
		for _, product in Extras.products do
			if product.key == key then Purchases.grant(product, buyer) end
		end
		return buyer.data, got
	end

	t.test("starter pack: money, diamonds and the boost, worth more for whoever earns more, and only once", function()
		local data, got = buy("starter")
		t.expect.equal(got.money, 2500)
		t.expect.equal(data.gems, 100)
		t.expect.truthy(data.starter)
		t.expect.truthy(math.abs(data.boostUntil - os.time() - 30 * 60) <= 2)
		local _, rich = buy("starter", 1000)
		t.expect.equal(rich.money, 1000 * 600)
	end)

	t.test("neon carpet, rain and diamonds", function()
		t.expect.equal((buy("neon")).neon, 1)
		local _, got = buy("rain")
		t.expect.equal(got.rains, 1)
		t.expect.equal((buy("gems50")).gems, 50)
		t.expect.equal((buy("gems300")).gems, 300)
	end)

	t.test("offers: own ids and keys, texts that fit", function()
		local seen = {}
		for _, list in { Extras.passes, Extras.products } do
			for _, item in list do
				t.expect.falsy(seen[item.key] or item.id ~= 0 and seen[item.id])
				seen[item.key], seen[item.id] = true, true
				t.expect.truthy(item.price > 0 and utf8.len(item.name) <= 20)
			end
		end
	end)
end
