--!strict
-- Global: game-wide tuning values shared by all maps.
return {
	rollUpAt = 0.95, -- final step: the roll-up button appears
	autoRollAt = 0.99, -- final step: rolls up by itself
	starThresholds = { 0.95, 0.975, 0.99 }, -- final-step coverage for 1, 2, 3 stars
	starMoneyMult = { 1, 1.5, 2 }, -- money per carpet for 1, 2, 3 stars
	missedShowAt = 0.85, -- every step: show missed spots from this coverage
	missedIdleSeconds = 1.5, -- ... after this long without a new cell
	missedMax = 3,
	missedBlock = 16, -- cells per side of a missed-spot block
	unrollSeconds = 0.5,
	rollUpSeconds = 0.42,
	minWipeSeconds = 3.5, -- the server accepts a carpet after this time (start tool; better sets: divided by their pace)
	groupSpeed = { 1, 1.6, 2.1, 2.5 }, -- total speed for 1-4 players
	snapshotRate = 10, -- max State events per second
	buyRateLimit = 10, -- buy events per second and player
	-- image assets owned by the experience owner (EditableImage only loads owner-owned images)
	images = {
		foam = "rbxassetid://97178615853382", -- foam layer (assets/ui/effects/foam.png)
		carpetClean = "rbxassetid://132423120594220", -- physics prototype rug (assets/carpet/carpet_clean.png)
		dirtCrust = "rbxassetid://99560252233915", -- mud crust with raised lumps (assets/carpet/dirt_crust.png)
		washerBubble = "rbxassetid://121943248758733", -- soap bubble particle of the carpet washer (assets/blender/washer/textures/bubble.png)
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
	-- ElevenLabs sounds (assets/sfx, takes and build script: tools/sfx/build_sounds.py), all levelled to the same loudness
	sounds = {
		-- buttons and windows
		uiClick = "rbxassetid://71093681121788",
		uiOpen = "rbxassetid://70800145548772",
		uiClose = "rbxassetid://81444438532459",
		buy = "rbxassetid://138601456595123",
		upgrade = "rbxassetid://104516678324222",
		gems = "rbxassetid://72303490124010",
		denied = "rbxassetid://77927779713967",
		stepOk = "rbxassetid://91242450902436",
		hintPing = "rbxassetid://131533505454488",
		timeTick = "rbxassetid://101178294604577",
		timeStart = "rbxassetid://96864421768458",
		timeUp = "rbxassetid://77262812763301",
		-- cleaning; the first four were picked by the user
		scrubLoop = "rbxassetid://71261684415507", -- loop while scrubbing
		squeegee = "rbxassetid://71217434080136", -- one per stroke
		stepDone = "rbxassetid://91134332130801",
		star = "rbxassetid://117702889121777", -- pitch rises per star
		spray = "rbxassetid://113369185563372",
		soapPour = "rbxassetid://112516412310174",
		squeegeeLoop = "rbxassetid://127853377463056",
		foamPlop = "rbxassetid://78384509303528",
		mudPop = "rbxassetid://115369623010962",
		unroll = "rbxassetid://83990531907904",
		rollUp = "rbxassetid://75672596393100",
		grab = "rbxassetid://136508561835299",
		carpetThud = "rbxassetid://124821535108255",
		allClean = "rbxassetid://72290615399733",
		sale = "rbxassetid://78755979839105",
		conveyor = "rbxassetid://108426585627374",
		-- tasks, events, rare carpets
		questDone = "rbxassetid://110980664372791",
		rareFound = "rbxassetid://103649578826635",
		eventStart = "rbxassetid://90085614118152",
		confetti = "rbxassetid://96805673105403",
		sparkleTrail = "rbxassetid://87239133432863",
		tada = "rbxassetid://128125112618459",
		cheer = "rbxassetid://109503548497421",
		crowdWow = "rbxassetid://110513560093414",
		aww = "rbxassetid://79849808762853",
		newsJingle = "rbxassetid://127683508862734",
		fireworks = "rbxassetid://97937326875446",
		buildUp = "rbxassetid://114615844893510",
		-- machines and surroundings
		robotLoop = "rbxassetid://94184872084952",
		robotBeep = "rbxassetid://138538748602146",
		droneLoop = "rbxassetid://79225209644544",
		forkliftLoop = "rbxassetid://92036409480823",
		forkliftBeep = "rbxassetid://138772020369773",
		craneLoop = "rbxassetid://128670182252963",
		washerLoop = "rbxassetid://121274065832292",
		washerDone = "rbxassetid://137054468052860",
		ambYard = "rbxassetid://72124673182676",
		ambHall = "rbxassetid://118500201935524",
		-- opening film
		truckArrive = "rbxassetid://117858115932999",
		truckReverse = "rbxassetid://107161299237178",
		truckHorn = "rbxassetid://128988154170349",
		truckDump = "rbxassetid://75909495613836",
		avalanche = "rbxassetid://76705199921082",
		dustCloud = "rbxassetid://119904483749142",
		birdsFly = "rbxassetid://100159754609877",
		opaRun = "rbxassetid://104655666607593",
		opaSneeze = "rbxassetid://88930122065831",
		scooterLoop = "rbxassetid://104987624976829",
		scooterHorn = "rbxassetid://136088634513230",
		scooterStop = "rbxassetid://109970273509686",
		gateOpen = "rbxassetid://132393834941189",
		titleHit = "rbxassetid://101345778155067",
		toothbrushHero = "rbxassetid://88307826332967",
		counterRattle = "rbxassetid://82190447790277",
		phoneRing = "rbxassetid://100349715671023",
		whoosh = "rbxassetid://103090996510686",
		boing = "rbxassetid://85582719065674",
		uhOh = "rbxassetid://97790969035745",
		churchBells = "rbxassetid://90649970016487",
		-- music (see Sfx.music)
		musicMain = "rbxassetid://90449478004766",
		musicMain2 = "rbxassetid://75781686896359",
		musicMain3 = "rbxassetid://134868945970756",
		musicMain4 = "rbxassetid://131460138477381",
		musicMain5 = "rbxassetid://70531788141056",
		-- shortcut: the golden minute shares a normal track, its own one is ready (assets/sfx/musicGolden.ogg) but Roblox takes no more audio uploads before 2027-01-13
		musicGolden = "rbxassetid://75781686896359",
		musicWaltz = "rbxassetid://135143038932602",
		musicFilm = "rbxassetid://132870950742450",
	},
	-- physics prototype (spec 10f). Radii and widths count in sim cells (simW per carpet width).
	carpet = { width = 12, depth = 9, thickness = 0.12, simW = 128, simH = 96, imageW = 512, imageH = 384, meshCols = 97, meshRows = 73, crustMax = 0.22,
		paintBudget = 12000 }, -- crustMax: studs the thickest dirt crust stands up; paintBudget: pixels CarpetPaint redraws per frame at most (~3 ms measured in Studio)
	-- dirty carpets come from the carpet mountain: pick up at its foot, carry under the arm, unroll at the station.
	-- pickupRange/placeRange: horizontal studs from the mountain foot / the carpet rectangle; rateLimit: E events per second
	carry = { pickupRange = 14, placeRange = 6, walkSpeed = 19, walkSpeedMult = 0.9, rollLength = 3.2, rollDiameter = 1.1, rateLimit = 3 },
	work = { reach = 13, equipDistance = 6 }, -- reach > depth (9): every cell is reachable from any carpet edge
	-- radius = the fan the jet visibly covers (StepFx draws the spray cone with the same radius)
	-- rinse: how fast the jet erodes loose clumps (crust); dirtRinse: embedded dirt per second, floor 0.7 (the hose never cleans)
	hose = { radius = 13, wetRate = 30, rinse = 1.08, dirtRinse = 0.42, spread = 0.25 },
	-- what soap, brush and squeegee of the start set reach (radius, squeegee: half its width, in sim cells); growth:
	-- Economy.reach. Fully upgraded they are half of what they were in the first play-test, where hand cleaning was a joke
	reach = { shampoo = 21, brush = 13.5, squeegee = 14 },
	soapRate = 5, -- foam per second under the stream of the bucket
	-- edge: share of the radius that cleans at full strength (the rest is a soft rim); bareFoam: wet unfoamed carpet still
	-- scrubs; hardSlow reduces resistance of hard crust. carry: how fast the brush wets dry spots. loadFull: dirt/s at full machine load (feel)
	brush = { power = 32, whip = 0.8, hardSlow = 0.65, bareFoam = 0.4, carry = 2, edge = 0.85, loadFull = 22 },
	squeegee = { strip = 0.88, hardStrip = 0.25 },
	levels = { scrubbed = 0.25, clean = 0.12 }, -- dirt at or below: scrubbed / clean
	steps = {
		{ id = "hose", metric = "wet", doneAt = 0.95 },
		{ id = "shampoo", metric = "foam", doneAt = 0.95 },
		{ id = "brush", metric = "scrubbed", doneAt = 0.95 }, -- only the last few spots may be missing
		{ id = "squeegee", metric = "clean" }, -- final: stars/roll-up from rollUpAt/autoRollAt/starThresholds
	},
	-- 3D props: pooled foam blobs, the squeegee wave, loose dirt clumps the water jet blasts off.
	-- waveHeight / pileSize: studs per sqrt(collected foam volume)
	props = { foamMax = 150, clumps = 0, clumpFadeAfter = 2, waveHeight = 0.014, waveMax = 1.1, pileSize = 0.025, drainSpeed = 7 },
	debugForceFlatCarpet = false, -- forces the flat-part + tile fallback of CarpetMesh/CarpetPaint
}
