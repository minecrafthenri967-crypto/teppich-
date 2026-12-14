--!strict
-- shortcut: stub, replaced by Task 7 (Astra)
-- Same interface as Task 7; plain labels and a plain roll-up button so the flow is playable.
local Shared = game:GetService("ReplicatedStorage").Shared
local Global = require(Shared.Config.Global)
local Texts = require(Shared.Texts)

local StepHud = {}
StepHud.__index = StepHud

export type StepHud = typeof(setmetatable({} :: {
	root: Frame,
	hint: TextLabel,
	percent: TextLabel,
	rollUp: TextButton,
	wantRollUp: boolean,
	coverage: number,
	stars: number,
}, StepHud))

local function label(parent: Instance, y: number, height: number): TextLabel
	local l = Instance.new("TextLabel")
	l.AnchorPoint = Vector2.new(0.5, 0)
	l.Position = UDim2.new(0.5, 0, 0, y)
	l.Size = UDim2.new(1, 0, 0, height)
	l.BackgroundTransparency = 1
	l.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	l.TextScaled = true
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextStrokeTransparency = 0
	l.Parent = parent
	return l
end

function StepHud.new(parent: ScreenGui): StepHud
	local root = Instance.new("Frame")
	root.Name = "StepHud"
	root.AnchorPoint = Vector2.new(0.5, 0)
	root.Position = UDim2.new(0.5, 0, 0, 70) -- below the carpet counter bar
	root.Size = UDim2.fromOffset(320, 72)
	root.BackgroundTransparency = 1
	root.Visible = false
	root.Parent = parent
	local percent = label(root, 0, 40)
	local hint = label(root, 42, 30)
	local rollUp = Instance.new("TextButton")
	-- bottom bar next to "Aufstehen": a button over the carpet would swallow wipe input
	rollUp.AnchorPoint = Vector2.new(0, 1)
	rollUp.Position = UDim2.new(0.5, 110, 1, -20)
	rollUp.Size = UDim2.fromOffset(200, 56)
	rollUp.BackgroundColor3 = Color3.fromRGB(90, 200, 60)
	rollUp.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	rollUp.TextScaled = true
	rollUp.TextColor3 = Color3.new(1, 1, 1)
	rollUp.Text = Texts.wipe_rollUp
	rollUp.Visible = false
	rollUp.Parent = parent
	local self = setmetatable({ root = root, hint = hint, percent = percent, rollUp = rollUp, wantRollUp = false, coverage = 0, stars = 0 }, StepHud)
	self:setStep(1)
	self:setCoverage(0)
	return self
end

local function refresh(self: StepHud)
	self.percent.Text = string.format(Texts.wipe_percent, math.floor(self.coverage * 100)) .. " " .. string.rep("★", self.stars)
end

function StepHud.setStep(self: StepHud, index: number)
	local step = Global.steps[index]
	self.hint.Text = if step then (Texts :: any)["wipe_" .. step.id] or "" else ""
end

function StepHud.setCoverage(self: StepHud, c: number)
	self.coverage = c
	refresh(self)
end

function StepHud.setStars(self: StepHud, n: number)
	self.stars = n
	refresh(self)
end

function StepHud.showRollUp(self: StepHud, visible: boolean)
	self.wantRollUp = visible
	self.rollUp.Visible = visible and self.root.Visible
end

function StepHud.setVisible(self: StepHud, on: boolean)
	self.root.Visible = on
	self.rollUp.Visible = on and self.wantRollUp
end

return StepHud
