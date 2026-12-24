--!strict
-- QuestCard: Opa's current task at the top left, the event clock below it, the big announcements and the final choice.
local Shared = game:GetService("ReplicatedStorage").Shared
local Format = require(Shared.Format)
local Economy = require(Shared.Economy)
local Map = require(Shared.Config.Map1)
local Texts = require(Shared.Texts) :: any
local Story = require(Shared.Config.Story)
local Types = require(Shared.Types)
local Juice = require(script.Parent.Juice)
local Ui = require(script.Parent.Ui)

local QuestCard = {}

function QuestCard.new(root: Frame, controls: Instance)
	local card, face = Ui.card(root, UDim2.fromOffset(20, 100), UDim2.fromOffset(372, 104), "glass")
	card.Name = "Quest"
	card.Visible = false
	local face0 = Juice.image(card, "quest", UDim2.fromOffset(48, 52), 82)
	local title = Ui.text(face, "", UDim2.fromOffset(96, 6), UDim2.new(1, -106, 0, 52), 22, nil, Enum.TextXAlignment.Left)
	local track, fill = Ui.bar(face, UDim2.fromOffset(98, 64), UDim2.fromOffset(176, 24), "green")
	local count = Ui.text(track, "", UDim2.fromOffset(4, 1), UDim2.new(1, -8, 1, -2), 18, Ui.white)
	count.ZIndex = 2
	local gem = Ui.icon(face, "gem", UDim2.fromOffset(284, 58), 36)
	local reward = Ui.text(face, "", UDim2.fromOffset(326, 60), UDim2.fromOffset(44, 32), 26, nil, Enum.TextXAlignment.Left)

	local event, eventFace = Ui.card(root, UDim2.fromOffset(20, 206), UDim2.fromOffset(310, 52), "yellow")
	event.Name = "Event"
	event.Visible = false
	Ui.icon(event, "sell", UDim2.fromOffset(4, 4), 44)
	local eventText = Ui.text(eventFace, "", UDim2.fromOffset(52, 3), UDim2.new(1, -62, 1, -6), 27, Ui.white)

	-- the big announcement: a sticker, a word that slams in, a dark strip so it reads over anything
	local banner = Ui.frame(root, UDim2.fromScale(0.5, 0.36), UDim2.fromOffset(900, 150))
	banner.Name = "Banner"
	banner.AnchorPoint = Vector2.new(0.5, 0.5)
	banner.ZIndex = 4 -- below an open window
	banner.Visible = false
	local strip = Ui.frame(banner, UDim2.fromScale(0.5, 0.5), UDim2.new(1, 0, 0, 132))
	strip.AnchorPoint = Vector2.new(0.5, 0.5)
	strip.BackgroundTransparency, strip.BackgroundColor3 = 0, Ui.ink
	local fade = Instance.new("UIGradient")
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.22, 0.2), NumberSequenceKeypoint.new(0.78, 0.2), NumberSequenceKeypoint.new(1, 1),
	})
	fade.Parent = strip
	local hero = Ui.frame(banner, UDim2.new(0.5, 0, 0, -58), UDim2.new())
	hero.ZIndex = 2
	local picture = Juice.image(hero, "star", UDim2.new(), 120)
	Juice.animate(picture, function(t) picture.Rotation = math.sin(t * 3) * 7 end)
	local big = Ui.text(banner, "", UDim2.fromScale(0.5, 0.42), UDim2.new(1, -60, 0, 82), 68, Ui.white)
	big.AnchorPoint, big.ZIndex = Vector2.new(0.5, 0.5), 3
	local small = Ui.text(banner, "", UDim2.fromScale(0.5, 0.79), UDim2.new(1, -90, 0, 38), 31, Ui.white)
	small.AnchorPoint, small.ZIndex = Vector2.new(0.5, 0.5), 3

	-- one after the other: a purchase, the finished task and a rare carpet can come in the same second
	type Show = { text: string, below: string, seconds: number, color: string, icon: string }
	local waiting: { Show } = {}
	local showing = false
	local function run()
		showing = true
		while #waiting > 0 do
			while controls:GetAttribute("PanelOpen") == true do task.wait(0.2) end -- nobody reads it behind a menu
			local show = table.remove(waiting, 1) :: Show
			Ui.burn(big, show.color)
			Ui.setIcon(picture, show.icon)
			big.Text, small.Text = show.text, show.below
			banner.Visible = true
			Ui.pop(picture, 0.05)
			Ui.pop(big, 2.4)
			Ui.pop(small, 0.3)
			task.wait(0.12)
			Juice.wave(picture, Ui.accent, 420)
			task.wait((if #waiting > 0 then math.min(show.seconds, 1.7) else show.seconds) - 0.12)
		end
		banner.Visible = false
		showing = false
	end

	local function place()
		local top = controls:GetAttribute("QuestTop") or 100
		card.Position = UDim2.fromOffset(20, top)
		event.Position = UDim2.fromOffset(20, top + (if card.Visible then 118 else 0))
	end
	controls:GetAttributeChangedSignal("QuestTop"):Connect(place)
	card:GetPropertyChangedSignal("Visible"):Connect(place)
	place()

	local shownIndex, lastValue = 0, 0
	local final = false -- only Grandma's carpet is left: nothing else matters now
	return {
		update = function(meta: Types.Meta)
			local quest = meta.quest
			if not quest or final then return end -- after the story: goal()
			card.Visible = quest.index > 1 -- the tutorial's own card leads through the first one
			if quest.index == 1 then return end
			local def = Story.quests[quest.index]
			local fresh = quest.index ~= shownIndex
			shownIndex = quest.index
			title.Text = def.title
			reward.Text = tostring(def.gems)
			count.Text = `{Format.count(quest.value)} / {Format.count(quest.target)}`
			fill(quest.value / quest.target, fresh)
			if quest.value > lastValue and not fresh then
				Juice.bump(face0, 1.25)
				Juice.burst(track, { "glint" }, 5, 60)
			end
			lastValue = quest.value
			if fresh then Ui.pop(card, 0.3) end
		end,
		-- the story is told, but the mountain is not gone: the next tool or machine that is missing, then the million
		last = function(on: boolean)
			if on == final then return end
			final = on
			shownIndex = 0
			card.Visible = on
			title.Text, count.Text, reward.Text, gem.Visible = "Putz Omas Hochzeitsteppich", "0 / 1", "", not on
			fill(0, true)
			if on then Ui.pop(card, 0.3) end
		end,
		goal = function(state: Types.RunSnapshot)
			if final then return end
			card.Visible = not state.finished
			gem.Visible, reward.Text = false, ""
			local name, price: number? = "Schaffe 1.000.000 Teppiche", nil
			for i, tool in Map.tools do
				local following = Map.tools[i + 1]
				if tool.id == state.toolId and following then name, price = `Nächstes Ziel: {Texts["tool_" .. following.id]}`, following.price end
			end
			for _, def in Map.helpers do
				local cost = Economy.helperPrice(def, 0)
				if state.helpers[def.id].count == 0 and cost < (price or math.huge) then name, price = `Nächstes Ziel: {Texts["helper_" .. def.id]}`, cost end
			end
			title.Text = name
			if price then
				local have = math.min(state.money, price)
				count.Text = `${Format.money(have)} / ${Format.money(price)}`
				fill(have / price, true)
			else
				count.Text = `{Format.count(state.carpets)} / {Format.count(state.goal)}`
				fill(state.carpets / state.goal, true)
			end
		end,
		-- text "" hides the event clock
		event = function(text: string)
			if text ~= "" and not event.Visible then Ui.pop(event) end
			event.Visible = text ~= ""
			eventText.Text = text
		end,
		banner = function(text: string, below: string, seconds: number, color: string?, iconName: string?)
			table.insert(waiting, { text = text, below = below, seconds = seconds, color = color or "yellow", icon = iconName or "star" })
			if #waiting > 4 then table.remove(waiting, 1) end
			if not showing then task.spawn(run) end
		end,
	}
end

-- after the finale: look around or start a new mountain
function QuestCard.finished(root: Frame, elapsed: number, onClose: (again: boolean) -> ())
	local card, face = Ui.card(root, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(660, 390), "paper")
	card.Name = "Finish"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.ZIndex = 8
	card.Active = true
	local crown = Ui.frame(card, UDim2.new(0.5, 0, 0, -70), UDim2.new())
	Juice.image(crown, "prestige", UDim2.new(), 170)
	Ui.burn(Ui.text(card, "GESCHAFFT!", UDim2.fromOffset(20, -4), UDim2.new(1, -40, 0, 74), 66, Ui.white), "yellow")
	local seconds = math.floor(elapsed)
	Ui.text(face, "1.000.000 Teppiche geputzt!", UDim2.fromOffset(30, 78), UDim2.new(1, -60, 0, 44), 34)
	Ui.text(face, string.format("Deine Zeit: %d:%02d:%02d", seconds // 3600, seconds % 3600 // 60, seconds % 60), UDim2.fromOffset(30, 126), UDim2.new(1, -60, 0, 36), 28, Ui.soft)
	Ui.text(face, "Neuer Berg, neue Tageszeit und +50 % Geld für immer. Diamanten und Sammlung bleiben.", UDim2.fromOffset(40, 172), UDim2.new(1, -80, 0, 78), 24)
	local function choice(title: string, x: number, color: string, again: boolean)
		local button = Ui.button(face, UDim2.new(x, 24, 1, -112), UDim2.new(0.5, -48, 0, 88), color, title, nil, 34)
		button.button.Name = title
		button.button.Modal = true
		button.button.Activated:Connect(function()
			card:Destroy()
			onClose(again)
		end)
	end
	choice("Umschauen", 0, "blue", false)
	choice("Neuer Berg!", 0.5, "green", true)
	Ui.pop(card, 0.5)
end

return QuestCard
