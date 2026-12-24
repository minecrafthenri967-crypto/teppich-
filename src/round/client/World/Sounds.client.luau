--!strict
-- Sounds: what happens in the game can be heard - purchases, sales, tasks, rare carpets, the golden minute, the
-- growing yard and the surroundings. Tools, buttons, windows and machines play their own sounds (StepFx, CarpetView,
-- Ui, Windows, WorldView, Washer), and so do the opening film and the story (Film, StoryView).
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local Net = require(Shared.Net)
local Story = require(Shared.Config.Story)
local Types = require(Shared.Types)
local Sfx = require(script.Parent.Parent.Wipe.Sfx)

local player = Players.LocalPlayer
-- the film and the story scenes have their own sounds
local function play(key: string, volume: number, speed: number?)
	if player:GetAttribute("Cutscene") ~= true then Sfx.play(key, volume, speed) end
end

---------------------------------------------------------------------------------------------------- buying and selling

local last: { tool: string, machines: number, levels: number, carpets: number }? = nil
Net.get("State").OnClientEvent:Connect(function(state: Types.RunSnapshot)
	local machines, levels = 0, 0
	for _, list in state.levels do
		for _, level in list do levels += level end
	end
	for _, machine in state.helpers do machines += machine.count end
	local before = last
	last = { tool = state.toolId, machines = machines, levels = levels, carpets = state.carpets }
	if not before then return end -- just joined
	if state.carpets < before.carpets then -- the trucks bring a new mountain
		play("truckHorn", 0.6, 1)
		task.delay(1.3, play, "truckDump", 0.6, 1)
		task.delay(3, play, "avalanche", 0.7, 1)
	elseif state.toolId ~= before.tool or machines > before.machines then
		play("buy", 0.6, 1) -- no fanfare on top: a purchase often finishes a task
	elseif levels > before.levels then
		play("upgrade", 0.55, 1)
	end
end)

local gems, gemLevels = nil :: number?, 0
Net.get("Meta").OnClientEvent:Connect(function(meta: Types.Meta)
	local levels = 0
	for _, level in meta.gemLevels do levels += level end
	if not gems then
		if meta.introSeen then Sfx.music("event", nil) end -- for a new player the music starts with the film
	elseif levels > gemLevels then
		play("upgrade", 0.55, 1)
	elseif meta.gems > gems then
		task.delay(0.7, play, "gems", 0.45, 1) -- after the till or the first notes of a finished task
	end
	gems, gemLevels = meta.gems, levels
end)

Net.get("Reward").OnClientEvent:Connect(function() play("sale", 0.6, 1) end)
-- everybody's sold rolls rattle over the belt of the counter
task.spawn(function()
	workspace:WaitForChild("PayoutStandInteraction").ChildAdded:Connect(function(roll)
		if roll.Name == "SoldCarpet" then Sfx.at("conveyor", roll, 0.6) end
	end)
end)

---------------------------------------------------------------------------------------------------- carpets

player:GetAttributeChangedSignal("CarpetState"):Connect(function()
	if player:GetAttribute("CarpetState") == "carrying" then play("grab", 0.7) end
end)
player:GetAttributeChangedSignal("CarpetRarity"):Connect(function()
	local rarity = player:GetAttribute("CarpetRarity")
	if not rarity then return end
	play("rareFound", 0.7, 1)
	if rarity ~= "gold" then task.delay(0.8, play, "crowdWow", 0.6, 1) end
end)
---------------------------------------------------------------------------------------------------- tasks and the golden minute

Net.get("QuestDone").OnClientEvent:Connect(function(index: number, _: number, _: number, silent: boolean?)
	if not silent then play("questDone", 0.6, 1) end
	local quest = Story.quests[index]
	if not quest or not quest.stage then return end
	task.delay(1.8, play, "buildUp", 0.6, 1) -- something new stands in the yard
	if quest.stage == 4 then task.delay(3.6, play, "cheer", 0.4, 1) end
	if quest.stage == 5 then task.delay(3.6, play, "newsJingle", 0.5, 1) end
end)

player:GetAttributeChangedSignal("GoldenEndsAt"):Connect(function()
	local running = player:GetAttribute("GoldenEndsAt") ~= nil
	Sfx.music("event", if running then "musicGolden" else nil)
	if running then play("eventStart", 0.6, 1) end
end)

---------------------------------------------------------------------------------------------------- surroundings

local yard, hall = Sfx.loop("ambYard", 0), Sfx.loop("ambHall", 0)
yard:Play()
hall:Play()
-- 0 outside, 1 in the hall, in between at the gate
local function indoors(at: Vector3): number
	if math.abs(at.X - 200) > 27 or at.Z > 39 then return 0 end
	return math.clamp((at.Z + 58) / 12, 0, 1)
end
while true do
	local camera = workspace.CurrentCamera
	if camera then
		local inside = indoors(camera.CFrame.Position)
		local share = if player:GetAttribute("Cutscene") == true then 0.5 else 1
		yard.Volume += ((0.45 - 0.37 * inside) * share - yard.Volume) * 0.35
		hall.Volume += (0.4 * inside * share - hall.Volume) * 0.35
	end
	task.wait(0.15)
end
