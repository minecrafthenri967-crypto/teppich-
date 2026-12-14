--!strict
-- Global: game-wide tuning values shared by all maps.
return {
	-- carpet flow (spec 10e): one WipeGrid per step, reset between steps
	steps = {
		{ id = "spray", layer = "wet", radius = 24, doneAt = 0.8 },
		{ id = "scrub", layer = "foam", radius = nil, doneAt = 0.75 }, -- nil: the bought tool's brushRadius
		{ id = "squeegee", layer = "clean", radius = 24, doneAt = 0.95 }, -- final: doneAt is the planned coverage (2 stars), used by Economy only
	},
	rollUpAt = 0.9, -- final step: the roll-up button appears
	autoRollAt = 0.99, -- final step: rolls up by itself
	starThresholds = { 0.9, 0.95, 0.99 }, -- final-step coverage for 1, 2, 3 stars
	starMoneyMult = { 1, 1.5, 2 }, -- money per carpet for 1, 2, 3 stars
	missedShowAt = 0.85, -- final step: show missed spots from this coverage
	missedIdleSeconds = 1.5, -- ... after this long without a new cell
	missedMax = 3,
	missedBlock = 16, -- cells per side of a missed-spot block
	ritualSeconds = 1.2, -- unroll 0.6 + roll-up 0.6
	gridSize = 256, -- wipe grid cells per side (256 -> 4x3 px per cell on the 1024x768 dirt image)
	-- a hand swipe crosses the 256-cell grid in ~0.4 s -> toothbrush (radius 6) needs ~7.7 s at 90 %
	handCellsPerSecond = 640,
	minWipeFactor = 0.5, -- server accepts a carpet after half the expected carpet time
	groupSpeed = { 1, 1.6, 2.1, 2.5 }, -- total speed for 1-4 players
	snapshotRate = 10, -- max State events per second
	buyRateLimit = 10, -- buy events per second and player
	debugForceGridFallback = false,
	-- image assets owned by the experience owner (EditableImage only loads owner-owned images)
	images = {
		rugClean = "rbxassetid://108209396474374",
		rugDirt = "rbxassetid://91110559599580", -- shaggy dirt (assets/ui/effects/dirt_shaggy.png)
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
	fallbackTiles = 64, -- dirt tiles per side when EditableImage is unavailable (64 -> 4096 tiles; 128 is too heavy for phones)

	-- physics prototype (spec 10f). Radii and widths count in sim cells (simW per carpet width).
	carpet = { width = 12, depth = 9, thickness = 0.12, simW = 128, simH = 96, imageW = 512, imageH = 384, meshCols = 97, meshRows = 73, crustMax = 0.1,
		paintBudget = 12000 }, -- crustMax: studs the thickest dirt crust stands up; paintBudget: pixels CarpetPaint redraws per frame at most (~3 ms measured in Studio)
	work = { reach = 9, equipDistance = 6 },
	hose = { radius = 6, wetRate = 2.5, rinse = 0.15, spread = 0.25 },
	shampoo = { radius = 5, foamRate = 3 },
	brush = { power = 1.6, whip = 0.8, hardSlow = 0.8 }, -- radius = bought machine; hardSlow: a 0.9 crust loosens (1 - 0.8 * 0.9) = 0.28x (plan said 0.7, which cannot reach its own "3x slower" test)
	squeegee = { halfWidth = 10, strip = 0.35 },
	levels = { scrubbed = 0.25, clean = 0.12 }, -- dirt at or below: scrubbed / clean
	-- shortcut: named cleanSteps while the old `steps` (spec 10e) is still read by WipeController/Economy; Task 3 renames it to `steps`
	cleanSteps = {
		{ id = "hose", metric = "wet", doneAt = 0.85 },
		{ id = "shampoo", metric = "foam", doneAt = 0.85 },
		{ id = "brush", metric = "scrubbed", doneAt = 0.8 },
		{ id = "squeegee", metric = "clean" }, -- final: stars/roll-up from rollUpAt/autoRollAt/starThresholds
	},
	debugForceFlatCarpet = false, -- forces the flat-part + tile fallback of CarpetMesh/CarpetPaint
	prototypeCarpetSeconds = 20, -- shortcut: prototype, retune with the economy after the play-test
}
