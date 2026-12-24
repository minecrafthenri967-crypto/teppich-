--!strict
-- Dialogue: a speech box at the bottom with the speaker's portrait, text only. Lines queue up and go on by
-- themselves, so the player can keep working; F or a tap on the box skips ahead. During a film the queue waits.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Story = require(ReplicatedStorage.Shared.Config.Story)
local Ui = require(script.Parent.Parent.Hud.Ui)
local Sfx = require(script.Parent.Parent.Wipe.Sfx) :: any

local CHARS_PER_SECOND = 42
local player = Players.LocalPlayer

local Dialogue = {}
Dialogue.onSpeak = nil :: ((who: string, seconds: number, mood: string?) -> ())? -- the character in the world moves along

type Job = { lines: { Story.Line }, done: (() -> ())? }
local queue: { Job } = {}
local running = false
local skip = false
local cancelled = false

local box: Frame, tag: Frame, nameLabel: TextLabel, textLabel: TextLabel, viewport: ViewportFrame, hint: TextLabel
local shownWho = ""

-- where the story characters stand; guests only exist inside their decoration stage
local function findFigure(who: string): Model?
	local name = Story.speakers[who].model
	local stages = workspace:FindFirstChild("StoryStages")
	local figure = workspace:FindFirstChild(name) or (stages and stages:FindFirstChild(name, true))
	return if figure and figure:IsA("Model") then figure else nil
end

local function portrait(who: string)
	if shownWho == who then return end
	viewport:ClearAllChildren()
	shownWho = ""
	local figure = findFigure(who)
	if not figure then return end
	shownWho = who
	local copy = figure:Clone()
	for _, d in copy:GetDescendants() do
		if d:IsA("BasePart") then d.Anchored = true end
	end
	copy.Parent = viewport
	local head = copy:FindFirstChild("Head")
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	if head and head:IsA("BasePart") then
		local at = head.Position - Vector3.yAxis * 0.1
		camera.CFrame = CFrame.lookAt(at + head.CFrame.LookVector * 4.4 + Vector3.yAxis * 0.3, at)
	end
	camera.Parent = viewport
	viewport.CurrentCamera = camera
end

local function build()
	local root = player:WaitForChild("PlayerGui"):WaitForChild("CarpetGameHUD"):WaitForChild("HUD") :: Frame
	local face: Frame
	box, face = Ui.card(root, UDim2.new(0.5, 0, 1, -22), UDim2.fromOffset(820, 144), "glass")
	box.Name = "Dialogue"
	box.AnchorPoint = Vector2.new(0.5, 1)
	box.ZIndex = 4
	box.Visible = false
	local controls = root:WaitForChild("CarpetControls")
	local function place() box.Position = UDim2.new(0.5, 0, 1, -22 - (tonumber(controls:GetAttribute("BottomClear")) or 0)) end
	controls:GetAttributeChangedSignal("BottomClear"):Connect(place)
	place()
	local round = Ui.frame(box, UDim2.fromOffset(12, 12), UDim2.fromOffset(120, 120))
	round.BackgroundTransparency = 0
	round.BackgroundColor3 = Ui.white
	local sky = Instance.new("UIGradient")
	sky.Rotation, sky.Color = 90, ColorSequence.new(Ui.colors.blue[3], Ui.colors.blue[1])
	sky.Parent = round
	Ui.round(round, 18)
	local mask = Instance.new("CanvasGroup") -- a ViewportFrame alone is not clipped to the round corners
	mask.Size = UDim2.fromScale(1, 1)
	mask.BackgroundTransparency = 1
	Ui.round(mask, 18)
	mask.Parent = round
	viewport = Instance.new("ViewportFrame")
	viewport.Size = UDim2.fromScale(1, 1)
	viewport.BackgroundTransparency = 1
	viewport.Ambient = Color3.fromRGB(200, 190, 180)
	viewport.LightColor = Color3.fromRGB(255, 250, 235)
	viewport.LightDirection = Vector3.new(-1, -1, 1)
	viewport.Parent = mask
	local tagFace: Frame
	tag, tagFace = Ui.card(box, UDim2.fromOffset(148, 12), UDim2.fromOffset(190, 34), "white", 9)
	nameLabel = Ui.text(tagFace, "", UDim2.fromOffset(10, 2), UDim2.new(1, -20, 1, -4), 27, Ui.accent)
	textLabel = Ui.text(face, "", UDim2.fromOffset(150, 54), UDim2.new(1, -172, 1, -62), 31, nil, Enum.TextXAlignment.Left)
	textLabel.TextYAlignment = Enum.TextYAlignment.Top
	hint = Ui.text(face, "", UDim2.new(1, -154, 0, 4), UDim2.fromOffset(140, 26), 20, Ui.soft, Enum.TextXAlignment.Right)
	local touch = Instance.new("TextButton")
	touch.Name = "Weiter"
	touch.Text = ""
	touch.BackgroundTransparency = 1
	touch.Size = UDim2.fromScale(1, 1)
	touch.Activated:Connect(function() skip = true end)
	touch.Parent = box

	local context = Instance.new("InputContext")
	context.Name = "DialogueControls"
	local action = Instance.new("InputAction")
	action.Name = "SkipDialogue"
	for _, key in { Enum.KeyCode.F, Enum.KeyCode.ButtonB } do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = key
		binding.Parent = action
	end
	action.Parent = context
	action.Pressed:Connect(function() skip = true end)
	context.Parent = ReplicatedStorage
end

local function speak(line: Story.Line)
	portrait(line.who)
	nameLabel.Text = line.who
	hint.Text = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then "Tippen: weiter" else "F: weiter"
	textLabel.Text = line.text
	textLabel.MaxVisibleGraphemes = 0
	local total = utf8.len(line.text) or #line.text
	local shown = 0
	skip = false
	if Dialogue.onSpeak then Dialogue.onSpeak(line.who, total / CHARS_PER_SECOND, line.mood) end
	while shown < total and not skip do
		shown += RunService.Heartbeat:Wait() * CHARS_PER_SECOND
		textLabel.MaxVisibleGraphemes = math.floor(shown)
	end
	textLabel.MaxVisibleGraphemes = -1
	skip = cancelled
	local stop = os.clock() + 1.5 + total * 0.032
	while os.clock() < stop and not skip do RunService.Heartbeat:Wait() end
end

local function run()
	running = true
	if not box then build() end
	while #queue > 0 do
		while player:GetAttribute("Cutscene") do task.wait(0.1) end
		local job = table.remove(queue, 1) :: Job?
		if not job then break end -- interrupted while it waited
		if not box.Visible then
			Ui.pop(box, 0.8)
			Sfx.play("uiOpen", 0.4)
		end
		cancelled = false
		for _, line in job.lines do
			if cancelled then break end
			speak(line)
		end
		if job.done then task.spawn(job.done) end
	end
	box.Visible = false
	running = false
end

-- adds lines to the queue; done runs after the last one
function Dialogue.say(lines: { Story.Line }, done: (() -> ())?)
	table.insert(queue, { lines = lines, done = done })
	if not running then task.spawn(run) end
end

-- drops everything that is still waiting and ends the current speech (its done callbacks still run)
function Dialogue.interrupt()
	for _, job in queue do
		if job.done then task.spawn(job.done) end
	end
	table.clear(queue)
	cancelled = running
	skip = true
end

return Dialogue
