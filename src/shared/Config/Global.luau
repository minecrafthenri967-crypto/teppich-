--!strict
-- Global: game-wide tuning values shared by all maps.
return {
	rollUpAt = 0.9, -- final step: the roll-up button appears
	autoRollAt = 0.99, -- final step: rolls up by itself
	starThresholds = { 0.9, 0.95, 0.99 }, -- final-step coverage for 1, 2, 3 stars
	starMoneyMult = { 1, 1.5, 2 }, -- money per carpet for 1, 2, 3 stars
	missedShowAt = 0.85, -- final step: show missed spots from this coverage
	missedIdleSeconds = 1.5, -- ... after this long without a new cell
	missedMax = 3,
	missedBlock = 16, -- cells per side of a missed-spot block
	ritualSeconds = 1.6, -- unroll 0.8 + roll-up 0.8
	minWipeFactor = 0.5, -- server accepts a carpet after half the expected carpet time
	groupSpeed = { 1, 1.6, 2.1, 2.5 }, -- total speed for 1-4 players
	snapshotRate = 10, -- max State events per second
	buyRateLimit = 10, -- buy events per second and player
	-- image assets owned by the experience owner (EditableImage only loads owner-owned images)
	images = {
		foam = "rbxassetid://97178615853382", -- foam layer (assets/ui/effects/foam.png)
		carpetClean = "rbxassetid://132423120594220", -- physics prototype rug (assets/carpet/carpet_clean.png)
		dirtCrust = "rbxassetid://99560252233915", -- mud crust with raised lumps (assets/carpet/dirt_crust.png)
	},
	-- the user's UI kit (assets/ui/kit, docs/references/ui/ui_kit.jpg), uploaded to the live account
	uiImages = {
		barFrame = "rbxassetid://79503774990091",
		barFill = "rbxassetid://119428217936430",
		moneyPill = "rbxassetid://86789871310688",
		btnUpgrades = "rbxassetid://116271679601757",
		tagGreen = "rbxassetid://118657638798624",
		tagYellow = "rbxassetid://106654708534425",
		tagGrey = "rbxassetid://127639211281309",
		plaque = "rbxassetid://93509290053497",
		btnGreen = "rbxassetid://94683919627703",
		window = "rbxassetid://99191112140132",
		coin = "rbxassetid://107743181222458",
		-- step HUD (assets/ui/steps, docs/references/ui/steps_sheet.jpg)
		stepSpray = "rbxassetid://125093601718860",
		stepScrub = "rbxassetid://132146635592747",
		stepSqueegee = "rbxassetid://80149655211542",
		stepShampoo = "rbxassetid://135929894727816",
		starFull = "rbxassetid://127096700896302",
		starEmpty = "rbxassetid://97570025161826",
		missRing = "rbxassetid://130736999532938",
	},
	-- Creator Store sounds + ElevenLabs takes picked by the user (assets/sfx)
	sounds = {
		spray = "rbxassetid://9120591870", -- garden hose, high pressure (loop)
		coin = "rbxassetid://1169806635",
		unroll = "rbxassetid://111061205266488", -- Creator Store cloth whoosh
		scrubLoop = "rbxassetid://71261684415507", -- loop while scrubbing
		squeegee = "rbxassetid://71217434080136", -- one per stroke
		stepDone = "rbxassetid://91134332130801",
		star = "rbxassetid://117702889121777", -- pitch rises per star
		rollUp = "rbxassetid://103114768702334", -- roll-up + coins
	},
	-- physics prototype (spec 10f). Radii and widths count in sim cells (simW per carpet width).
	carpet = { width = 12, depth = 9, thickness = 0.12, simW = 128, simH = 96, imageW = 512, imageH = 384, meshCols = 97, meshRows = 73, crustMax = 0.22,
		paintBudget = 12000 }, -- crustMax: studs the thickest dirt crust stands up; paintBudget: pixels CarpetPaint redraws per frame at most (~3 ms measured in Studio)
	-- dirty carpets come from the carpet mountain: pick up at its foot, carry under the arm, unroll at the station.
	-- pickupRange/placeRange: horizontal studs from the mountain foot / the carpet rectangle; rateLimit: E events per second
	carry = { pickupRange = 14, placeRange = 6, walkSpeedMult = 0.85, rollLength = 3.2, rollDiameter = 1.1, rateLimit = 3 },
	work = { reach = 13, equipDistance = 6 }, -- reach > depth (9): every cell is reachable from any carpet edge
	-- radius = the fan the jet visibly covers (StepFx draws the spray cone with the same radius)
	-- rinse: how fast the jet erodes loose clumps (crust); dirtRinse: embedded dirt per second, floor 0.7 (the hose never cleans)
	hose = { radius = 5.5, wetRate = 23, rinse = 0.72, dirtRinse = 0.3, spread = 0.25 },
	shampoo = { radius = 11, foamRate = 23, wetRate = 10 }, -- wetRate: the soapy water wets too, so hose gaps are taken along
	-- the floor machine: radius = baseCells + cellsPerToolRadius * the bought tool's brushRadius (toothbrush 14 cells =
	-- 1.3 studs, carpetCleaner 26 = 2.4 studs); edge: share of the radius that cleans at full strength (the rest is a soft rim);
	-- bareFoam: wet unfoamed carpet still scrubs; hardSlow reduces resistance of hard crust.
	-- Stronger scrubbing makes overlapping passes more forgiving.
	brush = { power = 13, whip = 0.8, hardSlow = 0.65, bareFoam = 0.4, edge = 0.85, baseCells = 12, cellsPerToolRadius = 0.25, loadFull = 40 }, -- loadFull: dirt/s at full machine load (feel)
	squeegee = { halfWidth = 13, strip = 0.48, hardStrip = 0.35 }, -- halfWidth 13 cells matches the 2.4-stud blade.
	levels = { scrubbed = 0.25, clean = 0.12 }, -- dirt at or below: scrubbed / clean
	steps = {
		{ id = "hose", metric = "wet", doneAt = 0.8 },
		{ id = "shampoo", metric = "foam", doneAt = 0.8 },
		{ id = "brush", metric = "scrubbed", doneAt = 0.88 }, -- Leave a small margin for missed spots before the final pass.
		{ id = "squeegee", metric = "clean" }, -- final: stars/roll-up from rollUpAt/autoRollAt/starThresholds
	},
	-- 3D props: pooled foam blobs, the squeegee wave, loose dirt clumps the water jet blasts off.
	-- waveHeight / pileSize: studs per sqrt(collected foam volume)
	props = { foamMax = 150, clumps = 0, clumpFadeAfter = 2, waveHeight = 0.014, waveMax = 1.1, pileSize = 0.025, drainSpeed = 7 },
	debugForceFlatCarpet = false, -- forces the flat-part + tile fallback of CarpetMesh/CarpetPaint
	prototypeCarpetSeconds = 20, -- shortcut: prototype, retune with the economy after the play-test
}
