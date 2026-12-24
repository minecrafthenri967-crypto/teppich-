--!strict
-- Pacing: the whole run has a sensible length for fast and slow players, and something happens all the time (see ../Pacing).
return function(t: any)
	local Pacing = require(script.Parent.Parent.Pacing) :: any
	local Story = require(game:GetService("ReplicatedStorage").Shared.Config.Story) :: any

	-- minutes: length of the run; gap: longest time without anything new; hand: share of the money earned by hand
	-- decided by the user after the second play-test: about an hour, and quiet moments between the big ones
	local LIMITS = {
		pro = { from = 38, to = 58, gap = 6 },
		normal = { from = 52, to = 68, gap = 6 },
		slow = { from = 62, to = 90, gap = 7 },
	}
	for _, key in { "pro", "normal", "slow" } do
		t.test(`a {key} player: length, longest gap, cleaning and machines both matter`, function()
			local limit = LIMITS[key]
			for _, run in Pacing.runs(Pacing.profiles[key], 3) do
				task.wait()
				t.expect.truthy(run.minutes >= limit.from and run.minutes <= limit.to)
				t.expect.truthy(run.gap <= limit.gap)
				t.expect.truthy(run.hand >= 0.25 and run.hand <= 0.8)
				t.expect.truthy(run.half <= run.minutes * 0.8) -- the second half of the mountain must not vanish in five minutes
			end
		end)
	end

	t.test("the last tool or machine comes late, and the story lasts to the end", function()
		local run = Pacing.runs(Pacing.profiles.normal, 3)[2]
		local lastThing, quests = 0, 0
		for _, item in run.news do
			if string.find(item.text, "^Werkzeug") or string.find(item.text, "^Maschine") then lastThing = item.at end
			if string.find(item.text, "^Aufgabe") then quests += 1 end
		end
		t.expect.truthy(lastThing / 60 > run.minutes * 0.45)
		t.expect.equal(quests, #Story.quests)
	end)
end
