--!strict
-- Format: German number display ("1.234", "1,23 Mio.") without scientific notation.
local Format = {}

local UNITS = {
	{ value = 1e6, suffix = "Mio." },
	{ value = 1e9, suffix = "Mrd." },
	{ value = 1e12, suffix = "Bio." },
	{ value = 1e15, suffix = "Brd." },
}

-- Floors and groups thousands with dots: 1000000 -> "1.000.000".
function Format.count(n: number): string
	local digits = string.format("%d", math.floor(n))
	local grouped = digits:reverse():gsub("(%d%d%d)", "%1."):reverse()
	return (grouped:gsub("^(%-?)%.", "%1"))
end

-- three digits are enough to read and leave room for big letters
local function short(value: number): string
	return string.format(if value < 10 then "%.2f" elseif value < 100 then "%.1f" else "%.0f", value)
end

-- Below one million like count; above, "1,23 Mio.", "12,3 Mio.", "123 Mio."
function Format.money(n: number): string
	local unitIndex = 0
	for i, unit in UNITS do
		if n >= unit.value then
			unitIndex = i
		end
	end
	if unitIndex == 0 then
		return Format.count(n)
	end
	local shown = short(n / UNITS[unitIndex].value)
	-- 999.9 Mio. rounds to "1000": show it as the next unit instead
	if tonumber(shown) :: number >= 1000 and unitIndex < #UNITS then
		unitIndex += 1
		shown = short(n / UNITS[unitIndex].value)
	end
	return `{(shown:gsub("%.", ","))} {UNITS[unitIndex].suffix}`
end

-- Share of the mountain: "0,042 %", "3,17 %", "46 %". Always rounded down, so 100 % means done.
function Format.percent(share: number): string
	local percent = share * 100 + 1e-9
	if percent >= 10 then return string.format("%d %%", math.floor(percent)) end
	local steps = if percent < 1 then 1000 else 100
	local text = string.format(if percent < 1 then "%.3f" else "%.2f", math.floor(percent * steps) / steps)
	return (text:gsub("%.", ",")) .. " %"
end

-- 83.46 -> "1:23,5"
function Format.time(seconds: number): string
	local tenths = math.floor(seconds * 10 + 0.5)
	return string.format("%d:%02d,%d", tenths // 600, tenths // 10 % 60, tenths % 10)
end

return Format
