--!strict
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Net = require(Shared.Net)
local Format = require(Shared.Format)
local Texts = require(Shared.Texts)
local Types = require(Shared.Types)
local Style = require(script.Parent.Style)
local ShopPanel = require(script.Parent.ShopPanel)
local Popups = require(script.Parent.Popups)
local offset = UDim2.fromOffset

local function start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "RoundHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 10
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local root = Style.frame(gui, offset(0,0), UDim2.fromScale(1,1))
	local wallet = Style.plate(root, offset(12,0), offset(164,55), Style.gold, 26)
	Style.coin(wallet, offset(7,9), 37)
	local money = Style.label(wallet, "", offset(47,1), UDim2.new(1,-53,0,31), 27)
	local rate = Style.label(wallet, "", offset(44,30), UDim2.new(1,-49,0,23), 20)
	rate.TextColor3 = Color3.fromHex("8BFF42")
	local bar = Style.plate(root, UDim2.fromScale(0.5,0), offset(320,40), Color3.fromHex("A94C22"), 20)
	bar.AnchorPoint = Vector2.new(0.5,0)
	local track = Style.frame(bar, offset(2,2), UDim2.new(1,-4,1,-4))
	local fill = Style.plate(track, offset(0,0), offset(0,0), Color3.fromHex("FF9416"), 18)
	local rug = Style.plate(bar, offset(3,5), offset(30,27), Color3.fromHex("EC3189"), 5)
	rug.Rotation = -28
	Style.plate(rug, offset(7,6), offset(15,14), Style.gold, 3)
	Style.plate(rug, offset(-3,19), offset(34,9), Color3.fromHex("B741AC"), 5)
	local count = Style.label(bar, "", offset(37,1), UDim2.new(1,-44,1,-2), 27)
	local upgrades = Style.button(root, "", UDim2.new(1,-12,0.44,0), offset(64,64), Style.blue, 32)
	upgrades.AnchorPoint = Vector2.new(1,0.5)
	local arrow = Style.label(upgrades, "⬆", offset(4,-2), offset(56,58), 48)
	arrow.TextColor3 = Style.green
	Style.label(upgrades, Texts.hud_upgrades, offset(-8,49), offset(80,24), 17)
	local shop = ShopPanel.new(root)
	upgrades.Activated:Connect(shop.toggle)

	local function layout()
		local width = root.AbsoluteSize.X
		local inset = GuiService:GetGuiInset()
		local top = math.max(6, inset.Y - root.AbsolutePosition.Y + 5)
		local narrow = width < 640
		wallet.Position = offset(10,top)
		bar.Size = offset(math.min(320,width-24),38)
		bar.Position = UDim2.new(0.5,0,0,top + (if narrow then 65 else 6))
	end
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(layout)
	layout()
	local shownFinish = false
	local function finish(elapsed: number)
		if shownFinish then return end
		shownFinish = true
		shop.hide()
		Popups.finished(root, elapsed)
	end
	Net.get("State").OnClientEvent:Connect(function(state: Types.RunSnapshot)
		money.Text = Format.money(state.money)
		local income = if state.moneyPerSecond < 100 and state.moneyPerSecond % 1 ~= 0
			then (string.format("%.2f",state.moneyPerSecond):gsub("0+$",""):gsub("%.$",""):gsub("%.",",")) else Format.money(state.moneyPerSecond)
		rate.Text = string.format(Texts.hud_rate,income)
		count.Text = string.format(Texts.hud_progress,Format.count(state.carpets),Format.count(state.goal))
		fill.Visible = state.carpets > 0
		fill.Size = UDim2.fromScale(math.clamp(state.carpets / state.goal,0,1),1)
		shop.update(state)
		if state.finished then finish(state.elapsed) end
	end)
	Net.get("Reward").OnClientEvent:Connect(function(value: number) Popups.reward(wallet,value) end)
	Net.get("RunFinished").OnClientEvent:Connect(finish)
end
return {start = start}
