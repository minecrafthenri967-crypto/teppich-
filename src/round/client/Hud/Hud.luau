--!strict
-- Hud: everything that is always on the screen. One canvas in logical pixels (a 1500 x 820 design) is scaled to the
-- device, so all positions here are the same on a phone and on a big monitor:
--   top left: money, gems, Opa's task   top middle: how much of the mountain is done   right: menu buttons
--   bottom middle: the cleaning tracker (on touch screens below the mountain)
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage.Shared

local Economy = require(Shared.Economy)
local Extras = require(Shared.Config.Extras)
local Format = require(Shared.Format)
local Map = require(Shared.Config.Map1)
local Net = require(Shared.Net)
local Story = require(Shared.Config.Story)
local Types = require(Shared.Types)
local Juice = require(script.Parent.Juice)
local Ui = require(script.Parent.Ui)
local Sfx = require(script.Parent.Parent.Wipe.Sfx)
local Windows = require(script.Parent.Windows)

local Hud = {}
local controls: Frame?

-- the layer for everything around the carpet (tracker, prompts, guide card)
function Hud.getControls(): Frame
	assert(controls, "Start the Hud before the carpet controls")
	return controls
end

-- A big word that slams into the middle, throws sparks and floats away.
function Hud.praise(value: string, color: Color3)
	local parent = controls
	if not parent then return end
	local label = Ui.text(parent, value, UDim2.fromScale(0.5, 0.4), UDim2.fromOffset(680, 104), 82, color)
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.ZIndex = 4
	label.Rotation = math.random(-7, 7)
	local stroke = label:FindFirstChildOfClass("UIStroke")
	Ui.pop(label, 2.1)
	task.delay(0.1, function()
		if not label.Parent then return end
		Juice.burst(label, { "glint", "star" }, 10, 130, nil, 34)
	end)
	task.delay(0.8, function()
		local target = if GuiService.ReducedMotionEnabled then label.Position else UDim2.fromScale(0.5, 0.33)
		TweenService:Create(label, TweenInfo.new(0.35), { TextTransparency = 1, Position = target }):Play()
		if stroke then TweenService:Create(stroke, TweenInfo.new(0.35), { Transparency = 1 }):Play() end
		task.wait(0.4)
		label:Destroy()
	end)
end

-- how many upgrades the player could buy right now
local function countUpgrades(state: Types.RunSnapshot): number
	if state.finished then return 0 end
	local count = 0
	for target, list in Map.upgrades do
		local machine = state.helpers[target]
		if machine and machine.count < 1 then continue end
		for _, def in list do
			local level = state.levels[target][def.id]
			if level < def.maxLevel and state.money >= Economy.upgradePrice(def, level) then count += 1 end
		end
	end
	return count
end

-- One currency: a dark pill with sticker, number and plus button. Returns the number, the row, its sticker and the button.
local function purse(parent: Instance, name: string, iconName: string, onPlus: () -> ()): (TextLabel, Frame, ImageLabel, TextButton)
	local row = Ui.frame(parent, UDim2.new(), UDim2.fromOffset(0, 56))
	row.BackgroundTransparency, row.BackgroundColor3 = 0.18, Ui.colors.glass[1]
	Ui.round(row, 14)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)
	pad.Parent = row
	row.Name, row.AutomaticSize = name, Enum.AutomaticSize.X
	local list = Instance.new("UIListLayout")
	list.FillDirection, list.VerticalAlignment, list.Padding = Enum.FillDirection.Horizontal, Enum.VerticalAlignment.Center, UDim.new(0, 8)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = row
	local holder = Ui.frame(row, UDim2.new(), UDim2.fromOffset(46, 56)) -- the list must not feel it when the sticker jumps
	local icon = Juice.image(holder, iconName, UDim2.fromScale(0.5, 0.5), 48)
	local value = Ui.text(row, "0", UDim2.new(), UDim2.fromOffset(0, 50), 34)
	value.TextScaled, value.TextWrapped, value.TextSize = false, false, 34
	local stroke = value:FindFirstChildOfClass("UIStroke")
	if stroke then stroke:Destroy() end
	value.AutomaticSize, value.LayoutOrder = Enum.AutomaticSize.X, 1
	local plus = Ui.button(row, UDim2.new(), UDim2.fromOffset(38, 38), "grey", nil, "glyph:plus")
	if plus.icon then plus.icon.Size = UDim2.fromOffset(26, 26) end
	plus.button.LayoutOrder = 2
	plus.button.Activated:Connect(onPlus)
	return value, row, icon, plus.button
