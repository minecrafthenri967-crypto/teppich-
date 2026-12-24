--!strict
-- StepHud: the cleaning tracker at the lower edge: the four steps with their progress and three stars.
local Shared = game:GetService("ReplicatedStorage").Shared
local Input = game:GetService("UserInputService")
local Global = require(Shared.Config.Global)
local Texts = require(Shared.Texts)
local Juice = require(script.Parent.Juice)
local Ui = require(script.Parent.Ui)

local StepHud = {}
StepHud.__index = StepHud

local STEPS = { { icon = "hose", name = "Abspülen" }, { icon = "shampoo", name = "Einseifen" }, { icon = "scrub", name = "Bürsten" }, { icon = "squeegee", name = "Abziehen" } }
local CELL = 216
type Chip = { cell: Frame, icon: ImageLabel, label: TextLabel, percent: TextLabel, fill: (number, boolean?) -> () }

export type StepHud = typeof(setmetatable({} :: {
	root: Frame, chips: { Chip }, stars: { ImageLabel },
	batch: Frame, batchText: TextLabel, rollUp: TextButton, wantRollUp: boolean, index: number, earned: number,
}, StepHud))

function StepHud.new(parent: Frame): StepHud
	local root, face = Ui.card(parent, UDim2.new(), UDim2.fromOffset(24 + 4 * CELL + 126, 88), "glass")
	root.Name = "StepHud"
	root.Visible = false
	local chips: { Chip } = {}
	for i, step in STEPS do
		local cell = Ui.frame(face, UDim2.fromOffset(12 + (i - 1) * CELL, 10), UDim2.fromOffset(CELL - 8, 68))
		cell.BackgroundColor3 = Ui.colors.white[1]
		Ui.round(cell, 11)
		local _, fill = Ui.bar(cell, UDim2.fromOffset(12, 53), UDim2.fromOffset(CELL - 32, 7), "green")
		chips[i] = {
			cell = cell, fill = fill,
			icon = Ui.glyph(cell, step.icon, UDim2.fromOffset(11, 12), 30),
			label = Ui.text(cell, step.name, UDim2.fromOffset(48, 8), UDim2.fromOffset(94, 38), 27, nil, Enum.TextXAlignment.Left),
			percent = Ui.text(cell, "", UDim2.fromOffset(146, 12), UDim2.fromOffset(52, 30), 18, Ui.accent, Enum.TextXAlignment.Right),
		}
	end
	local stars = {}
	for i = 1, 3 do stars[i] = Juice.image(face, "starEmpty", UDim2.fromOffset(34 + 4 * CELL + (i - 1) * 38, 44), 38) end
	local batch, batchFace = Ui.card(root, UDim2.new(0.5, 0, 0, -44), UDim2.fromOffset(210, 38), "glass", 12)
	batch.AnchorPoint = Vector2.new(0.5, 0)
	batch.Visible = false
	local batchText = Ui.text(batchFace, "", UDim2.fromOffset(8, 4), UDim2.new(1, -16, 1, -8), 21, Ui.white)
	local rollUp = Ui.button(parent, UDim2.new(0.5, 0, 1, -28), UDim2.fromOffset(330, 76), "green", Texts.wipe_rollUp, nil, 36)
	rollUp.button.Name = "RollUp"
	rollUp.button.AnchorPoint = Vector2.new(0.5, 1)
	rollUp.button.Visible = false
	local function caption()
		if not rollUp.caption then return end
		local touch = Input.PreferredInput == Enum.PreferredInput.Touch
		local pad = Input.PreferredInput == Enum.PreferredInput.Gamepad
		rollUp.caption.Text = if touch then "Aufrollen" elseif pad then "Aufrollen [X]" else Texts.wipe_rollUp
		rollUp.button.Size = if touch then UDim2.fromOffset(300, 92) else UDim2.fromOffset(330, 76)
	end
	-- at the lower edge; on touch screens the thumbs need that, so it goes below the mountain's progress
	local function place()
		local below = parent:GetAttribute("StepsBelow") == true
		root.AnchorPoint = Vector2.new(0.5, if below then 1 else 0)
		root.Position = if below then UDim2.new(0.5, 0, 1, -22) else UDim2.new(0.5, 0, 0, parent:GetAttribute("StepTop") or 134)
		batch.Position = if below then UDim2.new(0.5, 0, 0, -44) else UDim2.new(0.5, 0, 1, 6)
		-- others at the lower edge stay above it (attribute BottomClear)
		local clear = if below and root.Visible then 118 else 0
		parent:SetAttribute("BottomClear", clear)
		rollUp.button.Position = UDim2.new(0.5, 0, 1, -28 - clear - (if below and batch.Visible then 46 else 0))
	end
	for _, name in { "StepTop", "StepsBelow" } do parent:GetAttributeChangedSignal(name):Connect(place) end
	for _, thing in { root, batch } do thing:GetPropertyChangedSignal("Visible"):Connect(place) end
	place()
	Input:GetPropertyChangedSignal("PreferredInput"):Connect(caption)
	caption()
	local self: StepHud = setmetatable({
		root = root, chips = chips, stars = stars, batch = batch, batchText = batchText, rollUp = rollUp.button, wantRollUp = false, index = 0, earned = 0,
	}, StepHud)
	self:setStep(1)
	return self
end

function StepHud.setStep(self: StepHud, index: number)
	for i, chip in self.chips do
		local now, over = i == index, i < index
		chip.cell.BackgroundTransparency = if now then 0 else 1
		Juice.setGlyph(chip.icon, if over then "check" else STEPS[i].icon)
		chip.icon.ImageColor3 = if now or over then Ui.accent else Ui.soft
		chip.label.TextColor3 = if now then Ui.words else Ui.soft
		chip.percent.Text = ""
		chip.fill(if over then 1 else 0, true)
		if self.root.Visible and now and index > self.index then Ui.pop(chip.cell, 0.85) end
	end
	self.index = index
	local controls = self.root.Parent
	if controls then controls:SetAttribute("CleanStep", Global.steps[index].id) end -- the guide explains the step
end

-- share of the whole carpet, over all four steps
function StepHud.setProgress(self: StepHud, fraction: number)
	local chip, share = self.chips[self.index], math.clamp(fraction * #STEPS - (self.index - 1), 0, 1)
	chip.fill(share)
	chip.percent.Text = string.format("%d %%", math.floor(share * 100))
	local controls = self.root.Parent
	if controls then controls:SetAttribute("CleanProgress", fraction) end -- the guide notices when somebody is stuck
end

function StepHud.setStars(self: StepHud, n: number)
	for i, star in self.stars do
		Ui.setIcon(star, if i <= n then "star" else "starEmpty")
		if i > self.earned and i <= n then
			Ui.pop(star, 2.6)
			Juice.burst(star, { "glint" }, 6, 70)
		end
	end
	self.earned = n
end

-- which carpet of the batch is being cleaned; nothing for a single one
function StepHud.setBatch(self: StepHud, index: number, count: number)
	self.batch.Visible = count > 1
	self.batchText.Text = `Teppich {index} von {count}`
end

function StepHud.showRollUp(self: StepHud, visible: boolean)
	self.wantRollUp = visible
	local show = self.root.Visible and visible
	if self.rollUp.Visible == show then return end
	if show then Ui.pop(self.rollUp) else self.rollUp.Visible = false end
end

function StepHud.setVisible(self: StepHud, on: boolean)
	if on then Ui.pop(self.root, 0.85) else self.root.Visible = false end
	self:showRollUp(self.wantRollUp)
end

return StepHud
