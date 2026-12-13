--!strict
-- RateLimit: at most `perSecond` allowed calls per key in each one-second window. Clock injected.
local RateLimit = {}
RateLimit.__index = RateLimit

export type RateLimit = typeof(setmetatable(
	{} :: { perSecond: number, now: () -> number, windows: { [number]: { start: number, count: number } } },
	RateLimit
))

function RateLimit.new(perSecond: number, now: () -> number): RateLimit
	return setmetatable({ perSecond = perSecond, now = now, windows = {} }, RateLimit)
end

-- shortcut: windows of left players are never freed; fine for a 4-player reserved server, add remove(key) if servers get big
function RateLimit.allow(self: RateLimit, key: number): boolean
	local time = self.now()
	local window = self.windows[key]
	if not window or time - window.start >= 1 then
		window = { start = time, count = 0 }
		self.windows[key] = window
	end
	if window.count >= self.perSecond then
		return false
	end
	window.count += 1
	return true
end

return RateLimit
