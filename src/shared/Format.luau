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

-- Below one million like count; above, two decimals with a German unit suffix.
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
	local shown = string.format("%.2f", n / UNITS[unitIndex].value)
	-- 999.999 Mio. rounds to "1000.00": show it as the next unit instead
	if tonumber(shown) :: number >= 1000 and unitIndex < #UNITS then
		unitIndex += 1
		shown = string.format("%.2f", n / UNITS[unitIndex].value)
	end
	return `{(shown:gsub("%.", ","))} {UNITS[unitIndex].suffix}`
end

return Format
