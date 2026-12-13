--!strict
-- Global: game-wide tuning values shared by all maps.
return {
	cleanThreshold = 0.9, -- carpet counts as clean at 90 % coverage
	gridSize = 256, -- wipe grid cells per side (256 -> 4x3 px per cell on the 1024x768 dirt image)
	-- a hand swipe crosses the 256-cell grid in ~0.4 s -> toothbrush (radius 6) needs ~7.7 s at 90 %
	handCellsPerSecond = 640,
	minWipeFactor = 0.5, -- CarpetDone faster than half the expected time is rejected
	groupSpeed = { 1, 1.6, 2.1, 2.5 }, -- total speed for 1-4 players
	snapshotRate = 10, -- max State events per second
	buyRateLimit = 10, -- buy events per second and player
	debugForceGridFallback = false,
	-- image assets owned by the experience owner (EditableImage only loads owner-owned images)
	images = {
		rugClean = "rbxassetid://108209396474374",
		rugDirt = "rbxassetid://111539409929047",
	},
	fallbackTiles = 64, -- dirt tiles per side when EditableImage is unavailable (64 -> 4096 tiles; 128 is too heavy for phones)
}
