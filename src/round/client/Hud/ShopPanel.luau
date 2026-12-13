--!strict
local Shared = game:GetService("ReplicatedStorage").Shared
local Economy = require(Shared.Economy)
local Map = require(Shared.Config.Map1)
local Net = require(Shared.Net)
local Types = require(Shared.Types)
local Texts = require(Shared.Texts)
local Format = require(Shared.Format)
local Style = require(script.Parent.Style)
local offset = UDim2.fromOffset

local function new(root: Frame)
	local buy = Net.get("BuyUpgrade")
	local panel = Style.plate(root, UDim2.fromScale(0.5,0.5), UDim2.new(1,-24,1,-32), Style.cream, 20)
	panel.AnchorPoint = Vector2.new(0.5,0.5)
	panel.Active = true
	panel.Visible = false
	panel.ZIndex = 5
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(500, 530)
	limit.Parent = panel
	Style.label(panel, Texts.hud_upgrades, offset(14,6), UDim2.new(1,-84,0,50), 35)
	local close = Style.button(panel, Texts.button_closeIcon, UDim2.new(1,-58,0,8), offset(48,48), Color3.fromHex("F0574A"), 24)
	close.Activated:Connect(function() panel.Visible = false end)
	local list = Instance.new("ScrollingFrame")
	list.Position = offset(8,66)
	list.Size = UDim2.new(1,-16,1,-76)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.CanvasSize = offset(0,0)
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollBarThickness = 4
	list.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0,4)
	layout.Parent = list
	local snapshot: Types.RunSnapshot? = nil
	local pendingUntil = 0 -- one purchase in flight; cleared by the next State or after 1.5 s
	local function section(target: string, title: string, stats: {string}, defs: {[string]: Types.UpgradeDef})
		local heading = Style.label(list, title, offset(0,0), UDim2.new(1,-8,0,32), 23)
		heading.TextColor3 = Style.gold
		local updates = {}
		for _, stat in stats do
			local row = Style.frame(list, offset(0,0), UDim2.new(1,-8,0,56))
			local name = if stat == "payout" then Texts.hud_payout else Texts["upgrade_" .. stat]
			Style.label(row, name, offset(2,0), UDim2.new(0.58,-4,0,28), 23)
			local detail = Style.label(row, "", offset(2,29), UDim2.new(0.58,-4,0,23), 18)
			local button = Style.button(row, "", UDim2.new(0.58,2,0,4), UDim2.new(0.42,-6,0,48), Style.green, 13)
			local caption = button.Caption :: TextLabel
			local gradient = button.UIGradient :: UIGradient
			local green = gradient.Color
			button.Activated:Connect(function()
				if os.clock() < pendingUntil or not button.Interactable then return end
				pendingUntil = os.clock() + 1.5
				caption.Text = Texts.hud_wait
				button.Interactable = false
				buy:FireServer(target, stat)
			end)
			table.insert(updates, function(levels: {[string]: number}?, money: number, finished: boolean)
				row.Visible = levels ~= nil
				if not levels then return end
				local level = levels[stat]
				local def = defs[stat]
				local maxed = level >= def.maxLevel
				local price = Economy.upgradePrice(def, level)
				local affordable = money >= price
				detail.Text = string.format(Texts.hud_level, level, def.maxLevel)
				caption.Text = if maxed then string.upper(Texts.button_max) else
					(if affordable then Texts.button_buy else Texts.button_tooExpensive) .. "\n" .. Format.money(price)
				button.Interactable = affordable and not maxed and not finished
				gradient.Color = if maxed then ColorSequence.new(Style.gold) elseif affordable then green else ColorSequence.new(Style.gray)
			end)
		end
		return function(titleText: string, levels: {[string]: number}?, money: number, finished: boolean)
			heading.Text = titleText
			heading.Visible = levels ~= nil
			for _, update in updates do update(levels, money, finished) end
		end
	end
	local tool = section("tool", "", {"width","payout","amount"}, Map.toolUpgrades)
	local helpers = {}
	for _, def in Map.helpers do
		helpers[def.id] = section(def.id, Texts["helper_" .. def.id], {"speed","payout","amount"}, Map.helperUpgrades)
	end
	local function render(state: Types.RunSnapshot)
		tool(Texts["tool_" .. state.toolId] or state.toolId, state.toolLevels, state.money, state.finished)
		for id, update in helpers do
			local helper = state.helpers[id]
			update(Texts["helper_" .. id] or id, if helper and helper.count > 0 then helper else nil, state.money, state.finished)
		end
	end
	return {
		update = function(state: Types.RunSnapshot)
			snapshot = state
			pendingUntil = 0
			if panel.Visible then render(state) end
		end,
		toggle = function()
			if snapshot then
				panel.Visible = not panel.Visible
				if panel.Visible then render(snapshot) end
			end
		end,
		hide = function() panel.Visible = false end,
	}
end
return {new = new}
