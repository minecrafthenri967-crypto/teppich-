--!strict
-- StoryView: tells the story. The opening film for new players, everybody's lines per quest, the decorations a quest
-- unlocks, the golden minute, and the finale with the new-mountain choice. Sounds and music: World/Sounds.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Extras = require(Shared.Config.Extras)
local Finds = require(Shared.Config.Finds)
local Format = require(Shared.Format)
local Net = require(Shared.Net)
local Story = require(Shared.Config.Story)
local Texts = require(Shared.Texts) :: any
local Types = require(Shared.Types)
local HudFolder = script.Parent.Parent.Hud
local Ui = require(HudFolder.Ui)
local QuestCard = require(HudFolder.QuestCard)
local Juice = require(HudFolder.Juice)
local Dialogue = require(script.Parent.Dialogue)
local Film = require(script.Parent.Film)
local FilmFinale = require(script.Parent.FilmFinale)
local FilmIntro = require(script.Parent.FilmIntro)
local Mood = require(script.Parent.Mood)
local Puppet = require(script.Parent.Puppet)
local Surprises = require(script.Parent.Surprises)

local player = Players.LocalPlayer
local gui = player:WaitForChild("PlayerGui"):WaitForChild("CarpetGameHUD") :: ScreenGui
local root = gui:WaitForChild("HUD") :: Frame
local controls = root:WaitForChild("CarpetControls") :: Frame
if not game:IsLoaded() then game.Loaded:Wait() end
local card = QuestCard.new(root, controls)
Surprises.start(card.banner)

---------------------------------------------------------------------------------------------------- characters

local cast: { [string]: Puppet.Puppet } = {} -- everybody who is in the yard right now, by the name in the story
local opa = Puppet.new(workspace:WaitForChild("Opa") :: Model)
local oma = Puppet.new(workspace:WaitForChild("Oma") :: Model)
cast.Opa, cast.Oma = opa, oma
Dialogue.onSpeak = function(who: string, seconds: number, mood: string?)
	local speaker = cast[who]
	if speaker then speaker:talk(seconds, mood) end
end

-- Grandpa and Grandma turn towards a player who is near
local finaleRunning = false -- the finale shows everything until the next mountain starts
RunService.Heartbeat:Connect(function(dt)
	local camera = workspace.CurrentCamera
	for _, one in cast do one:fade(if player:GetAttribute("Cutscene") ~= true and camera then camera.CFrame.Position else nil) end
	local character = player.Character
	local body = character and character:FindFirstChild("HumanoidRootPart")
	if not body or not body:IsA("BasePart") or finaleRunning or player:GetAttribute("Cutscene") then return end
	for _, one in { { who = opa, range = 45 }, { who = oma, range = 24 } } do
		local root = one.who.root
		local delta = (body.Position - root.Position) * Vector3.new(1, 0, 1)
		if delta.Magnitude > 1 then
			local wanted = if delta.Magnitude < one.range then CFrame.lookAt(root.Position, root.Position + delta) else one.who.home
			root.CFrame = root.CFrame:Lerp(wanted, math.min(1, dt * 3))
		end
	end
end)

---------------------------------------------------------------------------------------------------- decorations

local stageRoot = workspace:WaitForChild("StoryStages")
local stageFolders: { [number]: Instance } = {}
for i = 1, 6 do
	local folder = stageRoot:WaitForChild(`Stage{i}`)
	stageFolders[i] = folder
	folder.Parent = nil -- hidden until the story reaches it (only on this client)
end
local function showStages(questIndex: number)
	if finaleRunning then questIndex = math.huge end
	for index, quest in Story.quests do
		if quest.stage and stageFolders[quest.stage] then
			local folder = stageFolders[quest.stage]
			local visible = index < questIndex
			if visible and folder.Parent == nil then
				folder.Parent = stageRoot
				for who, speaker in Story.speakers do
					local guest = folder:FindFirstChild(speaker.model)
					if guest and guest:IsA("Model") and not cast[who] then cast[who] = Puppet.new(guest) end
				end
			elseif not visible and folder.Parent ~= nil then
				folder.Parent = nil
			end
		end
	end
end

---------------------------------------------------------------------------------------------------- arrival

