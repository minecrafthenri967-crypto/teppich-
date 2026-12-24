--!strict
-- Extras: everything around the core loop - rare carpets, gem upgrades, daily missions, events, prestige, Robux items.
local Extras = {}

export type Rarity = "normal" | "gold" | "rainbow" | "neon"

-- a rare carpet pays money * mult and gives gems when it is sold; chance per picked-up carpet.
-- mult is a nice surprise, not a shortcut: with 25 and 100 one lucky carpet skipped a whole tool
Extras.rarities = {
	gold = { chance = 0.04, mult = 3, gems = 3, color = Color3.fromRGB(255, 201, 40), name = "GOLDENER TEPPICH" },
	rainbow = { chance = 0.01, mult = 8, gems = 15, color = Color3.fromRGB(255, 120, 220), name = "REGENBOGEN-TEPPICH" },
	neon = { chance = 0.002, mult = 25, gems = 50, color = Color3.fromRGB(60, 255, 225), name = "NEON-TEPPICH" }, -- the whole server hears about it
}
Extras.designGems = 2 -- gems for selling a carpet design for the first time
Extras.designMoney = 0.005 -- and this much more money for good, per design in the collection

-- The machines go on while the player is away, slowly: after minSeconds, for maxSeconds at most, at this share of their
-- normal income (so a whole night is worth about twenty minutes). Money only, the mountain waits for the player.
Extras.away = { minSeconds = 300, maxSeconds = 4 * 3600, share = 0.08 }

-- combo: x1 .. x5 while the player cleans without a pause. Every level makes the tools larger and the carpet worth more.
-- perLevel: share of a cleaning step that has to be newly cleaned for one level; idle: seconds without a new spot until one is lost
Extras.combo = { max = 5, step = 0.15, perLevel = 0.9, idle = 1.5 }
function Extras.comboMult(level: number): number
	return 1 + (math.clamp(level, 1, Extras.combo.max) - 1) * Extras.combo.step
end

export type GemUpgrade = { id: string, name: string, text: string, basePrice: number, growth: number, maxLevel: number, step: number }
-- permanent upgrades, kept after a new mountain. No luck upgrade on purpose: gems may be sold for Robux later,
-- and paid luck would fall under the paid-random-items rules.
Extras.gemUpgrades = {
	{ id = "money", name = "Mehr Geld", text = "+10 % Geld pro Stufe", basePrice = 10, growth = 1.5, maxLevel = 10, step = 0.1 },
	{ id = "tool", name = "Größeres Werkzeug", text = "+3 % größeres Werkzeug", basePrice = 15, growth = 1.6, maxLevel = 5, step = 0.03 },
	{ id = "speed", name = "Schneller laufen", text = "+6 % Lauftempo pro Stufe", basePrice = 8, growth = 1.6, maxLevel = 5, step = 0.06 },
	{ id = "machines", name = "Maschinen-Öl", text = "Maschinen +10 % schneller", basePrice = 12, growth = 1.55, maxLevel = 10, step = 0.1 },
} :: { GemUpgrade }

function Extras.gemPrice(def: GemUpgrade, level: number): number
	return math.floor(def.basePrice * def.growth ^ level)
end

-- daily missions: three per day (one of each difficulty), the same for everyone; metric = counter.
-- The n-th ones of easy, medium and hard never come together (see missionsOfDay), so no two of a day ask for the same
export type Mission = { id: string, text: string, metric: string, target: number, gems: number }
Extras.missions = {
	{ -- easy
		{ id = "sell3", text = "Verkaufe 3 saubere Teppiche", metric = "sold", target = 3, gems = 10 },
		{ id = "up3", text = "Kaufe 3 Verbesserungen", metric = "upgrades", target = 3, gems = 10 },
		{ id = "finds2", text = "Finde 2 Fundstücke unter dem Dreck", metric = "finds", target = 2, gems = 10 },
	},
	{ -- medium
		{ id = "stars3", text = "Putze 3 Teppiche mit 3 Sternen", metric = "stars3", target = 3, gems = 20 },
		{ id = "gold1", text = "Finde einen goldenen Teppich", metric = "gold", target = 1, gems = 20 },
		{ id = "sell8", text = "Verkaufe 8 saubere Teppiche", metric = "sold", target = 8, gems = 20 },
	},
	{ -- hard
		{ id = "express2", text = "Schaffe 2 Eilaufträge", metric = "express", target = 2, gems = 35 },
		{ id = "sell15", text = "Verkaufe 15 saubere Teppiche", metric = "sold", target = 15, gems = 35 },
		{ id = "stars8", text = "Putze 8 Teppiche mit 3 Sternen", metric = "stars3", target = 8, gems = 35 },
	},
} :: { { Mission } }

