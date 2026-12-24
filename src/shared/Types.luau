--!strict
-- Shared types: the contract between server, client and config.

-- brushRadius: reach of the water jet in sim cells at level 0; size: how much bigger soap, brush and squeegee are than
-- the start tool's; payout = money per carpet; amount = carpets per finished wipe; pace = how much faster soap and the
-- whole carpet go than with the start tool (1)
export type ToolDef = { id: string, price: number, brushRadius: number, size: number, payout: number, amount: number, pace: number }
-- one carpet step: done when CarpetSim:share(metric) >= doneAt; the final step has no doneAt (stars, roll-up)
export type StepDef = { id: string, metric: "wet" | "foam" | "scrubbed" | "clean", doneAt: number? }
-- One upgrade of one thing. effect: what it changes (Economy.bonus); step: how much per level.
-- text: what it does, %d is the step in percent.
export type UpgradeDef = {
	id: string, name: string, text: string, icon: string, effect: string,
	basePrice: number, growth: number, maxLevel: number, step: number,
}
-- role "carry": brings carpets into the hall and earns nothing; "clean": cleans what was brought and earns payout per carpet.
-- rate: carpets per second of one unit at level 0
export type HelperDef = {
	id: string,
	role: "carry" | "clean",
	price: number,
	priceGrowth: number,
	maxCount: number,
	rate: number,
	payout: number,
}
export type MapConfig = {
	id: string,
	goal: number,
	startMoney: number,
	tools: { ToolDef },
	helpers: { HelperDef },
	cleaners: { string }, -- the cleaning machines, supplied in this order
	upgrades: { [string]: { UpgradeDef } }, -- "you", "tool" or a helper id -> its own upgrades
}
export type Levels = { [string]: { [string]: number } } -- target -> upgrade id -> level
export type RunSnapshot = {
	money: number,
	carpets: number,
	goal: number,
	toolId: string,
	levels: Levels,
	helpers: { [string]: { count: number } },
	moneyPerSecond: number,
	carpetsPerSecond: number,
	carried: number, -- carpets per second the workers, drones, forklifts and cranes can bring
	cleaned: number, -- carpets per second the machines can clean
	fed: { [string]: number }, -- cleaning machine -> share (0..1) of its work it really gets carpets for
	last: boolean, -- the mountain is gone, only Grandma's carpet is left
	finished: boolean,
	elapsed: number,
	minWipeSeconds: number,
	reach: { hose: number, shampoo: number, brush: number, squeegee: number }, -- radius (squeegee: half width) in sim cells
	capacity: number, -- carpets the player can carry at once
}
-- everything next to the run: story, missions, gems, boosts (remote "Meta", sent when it changes)
export type QuestState = { index: number, value: number, target: number }
export type MissionState = { value: number, claimed: boolean }
export type Meta = {
	gems: number,
	gemLevels: { [string]: number },
	finds: { [string]: boolean }, -- ids of Config/Finds
	quest: QuestState?, -- nil when the story is finished
	missions: { MissionState },
	missionDay: number,
	prestige: number,
	moneyMult: number,
	friends: number,
	introSeen: boolean,
	saving: boolean, -- false: progress of this session is not stored
	starter: boolean, -- has bought the starter pack
	neon: number, -- bought neon carpets that are still to come
}

return {}
