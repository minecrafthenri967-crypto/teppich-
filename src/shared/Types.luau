--!strict
-- Shared types: the contract between server, client and config.

-- brushRadius at width level 0 (machine radius = brushRadius * Global.brush.cellsPerToolRadius sim cells);
-- payout = money per carpet; amount = carpets per finished wipe
export type ToolDef = { id: string, price: number, brushRadius: number, payout: number, amount: number }
-- one carpet step: done when CarpetSim:share(metric) >= doneAt; the final step has no doneAt (stars, roll-up)
export type StepDef = { id: string, metric: "wet" | "foam" | "scrubbed" | "clean", doneAt: number? }
export type HelperDef = {
	id: string,
	price: number,
	priceGrowth: number,
	maxCount: number,
	cycleSeconds: number,
	payout: number,
	amount: number,
}
export type UpgradeDef = { basePrice: number, growth: number, maxLevel: number, step: number }
export type ToolStat = "width" | "payout" | "amount"
export type HelperStat = "speed" | "payout" | "amount"
export type MapConfig = {
	id: string,
	goal: number,
	startMoney: number,
	tools: { ToolDef },
	helpers: { HelperDef },
	toolUpgrades: { [ToolStat]: UpgradeDef },
	helperUpgrades: { [HelperStat]: UpgradeDef },
}
export type HelperState = { count: number, speed: number, payout: number, amount: number }
export type RunSnapshot = {
	money: number,
	carpets: number,
	goal: number,
	toolId: string,
	toolLevels: { width: number, payout: number, amount: number },
	helpers: { [string]: HelperState },
	moneyPerSecond: number,
	carpetsPerSecond: number,
	finished: boolean,
	elapsed: number,
	minWipeSeconds: number,
	brushRadius: number,
}

return {}
