--!strict
-- Map1 (Opas Wäscherei): tools, machines and upgrades. Pacing is checked by the Pacing_Test simulation.
-- The chain: workers, drones, forklifts and cranes bring dirty carpets, robots and washers clean them. Only cleaning pays,
-- and the weaker half of the chain sets the speed. So no upgrade of a carrier gives money, only more carpets.
local Types = require(script.Parent.Parent.Types)

local function up(id: string, name: string, text: string, icon: string, effect: string, basePrice: number, growth: number, maxLevel: number, step: number): Types.UpgradeDef
	return { id = id, name = name, text = text, icon = icon, effect = effect, basePrice = basePrice, growth = growth, maxLevel = maxLevel, step = step }
end

local map: Types.MapConfig = {
	id = "Map1",
	goal = 1_000_000,
	startMoney = 0,
	tools = {
		-- a tool is a whole set of four: water gun, soap bucket, brush, squeegee
		{ id = "handBrush", price = 0, brushRadius = 8, size = 1, payout = 0.4, amount = 10, pace = 1 },
		{ id = "deckBrush", price = 22, brushRadius = 12, size = 1.08, payout = 0.8, amount = 25, pace = 1.15 },
		{ id = "powerBrush", price = 3000, brushRadius = 20, size = 1.16, payout = 1.25, amount = 80, pace = 1.3 },
		{ id = "polisher", price = 120_000, brushRadius = 32, size = 1.25, payout = 2.16, amount = 250, pace = 1.5 },
		{ id = "rideOn", price = 3_500_000, brushRadius = 56, size = 1.34, payout = 3.5, amount = 800, pace = 1.75 },
	},
	helpers = {
		{ id = "vacuumRobot", role = "clean", price = 40, priceGrowth = 1.35, maxCount = 12, rate = 0.12, payout = 5 },
		{ id = "worker", role = "carry", price = 30, priceGrowth = 3, maxCount = 6, rate = 0.3, payout = 0 },
		{ id = "washer", role = "clean", price = 1200, priceGrowth = 14, maxCount = 3, rate = 1.9, payout = 5 },
		{ id = "drone", role = "carry", price = 13_500, priceGrowth = 2, maxCount = 6, rate = 1.9, payout = 0 },
		{ id = "forklift", role = "carry", price = 210_000, priceGrowth = 2.2, maxCount = 4, rate = 7.2, payout = 0 },
		{ id = "crane", role = "carry", price = 2_500_000, priceGrowth = 4, maxCount = 2, rate = 26, payout = 0 },
	},
	cleaners = { "washer", "vacuumRobot" },
	upgrades = {
		you = {
			up("speed", "Lauftempo", "du läufst %d %% schneller", "bolt", "walk", 25, 4, 5, 0.12),
			up("load", "Tragkraft", "ein Teppich mehr auf einmal", "collection", "carry", 60, 7, 5, 1),
			up("deal", "Verhandeln", "%d %% mehr Geld für deine Teppiche", "sell", "deal", 8, 2.6, 10, 0.4),
		},
		tool = {
			up("water", "Wasserstrahl", "Strahl %d %% breiter", "hose", "hose", 5, 6, 5, 0.2),
			up("soap", "Seifeneimer", "Seife läuft %d %% weiter", "shampoo", "soap", 8, 11, 4, 0.04),
			up("brush", "Bürste", "Bürste %d %% größer", "scrub", "brush", 8, 11, 4, 0.04),
			up("wiper", "Abzieher", "Abzieher %d %% breiter", "squeegee", "wiper", 8, 11, 4, 0.04),
			up("amount", "Dicker Stapel", "jeder Teppich zählt %d %% mehr", "mountain", "amount", 15, 3.4, 10, 0.5),
		},
		vacuumRobot = {
			up("speed", "Turbo-Motor", "saugt %d %% schneller", "bolt", "rate", 160, 3.2, 5, 0.5),
			up("width", "Breite Bürsten", "schafft %d %% mehr Fläche", "scrub", "rate", 240, 3.2, 5, 0.5),
			up("battery", "Schnelllader", "lädt %d %% schneller", "wait", "rate", 360, 3.2, 5, 0.5),
			up("polish", "Glanz-Politur", "%d %% mehr Geld pro Teppich", "money", "money", 300, 3.2, 5, 0.4),
		},
		worker = {
			up("speed", "Laufschuhe", "läuft %d %% schneller", "bolt", "rate", 120, 3, 5, 0.2),
			up("load", "Tragegurt", "trägt einen Teppich mehr", "collection", "rate", 300, 4, 5, 0.5),
			up("grip", "Handschuhe", "lädt %d %% schneller ein und aus", "cursor", "rate", 180, 3, 5, 0.2),
			up("coffee", "Kaffee", "macht %d %% kürzere Pausen", "wait", "rate", 240, 3, 5, 0.2),
		},
		washer = {
			up("speed", "Schnellgang", "wäscht %d %% schneller", "bolt", "rate", 2100, 3.2, 8, 0.35),
			up("load", "Größere Trommel", "%d %% mehr Teppiche auf einmal", "collection", "rate", 3000, 3.2, 8, 0.35),
			up("brushes", "Zweite Walze", "schrubbt %d %% schneller", "scrub", "rate", 4200, 3.2, 8, 0.35),
			up("soap", "Profi-Waschmittel", "%d %% mehr Geld pro Teppich", "shampoo", "money", 2700, 3.4, 5, 0.4),
			up("scent", "Duft-Finish", "Kunden zahlen %d %% mehr", "star", "money", 4800, 3.6, 5, 0.3),
		},
		drone = {
			up("speed", "Schnelle Propeller", "fliegt %d %% schneller", "bolt", "rate", 10_000, 3, 5, 0.15),
			up("load", "Größeres Netz", "trägt %d %% mehr Teppiche", "collection", "rate", 14_000, 3, 5, 0.15),
			up("battery", "Schnelllader", "lädt %d %% schneller", "wait", "rate", 18_000, 3, 5, 0.15),
			up("route", "Autopilot", "fliegt %d %% kürzere Wege", "home", "rate", 24_000, 3, 5, 0.15),
		},
		forklift = {
			up("speed", "Stärkerer Motor", "fährt %d %% schneller", "bolt", "rate", 120_000, 2.8, 5, 0.12),
			up("load", "Größere Gabel", "trägt %d %% mehr Teppiche", "collection", "rate", 170_000, 2.8, 5, 0.12),
			up("lift", "Schnelle Hydraulik", "hebt %d %% schneller", "upgrades", "rate", 220_000, 2.8, 5, 0.12),
			up("tank", "Großer Tank", "tankt %d %% seltener", "wait", "rate", 290_000, 2.8, 5, 0.12),
		},
		crane = {
			up("speed", "Schneller Schwenk", "dreht %d %% schneller", "bolt", "rate", 1_000_000, 2.6, 5, 0.1),
			up("load", "Riesen-Kralle", "greift %d %% mehr Teppiche", "collection", "rate", 1_400_000, 2.6, 5, 0.1),
			up("winch", "Turbo-Seilwinde", "zieht %d %% schneller hoch", "upgrades", "rate", 1_800_000, 2.6, 5, 0.1),
			up("camera", "Kran-Kamera", "greift %d %% seltener daneben", "glasses", "rate", 2_400_000, 2.6, 5, 0.1),
		},
	},
}

return map
