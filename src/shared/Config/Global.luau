--!strict
-- Global: game-wide tuning values shared by all maps.
return {
	cleanThreshold = 0.9, -- shortcut: remove in Task 6 (client still reads it)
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
		beatWhump = "rbxassetid://9113819607", -- shortcut: remove in Task 6 (client still reads it)
		beatThump = "rbxassetid://9113535217", -- shortcut: remove in Task 6 (client still reads it)
		spray = "rbxassetid://9120591870", -- garden hose, high pressure (loop)
		coin = "rbxassetid://1169806635",
	},
	coreMode = "beat", -- shortcut: remove in Task 6 (client still reads it)
	beatRadius = 58, -- shortcut: remove in Task 6 (client still reads it)
	sprayRadius = 26, -- shortcut: remove in Task 6 (client still reads it)
	fallbackTiles = 64, -- dirt tiles per side when EditableImage is unavailable (64 -> 4096 tiles; 128 is too heavy for phones)
}