-- the first moments on the server: new players see the film, everybody else is greeted
local arrived = false
local function arrive(meta: Types.Meta)
	-- a video ad may still cover the game; the device reports when the player can really see it
	local patience = os.clock() + 40
	while player:GetAttribute("Loaded") ~= true and os.clock() < patience do task.wait(0.05) end
	while player.Presence ~= Enum.PlayerPresence.Connected and os.clock() < patience do task.wait(0.1) end
	local character = player.Character or player.CharacterAdded:Wait()
	character:WaitForChild("HumanoidRootPart", 10)
	if not meta.introSeen then
		FilmIntro.play(opa, oma)
		Net.get("IntroSeen"):FireServer()
		return -- the tutorial (World/Guide) takes over
	end
	Film.openCurtain()
	local quest = meta.quest and Story.quests[meta.quest.index]
	local away = player:GetAttribute("AwayMoney")
	if type(away) == "number" then
		card.banner("WILLKOMMEN ZURÜCK!", `Deine Maschinen haben weitergemacht: +${Format.money(away)}`, 3.2, "green", "money")
		task.wait(1.5)
	end
	Dialogue.say({ { who = "Opa", mood = "hello", text = if quest then `Da bist du ja. Nächster Job: {quest.title}.` else "Zurück? Der Berg hat dich vermisst." } })
end

---------------------------------------------------------------------------------------------------- finale

local again: Ui.Button? = nil
local lastElapsed = 0

-- the choice after the finale; whoever wants to look around first gets a button (N) that asks again
local askForMountain: (number) -> ()
function askForMountain(elapsed: number)
	lastElapsed = elapsed
	if again then again.button.Visible = false end
	controls:SetAttribute("PanelOpen", true)
	QuestCard.finished(root, elapsed, function(yes)
		controls:SetAttribute("PanelOpen", false)
		if yes then
			finaleRunning = false
			FilmFinale.stop(opa, oma)
			Net.get("NewMountain"):FireServer()
			Dialogue.say({ { who = "Opa", mood = "gasp", text = "Äh. Da kommen drei Lastwagen. Noch ein Berg. Du weißt ja, wie es geht." } })
			return
		end
		if not again then
			local button = Ui.button(root, UDim2.new(0.5, 0, 1, -28), UDim2.fromOffset(320, 74), "green", "Neuer Berg!", "mountain", 30)
			button.button.AnchorPoint = Vector2.new(0.5, 1)
			again = button
			local function ask()
				if button.button.Visible and controls:GetAttribute("PanelOpen") ~= true then askForMountain(lastElapsed) end
			end
			button.button.Activated:Connect(ask)
			local context, action, binding = Instance.new("InputContext"), Instance.new("InputAction"), Instance.new("InputBinding")
			context.Name = "NewMountainControls"
			binding.KeyCode = Enum.KeyCode.N
			binding.Parent = action
			action.Pressed:Connect(ask)
			action.Parent = context
			context.Parent = game:GetService("ReplicatedStorage")
		end
		local offer = again :: Ui.Button
		if offer.caption then offer.caption.Text = if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then "Neuer Berg! [N]" else "Neuer Berg!" end
		offer.button.Visible = true
	end)
end

local function finale(elapsed: number)
	if finaleRunning then return end
	finaleRunning = true
	showStages(math.huge)
	Dialogue.interrupt()
	FilmFinale.play(opa, oma)
	askForMountain(elapsed)
end

---------------------------------------------------------------------------------------------------- server messages

local lastMeta: Types.Meta? = nil
local lastState: Types.RunSnapshot? = nil
local finaleShown, lastShown = false, false
local function announceLast()
	while not arrived do task.wait(0.2) end
	card.banner("DER LETZTE TEPPICH!", "Er liegt am Fuß des Berges. Putz ihn gründlich.", 3.2, "red", "ring")
	Dialogue.interrupt()
	Dialogue.say({ { who = "Opa", mood = "gasp", text = "Da. Der rote. Das ist er." }, { who = "Opa", mood = "nervous", text = "Den machst du. Von Hand. Ich kann gar nicht hinsehen." } })
