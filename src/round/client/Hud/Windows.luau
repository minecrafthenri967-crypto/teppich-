--!strict
-- Windows: one window for all menus - upgrades, the workbench (tools), the Robux shop, daily missions, carpet collection and
-- the gem shop. Most are a list of the same rows (icon, title, text, progress, one button); render() refreshes the open one.
local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Catalog = require(Shared.Config.CarpetCatalog)
local Economy = require(Shared.Economy)
local Extras = require(Shared.Config.Extras)
local Finds = require(Shared.Config.Finds)
local Format = require(Shared.Format)
local Map = require(Shared.Config.Map1)
local Net = require(Shared.Net)
local Texts = require(Shared.Texts) :: any
local Types = require(Shared.Types)
local Juice = require(script.Parent.Juice)
local Ui = require(script.Parent.Ui)
local OfferModels = require(script.Parent.Parent.World.OfferModels)
local Sfx = require(script.Parent.Parent.Wipe.Sfx)

local Windows = {}
local WIDTH, HEIGHT = 1000, 700
local WIDE = 1240 -- workbench and shop
local READABLE = 0.68 -- on small screens the window is drawn at least this large

local TITLES: { [string]: string } = {
	hochzeit = "Omas Hochzeitsteppich", pixelherz = "Pixel-Herz", creme_lauefer = "Creme-Läufer", fussballfeld = "Fußballfeld", tierfell = "Kuhfell", jackpot = "Jackpot",
	mondsichel = "Mond", hundepfote = "Pfote", eis = "Eiscreme", edelstein = "Diamant", sonne = "Retro-Sonne", waben = "Waben",
}
function Windows.rugName(key: string): string
	local slug = key:sub(4)
	return TITLES[slug] or (slug:sub(1, 1):upper() .. slug:sub(2))
end

type Row = { title: TextLabel, text: TextLabel, button: Ui.Button, bar: Frame, fill: (number, boolean?) -> (), icon: ImageLabel, card: Frame, stage: number? }

