--!strict
-- Story and film texts: short enough to read, spoken by known people, and the menu unlocks in a sensible order.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

return function(t: any)
	local Config = ReplicatedStorage.Shared.Config
	local Film = require(Config.Film) :: any
	local Story = require(Config.Story) :: any

	local function eachScene(check: (any, string) -> ())
		for _, name in { "intro", "finale" } do
			for _, scene in Film[name] do check(scene, `{name}/{scene.id}`) end
		end
	end

	t.test("every line has a known speaker", function()
		local function check(line: any)
			t.expect.truthy(Story.speakers[line.who])
		end
		for _, quest in Story.quests do
			for _, line in quest.lines do check(line) end
		end
		eachScene(function(scene)
			for _, line in scene.lines do check(line) end
		end)
	end)

	t.test("the intro is about half a minute", function()
		local seconds = 0
		for _, scene in Film.intro do seconds += scene.seconds end
		t.expect.truthy(seconds >= 32 and seconds <= 36)
	end)

	t.test("film subtitles are short and stay long enough to read", function()
		eachScene(function(scene, name)
			for i, line in scene.lines do
				local following = scene.lines[i + 1]
				local shown = (if following then following.at else scene.seconds) - line.at
				local letters = utf8.len(line.text) :: number
				if letters > 60 then error(`{name}: "{line.text}" is too long`) end
				-- a short cry needs no reading time
				if letters > 12 and shown < math.max(1.6, letters * 0.05) then error(`{name}: "{line.text}" is gone after {shown} s`) end
			end
		end)
	end)

	t.test("menu parts unlock one after the other at real quests", function()
		local unlocks = Story.unlocks
		local last = 1
		for _, key in { "upgrades", "shop", "collection", "missions", "gem" } do
			t.expect.truthy(unlocks[key] > last)
			last = unlocks[key]
		end
		t.expect.truthy(last <= #Story.quests)
		-- the quest that needs a button must not start before the button is there
		for index, quest in Story.quests do
			if quest.metric == "upgrades" then t.expect.truthy(unlocks.upgrades <= index) end
			if quest.metric == "tool" then t.expect.truthy(unlocks.shop <= index) end
		end
	end)

	t.test("nobody talks about Grandma as if she were gone", function()
		for _, quest in Story.quests do
			for _, line in quest.lines do
				t.expect.falsy(string.find(line.text, "wäre so stolz", 1, true))
				t.expect.falsy(string.find(line.text, "1962", 1, true))
			end
		end
	end)
end
