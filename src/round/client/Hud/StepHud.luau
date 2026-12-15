--!strict
local Tweens = game:GetService("TweenService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Global = require(Shared.Config.Global)
local Texts = require(Shared.Texts)
local Style = require(script.Parent.Style)

local StepHud = {}
StepHud.__index = StepHud
local offset = UDim2.fromOffset

export type StepHud = typeof(setmetatable({} :: {
	root: Frame, hint: TextLabel, percent: TextLabel, rollUp: ImageButton,
	badges: {ImageLabel}, checks: {TextLabel}, stars: {ImageLabel}, clip: Frame,
	wantRollUp: boolean, index: number, earned: number, pulse: Tween,
}, StepHud))

local function pop(image: ImageLabel, target: number)
	local scale = image:FindFirstChildOfClass("UIScale")
	if scale then
		scale.Scale = target * 1.24
		Tweens:Create(scale, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = target}):Play()
	end
end

function StepHud.new(parent: ScreenGui): StepHud
	local root = Style.frame(parent, offset(0, 0), offset(346, 52))
	root.Name = "StepHud"
	root.AnchorPoint = Vector2.new(0.5, 0)
	root.Visible = false
	local badges, checks, stars = {}, {}, {}
	for i, key in {"stepSpray", "stepShampoo", "stepScrub", "stepSqueegee"} do
		local badge = Style.image(root, key, offset(19 + (i - 1) * 36, 20), offset(34, 35))
		badge.AnchorPoint = Vector2.new(0.5, 0.5)
		Instance.new("UIScale").Parent = badge
		badges[i] = badge
		local check = Style.label(badge, Texts.wipe_check, UDim2.fromScale(0.48, 0.48), UDim2.fromScale(0.54, 0.54), 20)
		check.TextColor3 = Style.green
		checks[i] = check
		if i > 3 then continue end
		local star = Style.image(root, "starEmpty", offset(282 + (i - 1) * 24, 21), offset(24, 24))
		star.AnchorPoint = Vector2.new(0.5, 0.5)
		Instance.new("UIScale").Parent = star
		stars[i] = star
	end
	local bar = Style.image(root, "barFrame", offset(146, 0), offset(120, 32), {165, 55, 1100, 142}, 0.14)
	local track = Style.frame(bar, UDim2.new(0, 23, 0.19, 0), UDim2.new(1, -28, 0.62, 0))
	local clip = Style.frame(track, offset(0, 0), UDim2.fromScale(0, 1))
	clip.ClipsDescendants = true
	Style.image(clip, "barFill", offset(0, 0), offset(92, 20), {70, 50, 1063, 100}, 0.14)
	local percent = Style.label(bar, "", offset(6, 0), UDim2.new(1, -9, 1, 0), 25)
	percent.ZIndex = 3
	local hint = Style.label(root, "", offset(0, 35), offset(346, 18), 17)
	local rollUp = Style.button(parent, Texts.wipe_rollUp, UDim2.new(0.5, 4, 1, -20), offset(148, 50))
	rollUp.AnchorPoint = Vector2.new(0, 1)
	rollUp.Visible = false
	local scale = Instance.new("UIScale")
	scale.Parent = rollUp
	local pulse = Tweens:Create(scale, TweenInfo.new(0.65, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {Scale = 1.025})
	local function layout()
		local width = parent.AbsoluteSize.X
		local narrow = width < 640
		local counterWidth = math.clamp(width - (if narrow then 24 else 440), 0, 360)
		root.Position = UDim2.new(0.5, 0, 0, (if narrow then 74 else 8) + counterWidth / 6)
		rollUp.Size = offset(math.clamp(width / 2 - 12, 72, 148), 50)
	end
	parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	layout()
	local self: StepHud = setmetatable({root = root, hint = hint, percent = percent, rollUp = rollUp,
		badges = badges, checks = checks, stars = stars, clip = clip, index = 0, earned = 0,
		wantRollUp = false, pulse = pulse}, StepHud)
	self:setStep(1)
	self:setCoverage(0)
	return self
end

function StepHud.setStep(self: StepHud, index: number)
	for i, badge in self.badges do
		local target = if i == index then 1.12 else 0.82
		local scale = badge:FindFirstChildOfClass("UIScale")
		if scale then scale.Scale = target end
		badge.ImageTransparency = if i > index then 0.48 else 0
		self.checks[i].Visible = i < index
		if i == self.index and i < index then pop(badge, target) end
	end
	self.index = index
	self.hint.Text = (Texts :: any)["wipe_" .. Global.steps[index].id]
end

function StepHud.setCoverage(self: StepHud, c: number)
	self.percent.Text = string.format(Texts.wipe_percent, math.floor(c * 100))
	self.clip.Size = UDim2.fromScale(math.clamp(c, 0, 1), 1)
end

function StepHud.setStars(self: StepHud, n: number)
	for i, star in self.stars do
		star.Image = if i <= n then Global.uiImages.starFull else Global.uiImages.starEmpty
		if i > self.earned and i <= n then pop(star, 1) end
	end
	self.earned = n
end

function StepHud.showRollUp(self: StepHud, visible: boolean)
	self.wantRollUp = visible
	local show = self.root.Visible and visible
	if self.rollUp.Visible == show then return end
	self.rollUp.Visible = show
	if show then self.pulse:Play() else self.pulse:Cancel() end
end

function StepHud.setVisible(self: StepHud, on: boolean)
	self.root.Visible = on
	self:showRollUp(self.wantRollUp)
end

return StepHud
