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

function Economy.brushRadius(tool: Types.ToolDef, widthLevel: number, def: Types.UpgradeDef): number
	return tool.brushRadius * (1 + def.step * widthLevel)
end

-- a swipe of width 2*radius covers 2*radius*handCellsPerSecond cells per second
function Economy.expectedWipeSeconds(radius: number): number
	return Global.cleanThreshold * Global.gridSize ^ 2 / (2 * radius * Global.handCellsPerSecond)
end

function Economy.minWipeSeconds(radius: number): number
	return Economy.expectedWipeSeconds(radius) * Global.minWipeFactor
end

-- returns (money, carpets) for one finished carpet wipe
function Economy.carpetReward(
	tool: Types.ToolDef,
	levels: { payout: number, amount: number },
	map: Types.MapConfig,
	moneyMult: number
): (number, number)
	local up = map.toolUpgrades
	local carpets = math.max(1, math.floor(tool.amount * (1 + up.amount.step * levels.amount)))
	local money = carpets * tool.payout * (1 + up.payout.step * levels.payout) * moneyMult
	return money, carpets
end

-- returns (moneyPerSecond, carpetsPerSecond) of all helpers of this type
function Economy.helperRates(
	def: Types.HelperDef,
	state: Types.HelperState,
	map: Types.MapConfig,
	moneyMult: number
): (number, number)
	local up = map.helperUpgrades
	local cycle = def.cycleSeconds / (1 + up.speed.step * state.speed)
	local carpetsPerSecond = state.count * def.amount * (1 + up.amount.step * state.amount) / cycle
	local moneyPerSecond = carpetsPerSecond * def.payout * (1 + up.payout.step * state.payout) * moneyMult
	return moneyPerSecond, carpetsPerSecond
end

-- per-player share of the group's total speed
function Economy.groupMultiplier(playerCount: number): number
	local n = math.clamp(playerCount, 1, #Global.groupSpeed)
	return Global.groupSpeed[n] / n
end

return Economy
