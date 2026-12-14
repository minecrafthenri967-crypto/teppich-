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
	-- money pill (kit 658 x 205, coin on the left ~22 %)
	local wallet = Style.image(root, "moneyPill", offset(12,0), offset(200,62))
	local money = Style.label(wallet, "", UDim2.fromScale(0.25,0.08), UDim2.fromScale(0.7,0.52), 30)
	local rate = Style.label(wallet, "", UDim2.fromScale(0.27,0.58), UDim2.fromScale(0.6,0.32), 18)
	rate.TextColor3 = Color3.fromHex("8BFF42")
	-- progress bar (kit 1182 x 197): frame on top, orange fill clipped to the progress inside its dark track
	local bar = Style.frame(root, UDim2.fromScale(0.5,0), offset(360,60))
	bar.AnchorPoint = Vector2.new(0.5,0)
	local track = Style.frame(bar, UDim2.fromScale(0.135,0.2), UDim2.fromScale(0.845,0.6))
	local clip = Style.frame(track, offset(0,0), UDim2.fromScale(0,1))
	clip.ClipsDescendants = true
	local fill = Style.image(clip, "barFill", offset(0,0), UDim2.fromScale(1,1))
	fill.ScaleType = Enum.ScaleType.Stretch
	local function fitFill() fill.Size = UDim2.fromOffset(track.AbsoluteSize.X, track.AbsoluteSize.Y) end
	track:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitFill)
	fitFill()
	local frameImage = Style.image(bar, "barFrame", offset(0,0), UDim2.fromScale(1,1))
	frameImage.ZIndex = 1
	track.ZIndex = 2 -- the frame's dark track is opaque, so the fill draws above it
	local count = Style.label(bar, "", UDim2.fromScale(0.16,0.12), UDim2.fromScale(0.8,0.76), 30)
	count.ZIndex = 3
	-- upgrades button (kit round blue button with green arrow)
	local upgrades = Style.imageButton(root, "btnUpgrades", UDim2.new(1,-12,0.44,0), offset(72,72))
	upgrades.AnchorPoint = Vector2.new(1,0.5)
	Style.label(upgrades, Texts.hud_upgrades, UDim2.new(0,-10,1,-6), UDim2.new(1,20,0,24), 18)
	local shop = ShopPanel.new(root)
	upgrades.Activated:Connect(shop.toggle)

	-- shortcut: Studio-only test code box (code "Test" gives 1000 coins); replace with real codes later.
	if game:GetService("RunService"):IsStudio() then
		local codeButton = Style.button(root, "Code", UDim2.new(1,-12,0.44,70), offset(110,44), 22)
		codeButton.AnchorPoint = Vector2.new(1,0)
		local codeWindow, codeClose = Style.window(root, UDim2.fromScale(0.5,0.5), offset(320,190))
		codeWindow.AnchorPoint = Vector2.new(0.5,0.5)
		codeWindow.Visible = false
		codeWindow.ZIndex = 6
		local input = Instance.new("TextBox")
		input.Position = offset(24,36)
		input.Size = UDim2.new(1,-90,0,50)
		input.BackgroundColor3 = Color3.new(1,1,1)
		input.Font = Enum.Font.FredokaOne
		input.TextScaled = true
		input.PlaceholderText = "Code"
		input.Text = ""
		input.ClearTextOnFocus = false
		input.Parent = codeWindow
		local redeem = Style.button(codeWindow, "Einlösen", UDim2.new(0.5,-80,1,-70), offset(160,50), 24)
		local remote = Net.get("RedeemCode")
		redeem.Activated:Connect(function()
			remote:FireServer(input.Text)
			input.Text = ""
			codeWindow.Visible = false
		end)
		codeClose.Activated:Connect(function() codeWindow.Visible = false end)
		codeButton.Activated:Connect(function() codeWindow.Visible = not codeWindow.Visible end)
	end

	local function layout()
		local width = root.AbsoluteSize.X
		local top = math.max(6, 5 - root.AbsolutePosition.Y)
		local narrow = width < 640
		wallet.Position = offset(10,top)
		-- A centered bar needs the same clearance on both sides to leave room for the wallet.
		local available = if narrow then width - 24 else width - 440
		local barWidth = math.clamp(available, 0, 360)
		bar.Size = offset(barWidth, barWidth / 6)
		bar.Position = UDim2.new(0.5,0,0,top + (if narrow then 68 else 2))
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
		clip.Size = UDim2.fromScale(math.clamp(state.carpets / state.goal,0,1),1)
		shop.update(state)
		if state.finished then finish(state.elapsed) end
	end)
	Net.get("Reward").OnClientEvent:Connect(function(value: number) Popups.reward(wallet,value) end)
	Net.get("RunFinished").OnClientEvent:Connect(finish)
end
return {start = start}