end

local POINT_SECONDS = 20
-- An arrow that hops next to a new menu button until it is used once, or for a moment. The first person view locks the mouse, so with
-- a keyboard it also names the key.
local function pointAt(button: GuiButton, key: string): Frame
	local sign = Ui.frame(button, UDim2.new(0, -20, 0.5, 0), UDim2.fromOffset(250, 90))
	sign.AnchorPoint = Vector2.new(1, 0.5)
	local arrow = Ui.glyph(sign, "upgrades", UDim2.new(1, -45, 0.5, 0), 84, Ui.accent)
	arrow.AnchorPoint = Vector2.new(0.5, 0.5)
	arrow.Rotation = 90 -- the icon points up
	if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
		local card, face = Ui.card(sign, UDim2.new(0, 0, 0.5, -30), UDim2.fromOffset(156, 60), "green")
		card.Name = "Key"
		Ui.text(face, `Drück {key}`, UDim2.fromOffset(8, 4), UDim2.new(1, -16, 1, -8), 32)
	end
	if not GuiService.ReducedMotionEnabled then
		TweenService:Create(sign, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, -1, true), { Position = UDim2.new(0, -44, 0.5, 0) }):Play()
	end
	button.Activated:Once(function() sign:Destroy() end)
	task.delay(POINT_SECONDS, sign.Destroy, sign)
	return sign
end

