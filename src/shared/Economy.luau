--!strict
-- Economy: pure formulas for prices, wipe times and income. No state, no side effects.
local Types = require(script.Parent.Types)
local Global = require(script.Parent.Config.Global)

local Economy = {}

function Economy.upgradePrice(def: Types.UpgradeDef, level: number): number
	return math.floor(def.basePrice * def.growth ^ level)
end

function Economy.helperPrice(def: Types.HelperDef, owned: number): number
	return math.floor(def.price * def.priceGrowth ^ owned)
end

-- the strength of a single upgrade: 1 at level 0
function Economy.strength(map: Types.MapConfig, levels: Types.Levels, target: string, id: string): number
	for _, def in map.upgrades[target] do
		if def.id == id then return 1 + def.step * levels[target][id] end
	end
	return 1
end

-- the strength of all upgrades of one thing that share an effect: 1 at level 0
function Economy.bonus(map: Types.MapConfig, levels: Types.Levels, target: string, effect: string): number
	local strength = 1
	for _, def in map.upgrades[target] do
		if def.effect == effect then strength *= 1 + def.step * levels[target][def.id] end
	end
	return strength
end

-- What the four devices of the set reach, in sim cells. The water jet follows brushRadius; soap, brush and squeegee stay
-- small even fully upgraded: cleaning by hand must remain work.
function Economy.reach(map: Types.MapConfig, tool: Types.ToolDef, levels: Types.Levels, toolMult: number)
	local small = Global.reach
	local function size(effect: string): number
		return tool.size * Economy.bonus(map, levels, "tool", effect)
	end
	return {
		hose = Global.hose.radius * tool.brushRadius / 8 * Economy.bonus(map, levels, "tool", "hose") * toolMult,
		shampoo = small.shampoo * size("soap") * toolMult,
		brush = small.brush * size("brush") * toolMult,
		squeegee = small.squeegee * size("wiper") * toolMult,
	}
end

-- the server accepts a carpet of this set after so many seconds
function Economy.minWipeSeconds(pace: number): number
	return Global.minWipeSeconds / pace
end

-- stars (0..3) for the final step's coverage
function Economy.starsFor(coverage: number): number
	local stars = 0
	for i, threshold in Global.starThresholds do
		if coverage >= threshold then
			stars = i
		end
	end
	return stars
end

function Economy.starMultiplier(stars: number): number
	return Global.starMoneyMult[stars]
end

-- returns (money, carpets) for one finished carpet wipe
function Economy.carpetReward(tool: Types.ToolDef, levels: Types.Levels, map: Types.MapConfig, moneyMult: number): (number, number)
	local carpets = math.max(1, math.floor(tool.amount * Economy.bonus(map, levels, "tool", "amount")))
	return carpets * tool.payout * Economy.bonus(map, levels, "you", "deal") * moneyMult, carpets
end

export type Flow = { carried: number, cleaned: number, carpets: number, money: number, fed: { [string]: number } }
-- The chain: what the carriers bring and what the machines can clean, per second. The smaller one is what really happens;
-- the machines are supplied in the order of map.cleaners.
function Economy.flow(map: Types.MapConfig, helpers: { [string]: { count: number } }, levels: Types.Levels, speedMult: number): Flow
	local carried, cleaned = 0, 0
	local rates: { [string]: { rate: number, payout: number } } = {}
	for _, def in map.helpers do
		local rate = helpers[def.id].count * def.rate * Economy.bonus(map, levels, def.id, "rate") * speedMult
		if def.role == "carry" then carried += rate else cleaned += rate end
		rates[def.id] = { rate = rate, payout = def.payout * Economy.bonus(map, levels, def.id, "money") }
	end
	local flow: Flow = { carried = carried, cleaned = cleaned, carpets = math.min(carried, cleaned), money = 0, fed = {} }
	local left = carried
	for _, id in map.cleaners do
		local machine = rates[id]
		local gets = math.min(left, machine.rate)
		left -= gets
		flow.money += gets * machine.payout
		flow.fed[id] = if machine.rate > 0 then gets / machine.rate else 0
	end
	return flow
end

-- per-player share of the group's total speed
function Economy.groupMultiplier(playerCount: number): number
	local n = math.clamp(playerCount, 1, #Global.groupSpeed)
	return Global.groupSpeed[n] / n
end

return Economy
