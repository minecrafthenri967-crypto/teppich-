--!strict
-- Global: game-wide tuning values shared by all maps.
return {
	cleanThreshold = 0.9, -- carpet counts as clean at 90 % coverage
	-- carpet flow (spec 10e): one WipeGrid per step, reset between steps
	steps = {
		{ id = "spray", layer = "wet", radius = 24, doneAt = 0.8 },
		{ id = "scrub", layer = "foam", radius = nil, doneAt = 0.75 }, -- nil: the bought tool's brushRadius
		{ id = "squeegee", layer = "clean", radius = 24, doneAt = 0.95 }, -- final: doneAt is the planned coverage (2 stars), used by Economy only
	},
	gridSize = 256, -- wipe grid cells per side (256 -> 4x3 px per cell on the 1024x768 dirt image)
	-- a hand swipe crosses the 256-cell grid in ~0.4 s -> toothbrush (radius 6) needs ~7.7 s at 90 %
	handCellsPerSecond = 640,
	minWipeFactor = 0.15, -- shortcut: lowered for the fun-test (fast carpets); retune with the chosen core mode
	groupSpeed = { 1, 1.6, 2.1, 2.5 }, -- total speed for 1-4 players
	snapshotRate = 10, -- max State events per second
	buyRateLimit = 10, -- buy events per second and player
	debugForceGridFallback = false,
	-- image assets owned by the experience owner (EditableImage only loads owner-owned images)
	images = {
		rugClean = "rbxassetid://108209396474374",
		rugDirt = "rbxassetid://91110559599580", -- shaggy dirt (assets/ui/effects/dirt_shaggy.png)
		foam = "rbxassetid://97178615853382", -- foam layer (assets/ui/effects/foam.png)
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
	},
	-- free Creator Store sounds (ProSoundEffects / Everyedit)
	sounds = {
		beatWhump = "rbxassetid://9113819607", -- cloth flap, heavy
		beatThump = "rbxassetid://9113535217", -- low end thump
		spray = "rbxassetid://9120591870", -- garden hose, high pressure (loop)
		coin = "rbxassetid://1169806635",
	},
	-- shortcut: fun-test prototype (spec 10d) — "wipe" | "beat" | "spray"; a Studio button switches live
	coreMode = "beat",
	beatRadius = 58, -- cells cleaned per carpet-beater hit (gridSize 256)
	sprayRadius = 26, -- cells of the pressure-washer jet
	fallbackTiles = 64, -- dirt tiles per side when EditableImage is unavailable (64 -> 4096 tiles; 128 is too heavy for phones)
}