function Hud.start()
	if controls then return end
	local player = Players.LocalPlayer
	local gui = player:WaitForChild("PlayerGui"):WaitForChild("CarpetGameHUD") :: ScreenGui
	local root = Ui.frame(nil, UDim2.new(), UDim2.fromScale(1, 1))
	root.Name = "HUD"
	local canvasScale = Instance.new("UIScale")
	canvasScale.Name = "CanvasScale"
	canvasScale.Parent = root
	local layer = Ui.frame(root, UDim2.new(), UDim2.fromScale(1, 1))
	layer.Name = "CarpetControls"
	layer.ZIndex = 2
	controls = layer
	local windows = Windows.new(root, function(open) layer:SetAttribute("PanelOpen", open) end)

	-- top left
	local wallet = Ui.frame(root, UDim2.new(), UDim2.fromOffset(480, 60))
	wallet.Name = "Wallet"
	local purses = Instance.new("UIListLayout")
	purses.Padding, purses.SortOrder = UDim.new(0, 8), Enum.SortOrder.LayoutOrder
	purses.Parent = wallet
	local money, _, moneyIcon, moneyPlus = purse(wallet, "Money", "money", windows.shop)
	local gems, gemRow, gemIcon, gemPlus = purse(wallet, "Gems", "gem", windows.gems)
	gemRow.LayoutOrder = 1

	-- top middle: how much of the mountain is done, and what the last sale added
	local goal, goalFace = Ui.card(root, UDim2.new(0.5, 0, 0, 0), UDim2.fromOffset(400, 116), "glass")
	goal.Name = "Goal"
	goal.AnchorPoint = Vector2.new(0.5, 0)
	local goalText = Ui.text(goalFace, "", UDim2.fromOffset(16, 2), UDim2.new(1, -32, 0, 66), 54, Ui.white)
	local _, goalFill = Ui.bar(goalFace, UDim2.fromOffset(22, 72), UDim2.new(1, -44, 0, 9), "orange")
	Ui.text(goalFace, "vom Teppichberg geschafft", UDim2.fromOffset(16, 86), UDim2.new(1, -32, 0, 24), 18, Ui.soft)
	local gain, gainFace = Ui.card(goal, UDim2.new(1, -18, 0, 12), UDim2.fromOffset(134, 42), "yellow", 21)
	gain.Visible = false
	local gainText = Ui.text(gainFace, "", UDim2.fromOffset(10, 3), UDim2.new(1, -20, 1, -6), 27)
	local gainId = 0
	local function showGain(share: number)
		if share <= 0 then return end
		gainId += 1
		local mine = gainId
		gainText.Text = "+" .. Format.percent(share)
		Ui.pop(gain, 0.3)
		Juice.bump(goalText, 1.12)
		task.delay(2.4, function()
			if gainId == mine then gain.Visible = false end
		end)
	end

	-- right: menu
	local menu = Ui.frame(root, UDim2.new(1, -14, 0.5, -30), UDim2.fromOffset(98, 510))
	menu.Name = "Menu"
	menu.AnchorPoint = Vector2.new(1, 0.5)
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 12)
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = menu
	local hotkeys = Instance.new("InputContext")
	hotkeys.Name = "HudHotkeys"
	local keycaps: { GuiObject } = {}
	local badges: { [string]: (number) -> () } = {}
	-- the menu appears bit by bit (Story.unlocks); what is still locked is hidden and its key does nothing
	local locked: { [string]: { GuiObject } } = { gems = { gemRow }, shop = { moneyPlus }, gem = { gemPlus } }
	local pointers: { [string]: Frame } = {}
	local caps: { [string]: string } = {}
	for i, entry in {
		{ key = "upgrades", name = "Verbessern", color = "yellow", open = windows.upgrades, code = Enum.KeyCode.Q, cap = "Q", pad = Enum.KeyCode.DPadUp },
		{ key = "shop", name = "Shop", color = "orange", open = windows.shop, code = Enum.KeyCode.B, cap = "B", pad = Enum.KeyCode.DPadRight },
		{ key = "missions", name = "Missionen", color = "blue", open = windows.missions, code = Enum.KeyCode.M, cap = "M", pad = Enum.KeyCode.DPadDown },
		{ key = "collection", name = "Sammlung", color = "teal", open = windows.collection, code = Enum.KeyCode.C, cap = "C", pad = Enum.KeyCode.DPadLeft },
		{ key = "gem", name = "Diamanten", color = "purple", open = windows.gems, code = Enum.KeyCode.G, cap = "G", pad = Enum.KeyCode.ButtonY },
	} do
		local button = Ui.button(menu, UDim2.new(), UDim2.fromOffset(98, 90), "glass", nil, "glyph:" .. entry.key)
		button.button.Name, button.button.LayoutOrder = entry.key, i
		if button.icon then button.icon.Size, button.icon.Position = UDim2.fromOffset(40, 40), UDim2.new(0.5, 0, 0.5, -11) end
		Ui.text(button.face, entry.name, UDim2.new(0, 3, 1, -30), UDim2.new(1, -6, 0, 22), 14)
		button.button.Activated:Connect(entry.open)
		local cap, capFace = Ui.card(button.button, UDim2.fromOffset(-12, -8), UDim2.fromOffset(30, 30), "white", 8)
		Ui.text(capFace, entry.cap, UDim2.fromOffset(2, 1), UDim2.new(1, -4, 1, -2), 19)
		table.insert(keycaps, cap)
		local badge, badgeFace = Ui.card(button.button, UDim2.new(1, -6, 0, 4), UDim2.fromOffset(34, 34), "yellow", 17)
		badge.AnchorPoint = Vector2.new(0.5, 0.5)
		local number = Ui.text(badgeFace, "", UDim2.fromOffset(2, 1), UDim2.new(1, -4, 1, -2), 23, Ui.white)
		badge.Visible = false
		Juice.animate(badge, function(t) badge.Rotation = if t % 2.4 < 0.5 then math.sin(t * 40) * 14 else 0 end) -- something is waiting here
		local shown = 0
		badges[entry.key] = function(count)
			number.Text = if count > 99 then "99" else tostring(count)
			if count > 0 and shown == 0 then Ui.pop(badge, 0.2) end
			badge.Visible = count > 0
			shown = count
		end
		local action = Instance.new("InputAction")
		action.Name = entry.key
		for _, code in { entry.code, entry.pad } do
			local binding = Instance.new("InputBinding")
			binding.KeyCode = code
			binding.Parent = action
		end
		action.Pressed:Connect(function()
			if locked[entry.key] or player:GetAttribute("Cutscene") == true or UserInputService:GetFocusedTextBox() then return end
			if pointers[entry.key] then pointers[entry.key]:Destroy() end
			entry.open()
		end)
		action.Parent = hotkeys
		caps[entry.key] = entry.cap
		local parts = locked[entry.key] or {}
		table.insert(parts, 1, button.button)
		locked[entry.key] = parts
	end
	-- the flying carpet (shop): its own button next to the menu
	local fly = Ui.button(root, UDim2.new(), UDim2.fromOffset(98, 90), "glass", nil, "glyph:ride")
	fly.button.Name, fly.button.AnchorPoint = "Fly", Vector2.new(1, 0)
	if fly.icon then fly.icon.Size, fly.icon.Position = UDim2.fromOffset(44, 44), UDim2.new(0.5, 0, 0.5, -11) end
	local flyText = Ui.text(fly.face, "", UDim2.new(0, 3, 1, -30), UDim2.new(1, -6, 0, 22), 14)
	local flyCap, flyCapFace = Ui.card(fly.button, UDim2.fromOffset(-12, -8), UDim2.fromOffset(30, 30), "white", 8)
	Ui.text(flyCapFace, "V", UDim2.fromOffset(2, 1), UDim2.new(1, -4, 1, -2), 19)
	table.insert(keycaps, flyCap)
	local function toggleRide()
		if player:GetAttribute("Pass_flyingRug") == true and player:GetAttribute("Cutscene") ~= true and not UserInputService:GetFocusedTextBox() then Net.get("RideRug"):FireServer() end
	end
	fly.button.Activated:Connect(toggleRide)
	local rideAction = Instance.new("InputAction")
	rideAction.Name = "Fly"
	for _, code in { Enum.KeyCode.V, Enum.KeyCode.ButtonR3 } do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = code
		binding.Parent = rideAction
	end
	rideAction.Pressed:Connect(toggleRide)
	rideAction.Parent = hotkeys
	local function showFly()
		fly.button.Visible = player:GetAttribute("Pass_flyingRug") == true
		flyText.Text = if player:GetAttribute("Riding") then "Absteigen" else "Fliegen"
		fly.setColor(if player:GetAttribute("Riding") then "yellow" else "glass")
	end
	for _, name in { "Pass_flyingRug", "Riding" } do player:GetAttributeChangedSignal(name):Connect(showFly) end
	showFly()
	-- the workbench opens its window
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt.Parent and prompt.Parent.Name == "BenchPrompt" then windows.workbench() end
	end)
	hotkeys.Parent = ReplicatedStorage
	for _, parts in locked do
		for _, part in parts do part.Visible = false end
	end
	-- quiet: at the start of a visit everything that was already earned is simply there
	local function unlock(questIndex: number, quiet: boolean)
		for key, from in Story.unlocks do
			local parts = locked[key]
			if not parts or questIndex < from then continue end
			locked[key] = nil
			for _, part in parts do
				part.Visible = true
				if not quiet then Ui.pop(part, 0.1) end
			end
			local first = parts[1]
			if quiet or first.Parent ~= menu or not first:IsA("GuiButton") then continue end
			for _, older in pointers do older:Destroy() end -- only the newest button is pointed at
			pointers[key] = pointAt(first, caps[key])
		end
	end
	local mouseHint = Ui.text(root, "Strg: Mauszeiger", UDim2.new(1, -14, 1, -12), UDim2.fromOffset(190, 24), 18, Ui.white, Enum.TextXAlignment.Right)
	mouseHint.AnchorPoint = Vector2.new(1, 1)
	mouseHint.Name = "MouseHint"

	-- the sale: the money rolls up, bursts and flies into the wallet
	local toast = Ui.frame(root, UDim2.fromScale(0.5, 0.6), UDim2.fromOffset(640, 130))
	toast.Name = "Sale"
	toast.AnchorPoint = Vector2.new(0.5, 0.5)
	toast.Visible = false
	local toastIcon = Juice.image(toast, "money", UDim2.fromScale(0.5, 0), 120)
	local toastMoney = Ui.text(toast, "", UDim2.fromOffset(0, 34), UDim2.new(1, 0, 0, 80), 74, Ui.white)
	local toastText = Ui.text(toast, "", UDim2.fromOffset(0, 108), UDim2.new(1, 0, 0, 34), 27, Ui.white)
	local toastId = 0
	local function showToast(first: string, second: string, color: string, iconName: string)
		toastId += 1
		local mine = toastId
		Ui.burn(toastMoney, color)
		Ui.setIcon(toastIcon, iconName)
		toastMoney.Text, toastText.Text = first, second
		Ui.pop(toast, 0.2)
		task.delay(2, function()
			if toastId == mine then toast.Visible = false end
		end)
	end
	-- coins or gems leave a place on the screen and land in the wallet, every one with a higher note
	local function collect(iconName: string, from: GuiObject, target: ImageLabel, count: number)
		Juice.fly(iconName, from, target, count, function(i)
			Juice.bump(target, 1.35)
			Sfx.play("star", 0.12, 1 + i * 0.07)
			if i == count then Juice.burst(target, { "glint" }, 10, 70) end
		end)
	end

	-- the clock of an express order; it stays above Roblox' list of players, which covers everything below
	local clock, clockFace = Ui.card(root, UDim2.new(1, -20, 0, 4), UDim2.fromOffset(160, 46), "pink")
	clock.Name = "Express"
	clock.AnchorPoint = Vector2.new(1, 0)
	clock.Visible = false
	Ui.icon(clock, "bolt", UDim2.fromOffset(-20, -10), 64)
	local clockText = Ui.text(clockFace, "", UDim2.fromOffset(44, 3), UDim2.new(1, -52, 1, -6), 32, Ui.white)

	local function layout()
		local size = gui.AbsoluteSize
		if size.X < 50 then return end
		local portrait = size.X < size.Y
		local s = math.clamp(if portrait then size.X / 700 else math.min(size.X / 1500, size.Y / 860), 0.36, 1.6)
		canvasScale.Scale = s
		root.Size = UDim2.fromScale(1 / s, 1 / s)
		-- below Roblox' own buttons at the top left; the middle may use the full height
		local inset = GuiService.TopbarInset.Max.Y
		local left = math.max(12, inset / s + 6)
		wallet.Position = UDim2.fromOffset(12, left)
		-- wide screens: one below the other, or a rich player's wallet runs into the cleaning tracker
		purses.FillDirection = if portrait then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
		goal.Position = UDim2.new(0.5, 0, 0, if portrait then left + 66 else 10)
		layer:SetAttribute("QuestTop", if portrait then left + 350 else left + 134)
		local keyboard = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		layer:SetAttribute("StepTop", if portrait then left + 192 else 134)
		layer:SetAttribute("StepsBelow", not touch and not portrait) -- the thumbs need the lower edge
		fly.button.Position = if portrait then UDim2.new(1, -134, 0, left + 344) elseif touch then UDim2.new(1, -134, 0, 76) else UDim2.new(1, -134, 0.5, 129) -- below Roblox' list of players
		menu.AnchorPoint = if touch then Vector2.new(1, 0) else Vector2.new(1, 0.5)
		menu.Position = if touch then UDim2.new(1, -22, 0, if portrait then left + 344 else 76) else UDim2.new(1, -20, 0.5, -30)
		clock.Position = UDim2.new(1, -20, 0, if portrait then left else 4)
		for _, cap in keycaps do cap.Visible = keyboard end
		mouseHint.Visible = keyboard
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(layout)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(layout)
	root.Parent = gui
	layout()

	-- data
	local lastMoney, lastGems = 0, nil :: number?
	local mountain = 1_000_000
	Net.get("State").OnClientEvent:Connect(function(state: Types.RunSnapshot)
		Juice.count(money, state.money, function(n) return "$" .. Format.money(n) end)
		if state.money > lastMoney * 1.2 + 1 then Juice.bump(moneyIcon, 1.3) end
		lastMoney, mountain = state.money, state.goal
		goalText.Text = Format.percent(state.carpets / state.goal)
		goalFill(state.carpets / state.goal)
		badges.upgrades(countUpgrades(state))
		windows.update(state)
	end)
	local visited = false
	Net.get("Meta").OnClientEvent:Connect(function(meta: Types.Meta)
		unlock(if meta.quest then meta.quest.index else math.huge, not visited)
		visited = true
		Juice.count(gems, meta.gems, Format.count)
		if lastGems and meta.gems > lastGems and player:GetAttribute("Cutscene") ~= true then
			collect("gem", layer, gemIcon, math.min(meta.gems - lastGems, 10))
		end
		lastGems = meta.gems
		local claims = 0
		for i, mission in Extras.missionsOfDay(meta.missionDay) do
			local state = meta.missions[i]
			if state and not state.claimed and state.value >= mission.target then claims += 1 end
		end
		badges.missions(claims)
		local affordable = 0
		for _, def in Extras.gemUpgrades do
			local level = meta.gemLevels[def.id] or 0
			if level < def.maxLevel and meta.gems >= Extras.gemPrice(def, level) then affordable += 1 end
		end
		badges.gem(affordable)
		windows.updateMeta(meta)
	end)
	Net.get("Reward").OnClientEvent:Connect(function(amount: number, carpets: number, rolls: number, together: number?)
		local bonus = together ~= nil and together > 0
		showToast("", if bonus then `Zusammen verkauft: +{math.round(Extras.together.share * 100)} %` elseif rolls > 1 then `{rolls} Teppiche verkauft!` else "Teppich verkauft!", "green", "money")
		Juice.count(toastMoney, amount, function(n) return "+$" .. Format.money(n) end, 0)
		Juice.burst(toast, { "sell", "money" }, 12, 170, nil, 44)
		showGain(carpets / mountain)
		task.wait(0.45)
		collect("sell", toast, moneyIcon, 8)
	end)
	local function discovered()
		local value = player:GetAttribute("CarpetDiscovered")
		windows.setDiscovered(if type(value) == "string" then value else "")
	end
	player:GetAttributeChangedSignal("CarpetDiscovered"):Connect(discovered)
	discovered()
	player:GetAttributeChangedSignal("CarpetLastDiscovery"):Connect(function()
		local name = player:GetAttribute("CarpetLastDiscovery")
		if type(name) ~= "string" then return end
		task.wait(0.1) -- into the sale toast that comes with it
		toastText.Text = `Neu in der Sammlung: {Windows.rugName(name)}`
	end)

	-- the clocks
	local nextTick, lastSecond = 0, 0
	RunService.Heartbeat:Connect(function()
		local now = workspace:GetServerTimeNow()
		if now < nextTick then return end
		nextTick = now + 0.1
		local ends = player:GetAttribute("ExpressEndsAt")
		if type(ends) == "number" and ends > now then
			local seconds = math.ceil(ends - now)
			clockText.Text = string.format("%d:%02d", seconds // 60, seconds % 60)
			if seconds ~= lastSecond and seconds <= 10 then Juice.bump(clock, 1.18) end
			lastSecond = seconds
			if not clock.Visible then Ui.pop(clock) end
			Ui.recolor(clock, if seconds <= 10 then "red" else "pink")
		else
			clock.Visible = false
		end
	end)
end

return Hud
