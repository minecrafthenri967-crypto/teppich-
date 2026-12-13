--!strict
-- RateLimit: per-key events per second with an injected clock (Review Focus 2: buy spam).
local ServerScriptService = game:GetService("ServerScriptService")

return function(t: any)
	local RateLimit = require(ServerScriptService.Round.RateLimit) :: any

	t.test("10/s allows 10, rejects the 11th, allows again after 1 s", function()
		local clock = { time = 0 }
		local limiter = RateLimit.new(10, function()
			return clock.time
		end)
		for i = 1, 10 do
			clock.time = i * 0.05
			t.expect.truthy(limiter:allow(1))
		end
		t.expect.falsy(limiter:allow(1))
		t.expect.truthy(limiter:allow(2)) -- other keys are independent
		clock.time = 1.5
		t.expect.truthy(limiter:allow(1))
	end)
end