function Windows.new(root: Frame, setOpen: (boolean) -> ())
	local player = Players.LocalPlayer
	local shade = Instance.new("TextButton")
	shade.Name = "Shade"
	shade.Text = ""
	shade.AutoButtonColor = false
	shade.Size = UDim2.fromScale(1, 1)
	shade.BackgroundColor3 = Ui.ink
	shade.BackgroundTransparency = 0.35
	shade.ZIndex = 5
	shade.Modal = true
	shade.Visible = false
	shade.Parent = root

	-- the holder makes the window larger on small screens, the card inside pops
	local holder = Ui.frame(root, UDim2.fromScale(0.5, 0.5), UDim2.new())
	holder.AnchorPoint, holder.ZIndex = Vector2.new(0.5, 0.5), 6
	local zoom = Instance.new("UIScale")
	zoom.Parent = holder
	local card, face = Ui.card(holder, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(WIDTH, HEIGHT), "paper", 22)
	card.Name = "Window"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Active = true
	card.Visible = false
	local title = Ui.text(face, "", UDim2.fromOffset(34, 14), UDim2.new(0.5, 0, 0, 62), 48, nil, Enum.TextXAlignment.Left)
	local below = Ui.text(face, "", UDim2.fromOffset(36, 74), UDim2.new(1, -72, 0, 26), 19, Ui.soft, Enum.TextXAlignment.Left)
	local purse, purseFace = Ui.card(face, UDim2.new(1, -96, 0, 22), UDim2.fromOffset(190, 50), "card", 12)
	purse.AnchorPoint = Vector2.new(1, 0)
	local purseIcon = Ui.icon(purseFace, "money", UDim2.fromOffset(8, 5), 40)
	local purseText = Ui.text(purseFace, "", UDim2.fromOffset(54, 5), UDim2.new(1, -64, 1, -10), 28, nil, Enum.TextXAlignment.Left)
	local close = Ui.button(face, UDim2.new(1, -26, 0, 20), UDim2.fromOffset(54, 54), "grey", nil, "glyph:close")
	close.button.AnchorPoint = Vector2.new(1, 0)
	if close.icon then close.icon.Size = UDim2.fromOffset(30, 30) end
	local body = Ui.frame(face, UDim2.fromOffset(26, 112), UDim2.new(1, -46, 1, -128))
	local width, height = WIDTH, HEIGHT

	local state: Types.RunSnapshot?, meta: Types.Meta?, discovered = nil, nil, ""
	local active: string? = nil
	local render: (() -> ())? = nil
	local pendingUntil = 0 -- one purchase in flight blocks double taps

	local function refresh()
		if not render or not state or not meta then return end
		purseText.Text = if active == "gems" then Format.count(meta.gems) else "$" .. Format.money(state.money)
		render()
	end
	local canvasScale = root:FindFirstChildOfClass("UIScale") :: UIScale
	local function fitWindow()
		zoom.Scale = math.max(1, READABLE / math.max(0.01, canvasScale.Scale))
		local size = root.AbsoluteSize / math.max(0.01, canvasScale.Scale) / zoom.Scale
		card.Size = UDim2.fromOffset(math.min(width, size.X - 40), math.min(height, size.Y - 40))
	end
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitWindow)
	canvasScale:GetPropertyChangedSignal("Scale"):Connect(fitWindow)
	local function closeAll()
		if active then Sfx.play("uiClose", 0.45) end
		active, render = nil, nil
		card.Visible, shade.Visible = false, false
		setOpen(false)
	end
	close.button.Activated:Connect(closeAll)
	shade.Activated:Connect(closeAll)

	-- the parts of a list pop in one after the other
	local order = 0
	local function cascade(target: GuiObject)
		if GuiService.ReducedMotionEnabled then return end
		order += 1
		Juice.scale(target).Scale = 0
		task.delay(math.min(order, 14) * 0.045, function()
			if target.Parent then Ui.pop(target, 0.4) end
		end)
	end

	-- opens a menu, or closes it when it is already open; money: what the corner shows ("money", "gem" or nil)
	local function open(key: string, name: string, text: string, money: string?, wide: number?, high: number?): boolean
		if active == key then
			closeAll()
			return false
		end
		if not state or not meta then return false end
		active, render, order = key, nil, 0
		body:ClearAllChildren()
		title.Text, below.Text = name, text
		purse.Visible = money ~= nil
		if money then Ui.setIcon(purseIcon, money) end
		shade.Visible = true
		setOpen(true)
		width, height = wide or WIDTH, high or HEIGHT
		fitWindow()
		Ui.pop(card, 0.86)
		Sfx.play("uiOpen", 0.5)
		return true
	end

	local function scroller(parent: Instance, pos: UDim2, size: UDim2): ScrollingFrame
		local scroll = Instance.new("ScrollingFrame")
		scroll.Position, scroll.Size = pos, size
		scroll.BackgroundTransparency = 1
		scroll.BorderSizePixel = 0
		scroll.ScrollBarThickness = 8
		scroll.ScrollBarImageColor3 = Ui.soft
		scroll.CanvasSize = UDim2.new()
		scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		local padding = Instance.new("UIPadding")
		padding.PaddingLeft, padding.PaddingTop, padding.PaddingRight, padding.PaddingBottom = UDim.new(0, 6), UDim.new(0, 6), UDim.new(0, 18), UDim.new(0, 12)
		padding.Parent = scroll
		scroll.Parent = parent
		return scroll
	end
	local function list(parent: Instance, pos: UDim2?, size: UDim2?): ScrollingFrame
		local scroll = scroller(parent, pos or UDim2.new(), size or UDim2.fromScale(1, 1))
		local layout = Instance.new("UIListLayout")
		layout.Padding = UDim.new(0, 10)
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Parent = scroll
		return scroll
	end
	-- the name of a part of a list
	local function heading(parent: Instance, name: string)
		cascade(Ui.text(parent, name, UDim2.new(), UDim2.new(1, 0, 0, 38), 29, nil, Enum.TextXAlignment.Left))
	end
	local function row(parent: Instance, iconName: string, onClick: () -> (), currency: string?): Row
		local slot = Ui.frame(parent, UDim2.new(), UDim2.new(1, 0, 0, 100)) -- keeps its size while the card pops
		local box, inside = Ui.card(slot, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), "card")
		box.AnchorPoint = Vector2.new(0.5, 0.5)
		local icon = Juice.image(inside, iconName, UDim2.new(0, 56, 0.5, 0), 76)
		local name = Ui.text(inside, "", UDim2.fromOffset(110, 8), UDim2.new(1, -340, 0, 38), 30, nil, Enum.TextXAlignment.Left)
		local text = Ui.text(inside, "", UDim2.fromOffset(110, 46), UDim2.new(1, -340, 0, 24), 19, Ui.soft, Enum.TextXAlignment.Left)
		local bar, fill = Ui.bar(inside, UDim2.fromOffset(111, 78), UDim2.new(1, -350, 0, 8), "green")
		local button = Ui.button(inside, UDim2.new(1, -112, 0.5, 0), UDim2.fromOffset(192, 64), "green", "", currency, 31)
		button.button.AnchorPoint = Vector2.new(0.5, 0.5)
		button.button.Activated:Connect(function()
			if os.clock() < pendingUntil or not button.isEnabled() then return end
			pendingUntil = os.clock() + 0.25
			onClick()
		end)
		cascade(box)
		return { title = name, text = text, button = button, bar = bar, fill = fill, icon = icon, card = box, stage = nil }
	end
	-- stage: level or count; when it rises while the window is open, the row celebrates
	local function set(r: Row, name: string, text: string, caption: string, enabled: boolean, share: number?, off: string?, stage: number?)
		r.title.Text, r.text.Text = name, text
		local label = r.button.caption
		if label then label.Text = caption end
		r.button.setEnabled(enabled, off)
		r.bar.Visible = share ~= nil
		local rose = stage ~= nil and r.stage ~= nil and stage > r.stage
		if share then r.fill(share, not rose) end
		if rose then
			Juice.bump(r.card, 1.03)
			Juice.bump(r.icon, 1.35)
			Juice.burst(r.icon, { "glint" }, 8, 100, nil, 30)
		end
		r.stage = stage
	end

	------------------------------------------------------------------------------------------------ upgrades

	-- The chain at a glance: what is brought against what is cleaned per minute, and which half needs money. The machines are
	-- only as fast as the weaker one.
	local function chain(parent: Instance): (Types.RunSnapshot) -> ()
		local slot = Ui.frame(parent, UDim2.new(), UDim2.new(1, 0, 0, 104))
		local card, inside = Ui.card(slot, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), "card")
		card.AnchorPoint = Vector2.new(0.5, 0.5)
		cascade(card)
		local function half(x: number, iconName: string): (TextLabel, (number, boolean?) -> ())
			Ui.icon(inside, iconName, UDim2.new(x, 8, 0, 2), 62)
			local text = Ui.text(inside, "", UDim2.new(x, 76, 0, 4), UDim2.new(0.5, -90, 0, 30), 24, Ui.white, Enum.TextXAlignment.Left)
			local _, fill = Ui.bar(inside, UDim2.new(x, 78, 0, 40), UDim2.new(0.5, -100, 0, 10), "green")
			return text, fill
		end
		local bringText, bringFill = half(0, "forklift")
		local cleanText, cleanFill = half(0.5, "washer")
		local hint = Ui.text(inside, "", UDim2.fromOffset(12, 64), UDim2.new(1, -24, 0, 28), 20, Ui.soft)
		return function(now)
			local most = math.max(now.carried, now.cleaned, 0.001)
			bringText.Text = `Bringen: {Format.count(now.carried * 60)} / Min.`
			cleanText.Text = `Putzen: {Format.count(now.cleaned * 60)} / Min.`
			bringFill(now.carried / most, true)
			cleanFill(now.cleaned / most, true)
			local missing = now.carried < now.cleaned
			local function complete(role: string): boolean -- everything of this half is bought
				for _, def in Map.helpers do
					if def.role ~= role then continue end
					if now.helpers[def.id].count < def.maxCount then return false end
					for _, up in Map.upgrades[def.id] do
						if up.effect == "rate" and now.levels[def.id][up.id] < up.maxLevel then return false end
					end
				end
				return true
			end
			hint.Text = if now.carried + now.cleaned == 0 then "Erst Teppiche bringen, dann putzen. Nur Putzen gibt Geld."
				elseif complete(if missing then "carry" else "clean") then "Alles gekauft. Mehr geht nicht!"
				elseif missing then "Zu wenig Teppiche! Hol Mitarbeiter, Drohne, Stapler oder Kran."
				else "Zu viele Teppiche! Hol Saugroboter oder Waschmaschinen."
		end
	end

	local tab = "tool"
	local function upgrades()
		if not open("upgrades", "Verbessern", "Für dich, dein Werkzeug und jede Maschine, die du hast.", "money") then return end
		local tabs = scroller(body, UDim2.new(), UDim2.new(0, 126, 1, 0))
		local rows = list(body, UDim2.fromOffset(126, 0), UDim2.new(1, -126, 1, 0))
		local tabList = Instance.new("UIListLayout")
		tabList.Padding = UDim.new(0, 8)
		tabList.Parent = tabs
		local tabButtons: { [string]: Ui.Button } = {}
		local made: { Row } = {}
		local showChain: ((Types.RunSnapshot) -> ())? = nil
		local function build()
			for _, child in rows:GetChildren() do
				if child:IsA("GuiObject") then child:Destroy() end
			end
			table.clear(made)
			order = 0
			rows.CanvasPosition = Vector2.zero
			local names = { you = "Du", tool = "Dein Werkzeug" }
			heading(rows, (names :: any)[tab] or Texts["helper_" .. tab])
			showChain = if (state :: Types.RunSnapshot).helpers[tab] then chain(rows) else nil
			for i, def in Map.upgrades[tab] do
				made[i] = row(rows, def.icon, function() Net.get("BuyUpgrade"):FireServer(tab, def.id) end)
			end
			refresh()
		end
		local function addTab(id: string, iconName: string)
			local button = Ui.button(tabs, UDim2.new(), UDim2.fromOffset(94, 78), "grey", nil, iconName)
			if button.icon then button.icon.Size = UDim2.fromOffset(60, 60) end
			local dot = Ui.frame(button.button, UDim2.new(1, -20, 0, 8), UDim2.fromOffset(12, 12)) -- something can be bought
			dot.Name, dot.BackgroundTransparency, dot.BackgroundColor3 = "Dot", 0, Ui.accent
			Ui.round(dot, 6)
			button.button.Activated:Connect(function()
				tab = id
				build()
			end)
			tabButtons[id] = button
		end
		local s = state :: Types.RunSnapshot
		addTab("you", "controller")
		addTab("tool", s.toolId)
		for _, def in Map.helpers do
			if s.helpers[def.id].count > 0 then addTab(def.id, def.id) end
		end
		if not tabButtons[tab] then tab = "you" end
		render = function()
			local now = state :: Types.RunSnapshot
			for id, button in tabButtons do
				local affordable = 0
				for _, def in Map.upgrades[id] do
					local level = now.levels[id][def.id]
					if level < def.maxLevel and now.money >= Economy.upgradePrice(def, level) then affordable += 1 end
				end
				button.setColor(if id == tab then "yellow" else "grey");
				(button.button:FindFirstChild("Dot") :: Frame).Visible = affordable > 0 and id ~= tab
			end
			for i, r in made do
				local def = Map.upgrades[tab][i]
				local level = now.levels[tab][def.id]
				local price, full = Economy.upgradePrice(def, level), level >= def.maxLevel
				set(r, def.name, `{string.format(def.text, math.round(def.step * 100))} · {level} / {def.maxLevel}`, if full then "MAX" else "$" .. Format.money(price),
					not full and now.money >= price and not now.finished, level / def.maxLevel, "grey", level)
			end
			if showChain then showChain(now) end
		end
		build()
	end

	------------------------------------------------------------------------------------------------ workbench

	-- Studio only: test codes (see RedeemCode in Round.server)
	local function testBox(parent: Instance)
		local box = Instance.new("TextBox")
		box.Size = UDim2.new(1, 0, 0, 40)
		box.PlaceholderText, box.Text = "Studio-Testcode, z. B. test 5000", ""
		box.FontFace, box.TextSize = Ui.small, 18
		box.BackgroundColor3, box.TextColor3 = Ui.colors.white[1], Ui.words
		box.LayoutOrder = 100
		Ui.round(box, 8)
		box.FocusLost:Connect(function(enter)
			if enter then
				Net.get("RedeemCode"):FireServer(box.Text)
				box.Text = ""
			end
		end)
		box.Parent = parent
	end

	local function toolIndex(): number
		for i, def in Map.tools do
			if def.id == (state :: Types.RunSnapshot).toolId then return i end
		end
		return 1
	end
	-- the tools: the next one large with everything it does better, below it all five in their order
	local function workbench()
		if not open("workbench", "Werkbank", "Ein Kauf verbessert Wasser, Seife, Bürste und Abzieher zusammen.", "money", WIDE, 740) then return end
		local sets = game:GetService("ReplicatedStorage"):WaitForChild("CleanSets")
		local current = toolIndex()
		local following = Map.tools[current + 1]
		local def = following or Map.tools[current]
		local old = Map.tools[current]
		local stage, stageFace = Ui.card(body, UDim2.new(), UDim2.new(0.42, -14, 1, -196), "card", 18)
		cascade(stage)
		local model = Ui.model(stageFace, sets:WaitForChild(def.id):WaitForChild("Display"), UDim2.fromOffset(10, 6), UDim2.new(1, -20, 1, -12))
		local world = model:FindFirstChildOfClass("WorldModel")
		local shown = world and world:FindFirstChildOfClass("Model")
		if shown then
			local rest, middle = shown:GetPivot(), shown:GetBoundingBox().Position
			Juice.animate(model, function(t) shown:PivotTo(CFrame.new(middle) * CFrame.Angles(0, math.sin(t * 0.7) * 0.6, 0) * CFrame.new(-middle) * rest) end)
		end
		local info = Ui.frame(body, UDim2.fromScale(0.42, 0) + UDim2.fromOffset(14, 0), UDim2.new(0.58, -20, 1, -196))
		Ui.text(info, (Texts :: any)["tool_" .. def.id], UDim2.new(), UDim2.new(1, 0, 0, 58), 44, nil, Enum.TextXAlignment.Left)
		local lines: { { string | number } } = {
			{ "Teppiche pro Putzen", Format.count(old.amount), Format.count(def.amount), (old.amount / 800) ^ 0.35, (def.amount / 800) ^ 0.35 },
			{ "Wasserstrahl", `{math.round(old.brushRadius / 8 * 100)} %`, `{math.round(def.brushRadius / 8 * 100)} %`, (old.brushRadius / 56) ^ 0.7, (def.brushRadius / 56) ^ 0.7 },
			{ "Seife, Bürste, Abzieher", `{math.round(old.size * 100)} %`, `{math.round(def.size * 100)} %`, old.size / 1.4, def.size / 1.4 },
		}
		for i, line in lines do
			local y = UDim2.fromScale(0, 0.22 + (i - 1) * 0.16)
			Ui.text(info, line[1] :: string, y, UDim2.new(0.36, 0, 0, 28), 20, nil, Enum.TextXAlignment.Left)
			local _, better = Ui.bar(info, y + UDim2.new(0.38, 0, 0, 9), UDim2.new(0.3, 0, 0, 11), "green")
			better(line[5] :: number, true)
			local before = Ui.frame(info, y + UDim2.new(0.38, 0, 0, 9), UDim2.new(0.3 * (line[4] :: number), 0, 0, 11))
			before.BackgroundTransparency, before.BackgroundColor3 = 0, Ui.words
			Ui.round(before, 6)
			Ui.text(info, if following then `{line[2]}  ›  {line[3]}` else tostring(line[2]), y + UDim2.new(0.7, 0, 0, -4), UDim2.new(0.3, 0, 0, 36), 27, Ui.accent, Enum.TextXAlignment.Right)
		end
		local buy = Ui.button(info, UDim2.new(0, 0, 1, -72), UDim2.new(1, 0, 0, 72), "green", "", nil, 34)
		buy.button.Activated:Connect(function()
			if not following or not buy.isEnabled() or os.clock() < pendingUntil then return end
			pendingUntil = os.clock() + 0.25
			Net.get("BuyTool"):FireServer(def.id)
		end)
		for i, tool in Map.tools do
			local slot = Ui.frame(body, UDim2.new((i - 1) / 5, if i > 1 then 5 else 0, 1, -182), UDim2.new(0.2, -10, 0, 172))
			local box, inside = Ui.card(slot, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), if i == current + 1 then "white" else "card")
			box.AnchorPoint = Vector2.new(0.5, 0.5)
			cascade(box)
			local later, owned = i > current + 1, i <= current
			local picture = Ui.model(inside, sets:WaitForChild(tool.id):WaitForChild("Display"), UDim2.new(0.5, -60, 0, 8), UDim2.fromOffset(120, 94))
			picture.ImageTransparency = if later then 0.6 else 0
			Ui.text(inside, (Texts :: any)["tool_" .. tool.id], UDim2.fromOffset(8, 102), UDim2.new(1, -16, 0, 34), 27, if later then Ui.soft else nil)
			Ui.text(inside, if i == current then "In Benutzung" elseif owned then "Gekauft" else "$" .. Format.money(tool.price), UDim2.fromOffset(8, 134), UDim2.new(1, -16, 0, 24), 19, if i == current + 1 then Ui.accent else Ui.soft)
			if owned then Ui.glyph(inside, "check", UDim2.new(1, -36, 0, 10), 26, Ui.accent) elseif later then Ui.glyph(inside, "lock", UDim2.new(1, -36, 0, 10), 24, Ui.soft) end
			local edge = box:FindFirstChild("Edge")
			if i == current + 1 and edge and edge:IsA("UIStroke") then edge.Color, edge.Transparency, edge.Thickness = Ui.accent, 0, 3 end
		end
		render = function()
			local now = state :: Types.RunSnapshot
			local enough = following ~= nil and now.money >= def.price and not now.finished
			buy.setEnabled(enough)
			if buy.caption then
				buy.caption.Text = if not following then "Du hast das beste Werkzeug" elseif enough then `Kaufen für ${Format.money(def.price)}` else `${Format.money(now.money)} von ${Format.money(def.price)}`
			end
		end
		refresh()
	end

	------------------------------------------------------------------------------------------------ Robux shop

	local prices: { [number]: number } = {}
	-- the real price of an offer in Robux; Roblox may show another one per region, so it is never typed in here
	local function showPrice(item: any, isPass: boolean, button: Ui.Button)
		local label = button.caption :: TextLabel
		local function write(price: number?) label.Text = if price then `{utf8.char(0xE002)} {Format.count(price)}` else "Ansehen" end
		if item.id == 0 then return write(item.price) end -- only seen in Studio
		if prices[item.id] then return write(prices[item.id]) end
		write(nil)
		task.spawn(function()
			local ok, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, item.id, if isPass then Enum.InfoType.GamePass else Enum.InfoType.Product)
			if ok and info and info.PriceInRobux then
				prices[item.id] = info.PriceInRobux
				if label.Parent then write(info.PriceInRobux) end
			end
		end)
	end

	local function shop()
		if not open("shop", "Shop", "Alles hier kostet Robux. Den Berg schaffst du auch ohne.", nil, WIDE, 780) then return end
		local rows = list(body)
		local offers: { [string]: any } = {}
		for _, item in Extras.passes do offers[item.key] = { item = item, pass = true } end
		for _, item in Extras.products do offers[item.key] = { item = item, pass = false } end
		local updates: { () -> () } = {}
		-- the button of an offer: price, or what the player has already
		local function buyButton(parent: Instance, offer: any, pos: UDim2, size: UDim2, maxText: number)
			local item = offer.item
			local button = Ui.button(parent, pos, size, "green", "", nil, maxText)
			button.button.Activated:Connect(function()
				if not button.isEnabled() or item.id == 0 or os.clock() < pendingUntil then return end
				pendingUntil = os.clock() + 1
				if offer.pass then MarketplaceService:PromptGamePassPurchase(player, item.id) else MarketplaceService:PromptProductPurchase(player, item.id) end
			end)
			showPrice(item, offer.pass, button)
			table.insert(updates, function()
				if offer.pass and player:GetAttribute("Pass_" .. item.key) == true then
					button.setEnabled(false)
					if button.caption then button.caption.Text = "Gehört dir" end
				end
			end)
		end
		local function art(parent: Instance, key: string, pos: UDim2, size: UDim2)
			local source, from = OfferModels.picture(key)
			if source then
				Ui.model(parent, source, pos, size, from)
			else
				local picture = Ui.icon(parent, if key == "doubleMoney" then "money" else "gem", pos, 0)
				picture.Size = size
			end
		end
		local function available(key: string): any
			local offer = offers[key]
			return if offer.item.id ~= 0 or RunService:IsStudio() then offer else nil
		end

		-- the two big ones
		local heroes = Ui.frame(rows, UDim2.new(), UDim2.new(1, 0, 0, 196))
		local heroOffers = {}
		for _, key in { "flyingRug", "starter" } do
			local offer = available(key)
			if offer and not (key == "starter" and (meta :: Types.Meta).starter) then table.insert(heroOffers, offer) end
		end
		heroes.Visible = #heroOffers > 0
		for i, offer in heroOffers do
			local item, share = offer.item, 1 / #heroOffers
			local box, inside = Ui.card(heroes, UDim2.new(share * (i - 1), if i > 1 then 7 else 0, 0, 0), UDim2.new(share, if #heroOffers > 1 then -7 else 0, 1, 0), "card", 18)
			local edge = box:FindFirstChild("Edge")
			if edge and edge:IsA("UIStroke") then edge.Color, edge.Transparency, edge.Thickness = Ui.accent, 0, 2.5 end
			art(inside, item.key, UDim2.fromOffset(6, 10), UDim2.new(0.38, -6, 1, -20))
			Ui.text(inside, item.name, UDim2.new(0.38, 8, 0, 14), UDim2.new(0.62, -24, 0, 44), 34, nil, Enum.TextXAlignment.Left)
			local text = if item.key == "starter" then `Mindestens ${Format.count(item.money)}, {item.gems} Diamanten und {item.boostMinutes} Min. doppeltes Geld. Nur einmal.` else item.text
			local words = Ui.text(inside, text, UDim2.new(0.38, 8, 0, 60), UDim2.new(0.62, -24, 0, 50), 18, Ui.soft, Enum.TextXAlignment.Left)
			words.TextYAlignment = Enum.TextYAlignment.Top
			buyButton(inside, offer, UDim2.new(0.38, 8, 1, -72), UDim2.new(0.62, -28, 0, 58), 30)
		end

		local columns = if card.Size.X.Offset >= 1100 then 5 else 4
		local function grid(name: string, keys: { string })
			local list = {}
			for _, key in keys do
				local offer = available(key)
				if offer then table.insert(list, offer) end
			end
			if #list == 0 then return end
			heading(rows, name)
			local place = Ui.frame(rows, UDim2.new(), UDim2.new(1, 0, 0, math.ceil(#list / columns) * 222 - 10))
			for i, offer in list do
				local item = offer.item
				local slot = Ui.frame(place, UDim2.new((i - 1) % columns / columns, 0, 0, (i - 1) // columns * 222), UDim2.new(1 / columns, -10, 0, 212))
				local box, inside = Ui.card(slot, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), "card")
				box.AnchorPoint = Vector2.new(0.5, 0.5)
				cascade(box)
				art(inside, item.key, UDim2.new(0.5, -62, 0, 8), UDim2.fromOffset(124, 84))
				Ui.text(inside, item.name, UDim2.fromOffset(8, 92), UDim2.new(1, -16, 0, 34), 27)
				Ui.text(inside, item.text, UDim2.fromOffset(8, 124), UDim2.new(1, -16, 0, 22), 16, Ui.soft)
				buyButton(inside, offer, UDim2.new(0, 12, 1, -58), UDim2.new(1, -24, 0, 50), 27)
				if item.best then
					local tag, tagFace = Ui.card(box, UDim2.new(1, -6, 0, 8), UDim2.fromOffset(104, 28), "yellow", 8)
					tag.AnchorPoint = Vector2.new(1, 0)
					Ui.text(tagFace, "Bester Wert", UDim2.fromOffset(4, 2), UDim2.new(1, -8, 1, -4), 16)
				end
			end
		end
		grid("Für immer", { "goldSet", "foamCannon", "rugCannon", "autoCleaner", "doubleMoney" })
		grid("Für zwischendurch", { "rain", "neon", "gems50", "gems300" })
		local neon = Ui.text(rows, "", UDim2.new(), UDim2.new(1, 0, 0, 26), 18, Ui.accent)
		render = function()
			for _, update in updates do update() end
			local waiting = (meta :: Types.Meta).neon
			neon.Text = if waiting > 0 then `Noch {waiting} Neon-Teppich{if waiting > 1 then "e" else ""} für dich im Berg` else ""
		end
		refresh()
	end
	for _, item in Extras.passes do
		player:GetAttributeChangedSignal("Pass_" .. item.key):Connect(function()
			if active == "shop" then refresh() end
		end)
	end

	------------------------------------------------------------------------------------------------ missions and gems

	local MISSION_ICONS = { sold = "sell", upgrades = "upgrades", express = "wait", stars3 = "star", gold = "collection", finds = "duck" }
	local function missions()
		if not open("missions", "Missionen", "Drei Aufgaben für heute. Die Belohnung sind Diamanten.") then return end
		local rows = list(body)
		local made: { Row } = {}
		for i, mission in Extras.missionsOfDay((meta :: Types.Meta).missionDay) do
			made[i] = row(rows, MISSION_ICONS[mission.metric] or "missions", function() Net.get("ClaimMission"):FireServer(i) end, "gem")
		end
		local foot = Ui.text(rows, "", UDim2.new(), UDim2.new(1, 0, 0, 28), 19, Ui.soft)
		foot.LayoutOrder = 98
		local music = row(rows, "music", function()
			player:SetAttribute("MusicOff", if player:GetAttribute("MusicOff") then nil else true)
			refresh()
		end)
		music.card.Parent.LayoutOrder = 99
		if RunService:IsStudio() then testBox(rows) end
		render = function()
			local off = player:GetAttribute("MusicOff") == true
			set(music, "Musik", "Hintergrundmusik im Spiel", if off then "Aus" else "An", true)
			music.button.setColor(if off then "grey" else "green")
			local now = meta :: Types.Meta
			for i, mission in Extras.missionsOfDay(now.missionDay) do
				local progress, r = now.missions[i], made[i]
				if not progress or not r then continue end
				local ready = progress.value >= mission.target and not progress.claimed
				set(r, mission.text, `{progress.value} / {mission.target}`, if progress.claimed then "Fertig" elseif ready then "Abholen" else tostring(mission.gems),
					ready, progress.value / mission.target, "grey", if progress.claimed then 1 else 0)
			end
			local left = 86400 - os.time() % 86400
			foot.Text = string.format("Neue Missionen in %d Std. %d Min.", left // 3600, left % 3600 // 60)
		end
		refresh()
	end

	local GEM_ICONS = { money = "money", tool = "scrub", speed = "bolt", machines = "vacuumRobot" }
	local function gems()
		if not open("gems", "Diamanten", "Diese Verbesserungen bleiben für immer, auch auf dem nächsten Berg.", "gem") then return end
		local rows = list(body)
		local made: { Row } = {}
		for i, def in Extras.gemUpgrades do
			made[i] = row(rows, GEM_ICONS[def.id] or "gem", function() Net.get("BuyGemUpgrade"):FireServer(def.id) end, "gem")
		end
		render = function()
			local now = meta :: Types.Meta
			for i, def in Extras.gemUpgrades do
				local level = now.gemLevels[def.id] or 0
				local full, price = level >= def.maxLevel, Extras.gemPrice(def, level)
				set(made[i], def.name, `{def.text} · {level} / {def.maxLevel}`, if full then "MAX" else tostring(price), not full and now.gems >= price, level / def.maxLevel, "grey", level)
			end
		end
		refresh()
	end

	------------------------------------------------------------------------------------------------ collection

	local function collection()
		if not open("collection", "Sammlung", "Jedes neue Motiv bringt Diamanten und für immer etwas mehr Geld.") then return end
		local track, fill = Ui.bar(body, UDim2.fromOffset(8, 4), UDim2.new(1, -28, 0, 30), "yellow")
		local count = Ui.text(track, "", UDim2.fromOffset(0, 1), UDim2.new(1, 0, 1, -2), 20, Ui.white)
		count.ZIndex = 2
		local scroll = scroller(body, UDim2.fromOffset(0, 48), UDim2.new(1, 0, 1, -48))
		local grid = Instance.new("UIGridLayout")
		grid.CellSize, grid.CellPadding = UDim2.new(0.25, -12, 0, 158), UDim2.fromOffset(14, 14)
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.Parent = scroll
		local function tile(index: number): (Frame, Frame)
			local slot = Ui.frame(scroll, UDim2.new(), UDim2.new())
			slot.LayoutOrder = index
			local box, inside = Ui.card(slot, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), "card")
			box.AnchorPoint = Vector2.new(0.5, 0.5)
			cascade(box)
			return box, inside
		end
		local cells: { (boolean) -> () } = {}
		for i, entry in Catalog do
			local _, inside = tile(i)
			local rug = Instance.new("ImageLabel")
			rug.BackgroundTransparency = 1
			rug.Position, rug.Size = UDim2.fromOffset(9, 9), UDim2.new(1, -18, 1, -48)
			rug.ScaleType = Enum.ScaleType.Fit
			Ui.round(rug, 9)
			rug.Parent = inside
			local lock = Ui.glyph(inside, "lock", UDim2.new(0.5, -28, 0, 32), 56, Ui.colors.white[3])
			local name = Ui.text(inside, "", UDim2.new(0, 4, 1, -38), UDim2.new(1, -8, 0, 28), 19)
			cells[i] = function(known)
				lock.Visible, rug.Visible = not known, known
				if known then rug.Image = entry.texture end
				name.Text = if known then Windows.rugName(entry.name) else "???"
			end
		end
		-- below the carpets: the things from under the mud
		local things: { (boolean) -> () } = {}
		for i, find in Finds.list do
			local _, inside = tile(#Catalog + i)
			local picture = Ui.icon(inside, find.id, UDim2.new(0.5, -52, 0, 6), 104)
			local lock = Ui.glyph(inside, "lock", UDim2.new(0.5, -28, 0, 32), 56, Ui.colors.white[3])
			local name = Ui.text(inside, "", UDim2.new(0, 4, 1, -38), UDim2.new(1, -8, 0, 28), 19)
			things[i] = function(known)
				lock.Visible, picture.Visible = not known, known
				name.Text = if known then find.name else "Fundstück"
			end
		end
		render = function()
			local known: { [string]: boolean }, n = {}, 0
			for key in string.gmatch(discovered, "[^,]+") do known[key] = true end
			for i, entry in Catalog do
				if known[entry.name] then n += 1 end
				cells[i](known[entry.name] == true)
			end
			local finds, found = (meta :: Types.Meta).finds, 0
			for i, find in Finds.list do
				if finds[find.id] then found += 1 end
				things[i](finds[find.id] == true)
			end
			count.Text = `{n} / {#Catalog} Teppiche · {found} / {#Finds.list} Fundstücke · +{math.round(n * Extras.designMoney * 100)} % Geld`
			fill(n / #Catalog, true)
		end
		refresh()
	end

	return {
		close = closeAll, upgrades = upgrades, shop = shop, workbench = workbench, missions = missions, gems = gems, collection = collection,
		update = function(new: Types.RunSnapshot)
			local before = state
			state = new
			-- a new tool or machine: out of the way, the announcement and the thing itself are the reward
			local fresh = before ~= nil and new.toolId ~= before.toolId
			for id, machine in new.helpers do
				if before and before.helpers[id].count == 0 and machine.count > 0 then fresh = true end
			end
			if fresh and active == "workbench" then closeAll() end
			if new.finished and before and not before.finished then closeAll() end -- StoryView plays the finale
			if active == "upgrades" or active == "workbench" or active == "gems" then refresh() end
		end,
		updateMeta = function(new: Types.Meta)
			meta = new
			if active == "missions" or active == "gems" or active == "collection" or active == "shop" then refresh() end
		end,
		setDiscovered = function(value: string)
			discovered = value
			if active == "collection" then refresh() end
		end,
	}
end

return Windows