-- the mission of each difficulty for a UTC day number
function Extras.missionsOfDay(day: number): { Mission }
	local list = {}
	for tier, pool in Extras.missions do
		list[tier] = pool[(day + tier) % #pool + 1]
	end
	return list
end

function Extras.today(): number
	return math.floor(os.time() / 86400)
end

-- the only event: a rare minute in which everything pays double. The first play-test had four kinds of them every two
-- minutes, plus parcels: nobody could follow any more.
Extras.golden = { mult = 2, seconds = 60, gap = 420, first = 240, title = "GOLDENE MINUTE", text = "Jetzt verkaufen: doppeltes Geld!" }

-- express order: such a carpet pays mult times as much when it is clean before the clock runs out (better sets: less time)
Extras.express = { chance = 0.12, mult = 2, seconds = 60 }
function Extras.expressSeconds(pace: number): number
	return math.floor(Extras.express.seconds / pace ^ 0.6)
end

-- every step of the mountain pays: so many seconds of machine income, one hand-cleaned carpet and gems
Extras.milestone = { carpets = 100_000, seconds = 45, gems = 5 }

-- prestige: a new mountain after the finale
Extras.prestigeMoney = 0.5 -- +50 % money per finished mountain
Extras.friendBoost = 0.1 -- +10 % money per friend on the same server
Extras.together = { seconds = 10, share = 0.15 } -- two players who sell within these seconds both get so much more

-- Robux items. id = 0 means "not created yet": the item is hidden and cannot be bought. Prices come from Roblox
-- (MarketplaceService), price is only the plan for the Creator Hub. No random rewards: what is shown is what you get.
Extras.passes = {
	{ key = "flyingRug", id = 2133138771, price = 349, name = "Fliegender Teppich", text = "Steig auf und schweb durch Hof und Halle. Jeder sieht ihn." },
	{ key = "goldSet", id = 2132915192, price = 299, name = "Goldenes Werkzeug", text = "Alles aus Gold, 25 % größer" },
	{ key = "foamCannon", id = 2133158923, price = 399, name = "Schaumkanone", text = "Ein Schuss, alles eingeseift" },
	{ key = "rugCannon", id = 2132845465, price = 249, name = "Teppich-Kanone", text = "Schießt Teppiche zum Verkauf" },
	{ key = "autoCleaner", id = 2133182564, price = 499, name = "Auto-Putzer", text = "Putzt an deinem Platz weiter" },
	{ key = "doubleMoney", id = 2133450643, price = 399, name = "2x Geld", text = "Für immer doppeltes Geld" },
}
Extras.products = {
	{ key = "starter", id = 3751635623, price = 99, name = "Starterpaket", text = "Der schnellste Start. Nur einmal pro Spieler.", money = 2500, incomeMinutes = 10, gems = 100, boostMinutes = 30, once = true },
	{ key = "rain", id = 3751635639, price = 79, name = "Teppich-Regen", text = "Geld für alle auf dem Server" },
	{ key = "neon", id = 3751635655, price = 49, name = "Neon-Teppich", text = "Der nächste bringt 25x Geld" },
	{ key = "gems50", id = 3751635671, price = 49, name = "50 Diamanten", text = "Für Dauer-Verbesserungen", gems = 50 },
	{ key = "gems300", id = 3751635686, price = 199, name = "300 Diamanten", text = "Pro Diamant am günstigsten", gems = 300, best = true },
}
Extras.goldSize = 1.25 -- the golden tools
Extras.ride = { speed = 1.6, height = 3 } -- the flying carpet: walk speed, studs above the ground
Extras.autoCleaner = { seconds = 20 } -- one carpet with 1 star in this time, while the station is free
-- carpet rain: everybody gets one part per second, together worth so many own carpets and minutes of machine income
Extras.rain = { seconds = 25, carpets = 12, incomeMinutes = 4 }

return Extras