end
Net.get("State").OnClientEvent:Connect(function(state: Types.RunSnapshot)
	local before = lastState
	lastState = state
	card.last(state.last)
	-- from the state and not from an event of its own: whoever comes back to a finished mountain gets the finale, too, and
	-- with it the way to the next one
	if not state.finished then
		finaleShown = false
	elseif not finaleShown then
		finaleShown = true
		task.spawn(function()
			while not arrived do task.wait(0.2) end -- the curtain and the greeting come first
			finale(state.elapsed)
		end)
	end
	if not state.last then
		lastShown = false
	elseif not lastShown then
		lastShown = true
		task.spawn(announceLast)
	end
	if before and state.toolId ~= before.toolId and state.carpets >= before.carpets then
		card.banner("NEUES WERKZEUG!", Texts["tool_" .. state.toolId], 2.2, "orange", state.toolId)
	end
	for id, machine in state.helpers do
		if before and before.helpers[id].count == 0 and machine.count > 0 then
			card.banner("NEUE MASCHINE!", Texts["helper_" .. id], 2.2, "blue", id)
		end
	end
	-- after the story the card shows what comes next anyway
	if lastMeta and not lastMeta.quest and player:GetAttribute("Cutscene") ~= true then card.goal(state) end
end)
local first = true
Net.get("Meta").OnClientEvent:Connect(function(meta: Types.Meta)
	local index = if meta.quest then meta.quest.index else #Story.quests + 1
	Mood.set(meta.prestige, if lastMeta then 5 else 0) -- a new mountain, a new time of day
	lastMeta = meta
	if player:GetAttribute("Cutscene") ~= true then card.update(meta) end
	showStages(index)
	if first then
		first = false
		task.spawn(function()
			arrive(meta)
			arrived = true
		end)
		if not meta.saving then warn("Dieser Test speichert keinen Fortschritt (Studio ohne API-Zugriff).") end
	end
end)

Net.get("QuestDone").OnClientEvent:Connect(function(index: number, money: number, gems: number, silent: boolean?)
	local metric = Story.quests[index].metric
	if not silent and metric ~= "tool" and not string.find(metric, "^helper:") then -- a purchase has its own announcement
		Juice.confetti(if index == 1 then 80 else 24)
		card.banner(if index == 1 then "DEIN ERSTER TEPPICH!" else "AUFGABE GESCHAFFT!", (if money > 0 then `+${Format.money(money)}   ` else "") .. `+{gems} Diamanten`, 2.2, "green", "trophy")
	end
	if not silent then opa:gesture("cheer") end
	showStages(index + 1) -- a guest has to stand there before he speaks
	local following = Story.quests[index + 1]
	Dialogue.interrupt() -- the old task is done, its lines would only confuse
	if following then Dialogue.say(following.lines) end
end)
-- a rare carpet from the mountain is announced loudly
player:GetAttributeChangedSignal("CarpetRarity"):Connect(function()
	local rare = (Extras.rarities :: any)[player:GetAttribute("CarpetRarity") or ""]
	if not rare then return end
	card.banner(rare.name .. "!", `Bringt {rare.mult}x so viel Geld und +{rare.gems} Diamanten`, 2.2, "yellow", "prestige")
end)
-- something lay under the mud
Net.get("Found").OnClientEvent:Connect(function(id: string, money: number, gems: number)
	for _, find in Finds.list do
		if find.id ~= id or gems == 0 then continue end -- a known thing only jumps out of the mud (StepFx.found)
		local known: { [string]: boolean } = if lastMeta then lastMeta.finds else {}
		local n = if known[id] then 0 else 1 -- the new list may already be here
		for _ in known do n += 1 end
		card.banner(find.name, `+${Format.money(money)}   +{gems} Diamanten   Neu: {n} / {#Finds.list}`, 2.2, "purple", id)
		Dialogue.say({ { who = "Opa", text = find.text, mood = "laugh" } })
	end
end)
Net.get("RareFound").OnClientEvent:Connect(function(who: string, rarity: string)
	card.banner((Extras.rarities :: any)[rarity].name .. "!", `{who} hat ihn gerade gefunden`, 3, "pink", "collection")
end)

---------------------------------------------------------------------------------------------------- the golden minute

local tint = Instance.new("ColorCorrectionEffect")
tint.Name = "EventTint"
tint.Parent = Lighting
local goldenEndsAt = 0

task.spawn(function()
	while true do
		local left = math.ceil(goldenEndsAt - workspace:GetServerTimeNow())
		card.event(if left > 0 and player:GetAttribute("Cutscene") ~= true then `{Extras.golden.title}  {left}` else "")
		task.wait(0.2)
	end
end)

local function showGolden()
	local endsAt = tonumber(player:GetAttribute("GoldenEndsAt")) or 0
	goldenEndsAt = endsAt
	TweenService:Create(tint, TweenInfo.new(0.8), { TintColor = if endsAt > 0 then Color3.fromRGB(255, 232, 170) else Color3.new(1, 1, 1) }):Play()
	if endsAt > 0 then card.banner(Extras.golden.title, Extras.golden.text, 2.8, "yellow", "sell") end
end
player:GetAttributeChangedSignal("GoldenEndsAt"):Connect(showGolden)
if player:GetAttribute("GoldenEndsAt") then showGolden() end
