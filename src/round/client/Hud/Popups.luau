--!strict
local TweenService = game:GetService("TweenService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Texts = require(Shared.Texts)
local Format = require(Shared.Format)
local Style = require(script.Parent.Style)
local offset = UDim2.fromOffset

local function reward(wallet: Frame, money: number)
	local token = Style.frame(wallet, UDim2.new(0,8,1,2), offset(118,34))
	token.ZIndex = 3
	Style.coin(token, offset(0,4), 25)
	Style.label(token, string.format(Texts.hud_gain, Format.money(money)), offset(28,0), offset(90,34), 30).TextColor3 = Style.gold
	local scale = Instance.new("UIScale")
	scale.Scale = 0.4
	scale.Parent = token
	TweenService:Create(scale, TweenInfo.new(0.32,Enum.EasingStyle.Back,Enum.EasingDirection.Out), {Scale=1}):Play()
	task.delay(0.55, function()
		local exit = TweenService:Create(scale, TweenInfo.new(0.2), {Scale=0})
		exit.Completed:Once(function() token:Destroy() end)
		exit:Play()
	end)
end

local function finished(root: Frame, elapsed: number)
	local card, x = Style.window(root, UDim2.fromScale(0.5,0.5), UDim2.new(0.9,0,0,230))
	card.AnchorPoint = Vector2.new(0.5,0.5)
	card.ZIndex = 8
	x.Activated:Connect(function() card:Destroy() end)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(440,230)
	limit.Parent = card
	local seconds = math.floor(elapsed)
	local minutes = math.floor(seconds/60)
	local time = if minutes >= 60 then string.format("%d:%02d:%02d", math.floor(minutes/60), minutes%60, seconds%60)
		else string.format("%02d:%02d",minutes,seconds%60)
	local title = Style.label(card, string.upper(Texts.hud_finished), offset(20,18), UDim2.new(1,-90,0,65), 52)
	title.TextColor3 = Style.gold
	Style.label(card, string.format(Texts.hud_time,time), offset(20,92), UDim2.new(1,-40,0,40), 32)
	local close = Style.button(card, Texts.button_close, UDim2.new(0.5,-90,1,-72), offset(180,54), 24)
	close.Activated:Connect(function() card:Destroy() end)
end
return {reward = reward, finished = finished}
