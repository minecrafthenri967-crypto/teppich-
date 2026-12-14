--!strict
-- Map1 (Wohnung): tools, helpers and upgrades. Values are tuned by the Economy guardrail tests.
local Types = require(script.Parent.Parent.Types)

local map: Types.MapConfig = {
	id = "Map1",
	goal = 1_000_000,
	startMoney = 0,
	tools = {
		-- 3-step carpet: spray + squeegee + rituals take ~4.9 s for every tool, so later tools win by amount, not radius
		{ id = "toothbrush", price = 0, brushRadius = 8, payout = 2, amount = 1 },
		{ id = "sponge", price = 12, brushRadius = 12, payout = 3, amount = 4 },
		{ id = "premiumSponge", price = 900, brushRadius = 20, payout = 5, amount = 20 },
		{ id = "brush", price = 9000, brushRadius = 32, payout = 8, amount = 80 },
		{ id = "carpetCleaner", price = 58000, brushRadius = 56, payout = 15, amount = 350 },
	},
	helpers = {
		{ id = "vacuumRobot", price = 50, priceGrowth = 1.15, maxCount = 20, cycleSeconds = 10, payout = 2, amount = 1 },
	},
	toolUpgrades = {
		width = { basePrice = 5, growth = 1.6, maxLevel = 10, step = 0.1 },
		payout = { basePrice = 8, growth = 1.5, maxLevel = 25, step = 0.25 },
		amount = { basePrice = 15, growth = 1.8, maxLevel = 25, step = 0.25 },
	},
	helperUpgrades = {
		speed = { basePrice = 100, growth = 1.6, maxLevel = 10, step = 0.15 },
		payout = { basePrice = 80, growth = 1.5, maxLevel = 25, step = 0.25 },
		amount = { basePrice = 150, growth = 1.8, maxLevel = 25, step = 0.25 },
	},
}

return map
