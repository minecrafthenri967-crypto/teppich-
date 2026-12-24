--!strict
-- Film: plays a list of scenes with a scripted camera, only on this client. It owns everything a film needs and gives
-- all of it back at every way out (end, skip, error, respawn): camera, movement, HUD, black bars, subtitles and props.
-- The scenes themselves are in FilmIntro and FilmFinale, their words and lengths in Config/Film.
local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Config = require(ReplicatedStorage.Shared.Config.Film)
local Format = require(ReplicatedStorage.Shared.Format)
local Global = require(ReplicatedStorage.Shared.Config.Global)
local Ui = require(script.Parent.Parent.Hud.Ui)
local Sfx = require(script.Parent.Parent.Wipe.Sfx) :: any

local BAR = 0.1 -- share of the screen of each black bar in landscape
local WIDEST, WIDEST_UPRIGHT = 1.5, 1.2 -- the picture shows at least this much width per height, so nobody is cut off on an upright phone

export type Stage = {
	folder: Folder, -- for props, destroyed with the film
	canvas: Frame, -- for things that fly over the picture, like confetti
	sound: (key: string, volume: number?, speed: number?) -> (),
	loop: (key: string, volume: number) -> AudioPlayer?, -- ends with the film at the latest
	shake: (strength: number) -> (),
	title: (shown: boolean) -> (),
	counter: (value: number?) -> (), -- nil hides it
	fade: (black: boolean, seconds: number) -> (),
	after: (fn: () -> ()) -> (), -- runs when the film is over, however it ends
}
export type Shot = {
	scene: Config.Scene,
	start: ((Stage) -> ())?,
	frame: (stage: Stage, t: number) -> (CFrame, number), -- seconds in the scene -> camera and its vertical angle of view
}
export type Options = {
	music: string?,
	musicAt: number?, -- seconds in the film at which the music sets in
	begin: ((Stage) -> ())?, -- before the first scene that is shown
	speak: ((who: string, seconds: number, mood: string) -> ())?, -- the speaker moves
	finish: (() -> CFrame)?, -- where the player's own view takes over; without it the view goes back to where it was
}

local Film = {}

---------------------------------------------------------------------------------------------------- helpers for scenes

function Film.smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- overshoots a little and settles: things that pop up
function Film.pop(x: number): number
	x = math.clamp(x, 0, 1) - 1
	return 1 + 2.7 * x ^ 3 + 1.7 * x ^ 2
end

-- a smooth path through points that are passed at given times; it starts and ends at rest
function Film.track(keys: { { any } }): (number) -> Vector3
	local n = #keys
	local function tangent(i: number): Vector3
		if i == 1 or i == n then return Vector3.zero end
		return (keys[i + 1][2] - keys[i - 1][2]) / (keys[i + 1][1] - keys[i - 1][1])
	end
	return function(t)
		if t <= keys[1][1] then return keys[1][2] end
		for i = 1, n - 1 do
			local a, b = keys[i], keys[i + 1]
			if t < b[1] then
				local span = b[1] - a[1]
				local s = (t - a[1]) / span
				local s2, s3 = s * s, s * s * s
				return a[2] * (2 * s3 - 3 * s2 + 1) + tangent(i) * span * (s3 - 2 * s2 + s) + b[2] * (3 * s2 - 2 * s3) + tangent(i + 1) * span * (s3 - s2)
			end
		end
		return keys[n][2]
	end
end

---------------------------------------------------------------------------------------------------- screen

local function screen(name: string, insets: Enum.ScreenInsets, order: number): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ScreenInsets = insets
	gui.DisplayOrder = order
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return gui
end

-- The loading screen (ReplicatedFirst.Loading) covers everything until the game says that the first picture stands.
function Film.openCurtain()
	Players.LocalPlayer:SetAttribute("GameReady", true)
end

-- loads sounds and props before the first scene, but never holds anybody up for long
function Film.preload(items: { any }, seconds: number)
	local ready = false
	task.spawn(function()
		pcall(function() ContentProvider:PreloadAsync(items) end)
		ready = true
	end)
	local stop = os.clock() + seconds
	while not ready and os.clock() < stop do task.wait(0.05) end
end

---------------------------------------------------------------------------------------------------- the player

local playing = false

-- true: watched to the end, false: skipped or broken off
function Film.play(shots: { Shot }, options: Options): boolean
	if playing then return false end
	playing = true
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	local camera = workspace.CurrentCamera :: Camera
	local calm = GuiService.ReducedMotionEnabled
	local state: "running" | "skipped" | "ended" = "running"

	local undo: { () -> () } = {}
	local function after(fn: () -> ()) table.insert(undo, fn) end
	local function connect(signal: RBXScriptSignal, fn: (...any) -> ())
		local connection = signal:Connect(fn)
		after(function() connection:Disconnect() end)
	end

	-- everything the player normally sees and does pauses
	player:SetAttribute("Cutscene", true)
	after(function() player:SetAttribute("Cutscene", nil) end)
	local bars = screen("FilmBars", Enum.ScreenInsets.None, 100)
	local words = screen("FilmWords", Enum.ScreenInsets.DeviceSafeInsets, 101)
	local function hideScreen(gui: Instance)
		if gui:IsA("ScreenGui") and gui.Enabled and gui ~= bars and gui ~= words and gui.Name ~= "Loading" and gui.Name ~= "CarpetJuice" then
			gui.Enabled = false
			after(function() gui.Enabled = true end)
		end
	end
	for _, gui in playerGui:GetChildren() do hideScreen(gui) end
	connect(playerGui.ChildAdded, hideScreen) -- scripts that start late create theirs during the film
	for _, kind in { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Chat, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.EmotesMenu, Enum.CoreGuiType.Health } do
		local ok, enabled = pcall(StarterGui.GetCoreGuiEnabled, StarterGui, kind)
		if ok and enabled then
			pcall(StarterGui.SetCoreGuiEnabled, StarterGui, kind, false)
			after(function() pcall(StarterGui.SetCoreGuiEnabled, StarterGui, kind, true) end)
		end
	end
	local touch = GuiService.TouchControlsEnabled
	GuiService.TouchControlsEnabled = false
	after(function() GuiService.TouchControlsEnabled = touch end)
	-- an anchored body cannot walk off, whichever controls the player uses
	local body = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if body and body:IsA("BasePart") then
		local anchored = body.Anchored
		body.Anchored = true
		after(function() body.Anchored = anchored end)
	end
	connect(player.CharacterAdded, function() state = "skipped" end) -- reset or respawn: straight back to the game

	-- nobody walks through the picture; restored below for everyone who is still there
	local names: { [Humanoid]: Enum.HumanoidDisplayDistanceType } = {}
	local function hidePeople(hidden: boolean)
		for _, other in Players:GetPlayers() do
			local character = other.Character
			if not character then continue end
			for _, d in character:GetDescendants() do
				if d:IsA("BasePart") or d:IsA("Decal") then d.LocalTransparencyModifier = if hidden then 1 else 0 end
			end
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			if humanoid and hidden and not names[humanoid] then
				names[humanoid] = humanoid.DisplayDistanceType
				humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			end
		end
	end
	after(function()
		hidePeople(false)
		for humanoid, before in names do humanoid.DisplayDistanceType = before end
	end)

	-- bars, subtitle, title, counter, skip button
	local function bar(y: number): Frame
		local frame = Ui.frame(bars, UDim2.fromScale(0, y), UDim2.fromScale(1, BAR))
		frame.AnchorPoint = Vector2.new(0, y)
		frame.BackgroundTransparency = 0
		frame.BackgroundColor3 = Color3.new(0, 0, 0)
		frame.ZIndex = 2
		return frame
	end
	local top, bottom = bar(0), bar(1)
	local black = Ui.frame(bars, UDim2.new(), UDim2.fromScale(1, 1))
	black.BackgroundTransparency, black.BackgroundColor3, black.ZIndex = 0, Color3.new(0, 0, 0), 3

	local function outline(label: TextLabel, thickness: number)
		local stroke = label:FindFirstChildOfClass("UIStroke")
		if stroke then stroke.Thickness = thickness end
	end
	local canvas = Ui.frame(words, UDim2.new(), UDim2.fromScale(1, 1))
	local scale = Instance.new("UIScale")
		scale.Parent = canvas
	local subtitle = Ui.text(canvas, "", UDim2.new(0.5, 0, 1, -14), UDim2.new(1, -80, 0, 104), 46, Ui.white)
	subtitle.AnchorPoint = Vector2.new(0.5, 1)
	subtitle.TextYAlignment = Enum.TextYAlignment.Bottom
	outline(subtitle, 4.5)
	local title = Ui.text(canvas, Config.title, UDim2.fromScale(0.5, 0.32), UDim2.new(1, -40, 0, 130), 118, Ui.white)
	Ui.burn(title, "yellow")
	outline(title, 8)
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Visible = false
	local titleBelow = Ui.text(canvas, Config.titleBelow, UDim2.new(0.5, 0, 0.32, 58), UDim2.new(1, -40, 0, 60), 50, Ui.white)
	titleBelow.AnchorPoint = Vector2.new(0.5, 0)
	titleBelow.Visible = false
	local counter, counterFace = Ui.card(canvas, UDim2.new(0.5, 0, 0.13, 0), UDim2.fromOffset(500, 98), "purple", 34)
	counter.AnchorPoint = Vector2.new(0.5, 0)
	counter.Visible = false
	Ui.icon(counter, "mountain", UDim2.fromOffset(-34, -18), 128)
	local count = Ui.text(counterFace, "", UDim2.fromOffset(92, 8), UDim2.new(1, -112, 1, -16), 70, Ui.white)
	local keyboard = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	local skip = Ui.button(canvas, UDim2.new(1, -18, 0, 14), UDim2.fromOffset(if keyboard then 340 else 230, 58), "blue", if keyboard then "Überspringen  [Leertaste]" else "Überspringen", nil, 24)
	skip.button.Name = "Skip"
	skip.button.AnchorPoint = Vector2.new(1, 0)
	skip.button.Modal = true -- frees the mouse pointer that the first person view locks
	skip.button.Activated:Connect(function() state = "skipped" end)
	local context, action = Instance.new("InputContext"), Instance.new("InputAction")
	context.Name = "FilmControls"
	context.Priority, context.Sink = 3000, true -- space must not make the player jump as well
	for _, key in { Enum.KeyCode.Space, Enum.KeyCode.ButtonB } do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = key
		binding.Parent = action
	end
	action.Pressed:Connect(function() state = "skipped" end)
	action.Parent = context
	context.Parent = ReplicatedStorage
	after(function() context:Destroy() end)

	local zoom = 1
	local function layout()
		local size = bars.AbsoluteSize
		if size.X < 50 then return end
		local upright = size.X < size.Y
		local picture = math.min(size.Y * (1 - 2 * BAR), size.X / (if upright then WIDEST_UPRIGHT else WIDEST))
		zoom = size.Y / picture
		local share = (1 - picture / size.Y) / 2
		top.Size, bottom.Size = UDim2.fromScale(1, share), UDim2.fromScale(1, share)
		-- on an upright phone the words stay next to the picture instead of the far edges of the screen
		local s = math.clamp(if upright then size.X / 760 else math.min(size.X / 1500, size.Y / 860), 0.36, 1.6)
		scale.Scale = s
		canvas.Size = UDim2.fromScale(1 / s, 1 / s)
		subtitle.Position = if upright then UDim2.fromScale(0.5, 1 - share + 0.02) else UDim2.new(0.5, 0, 1, -14)
		subtitle.AnchorPoint = Vector2.new(0.5, if upright then 0 else 1)
		subtitle.TextYAlignment = if upright then Enum.TextYAlignment.Top else Enum.TextYAlignment.Bottom
		subtitle.Size = UDim2.new(1, -80, 0, if upright then 160 else 104) -- three lines or two
		title.Position = UDim2.fromScale(0.5, if upright then share + 0.07 else 0.32)
		titleBelow.Position = title.Position + UDim2.fromOffset(0, if upright then 40 else 58)
		skip.button.Position = if upright then UDim2.new(1, -18, share - 0.02, -64) else UDim2.new(1, -18, 0, 14)
		counter.Position = UDim2.fromScale(0.5, share + 0.03)
	end
	layout()
	connect(bars:GetPropertyChangedSignal("AbsoluteSize"), layout)

	-- what scenes can use
	local folder = Instance.new("Folder")
	folder.Name = "LocalFilm"
	folder.Parent = workspace
	after(function() folder:Destroy() end)
	local function known(key: string): boolean
		return (Global.sounds :: any)[key] ~= nil
	end
	local trembling = 0
	local stage: Stage = {
		folder = folder,
		canvas = canvas,
		after = after,
		sound = function(key, volume, speed)
			if known(key) then Sfx.play(key, volume, speed or 1) end
		end,
		loop = function(key, volume)
			if not known(key) then return nil end
			local sound = Sfx.loop(key, volume) :: AudioPlayer
			sound:Play()
			after(function() sound:Destroy() end)
			return sound
		end,
		shake = function(strength) trembling = if calm then 0 else math.max(trembling, strength) end,
		title = function(shown)
			title.Visible, titleBelow.Visible = shown, shown
			if shown then
				Ui.pop(title, 0.2)
				Ui.pop(titleBelow, 0.2)
			end
		end,
		counter = function(value)
			counter.Visible = value ~= nil
			if value then count.Text = Format.count(value) end
			if value == 1_000_000 then Ui.pop(counter, 0.75) end
		end,
		fade = function(dark, seconds)
			TweenService:Create(black, TweenInfo.new(seconds), { BackgroundTransparency = if dark then 0 else 1 }):Play()
		end,
	}
	local function speak(line: Config.Cue)
		subtitle.Text = line.text
		Ui.pop(subtitle, 0.85)
		if options.speak then options.speak(line.who, math.clamp((utf8.len(line.text) or 0) * 0.045, 0.7, 3.5), line.mood) end
	end

	-- camera
	local viewBefore, fovBefore = camera.CFrame, camera.FieldOfView
	camera.CameraType = Enum.CameraType.Scriptable
	Film.openCurtain()
	stage.fade(false, 0.5)

	-- Studio only: Workspace attribute FilmStart = seconds to begin at, to look at a late scene (99 = no film at all)
	local offset = if RunService:IsStudio() then tonumber(workspace:GetAttribute("FilmStart")) or 0 else 0
	local began = os.clock() - offset
	if options.music and known(options.music) and Sfx.music then
		task.delay(math.max(0, (options.musicAt or 0) - offset), function()
			if state == "running" then Sfx.music("story", options.music) end
		end)
		after(function() Sfx.music("story", nil) end)
	end
	local ok, err = pcall(function()
		local sceneBegan = 0
		local begin = options.begin
		if begin then begin(stage) end
		for _, shot in shots do
			local scene = shot.scene
			if sceneBegan + scene.seconds > offset then
				subtitle.Text = ""
				if shot.start then shot.start(stage) end
				local nextLine = 1
				while true do
					local dt = RunService.RenderStepped:Wait()
					if state ~= "running" then return end
					local t = os.clock() - began - sceneBegan -- from the clock, so the pictures stay on the music
					if t >= scene.seconds then break end
					local line = scene.lines[nextLine]
					if line and t >= line.at then
						nextLine += 1
						speak(line)
					end
					hidePeople(true)
					UserInputService.MouseBehavior = Enum.MouseBehavior.Default
					UserInputService.MouseIconEnabled = true
					local view, fov = shot.frame(stage, t)
					if trembling > 0.004 then
						local x, y = math.noise(t * 31, 1) * trembling, math.noise(t * 29, 7) * trembling
						view *= CFrame.new(x, y, 0) * CFrame.Angles(y * 0.03, x * 0.03, x * 0.05)
						trembling *= math.exp(-dt * 4)
					end
					camera.CFrame = view
					camera.FieldOfView = math.min(115, math.deg(2 * math.atan(math.tan(math.rad(fov) / 2) * zoom)))
				end
			end
			sceneBegan += scene.seconds
		end
		state = "ended"
	end)
	if not ok then warn(`Film: {err}`) end

	-- give everything back; a skipped film changes the world behind a short blink
	local complete = state == "ended"
	if not complete then
		black.BackgroundTransparency = 0
		RunService.RenderStepped:Wait()
	end
	for i = #undo, 1, -1 do
		local fine, problem = pcall(undo[i])
		if not fine then warn(`Film: {problem}`) end
	end
	camera.FieldOfView = fovBefore
	camera.CFrame = if options.finish then options.finish() else viewBefore
	camera.CameraType = Enum.CameraType.Custom
	words:Destroy()
	local out = TweenInfo.new(0.45, Enum.EasingStyle.Quad)
	TweenService:Create(top, out, { Position = UDim2.fromScale(0, -0.4) }):Play()
	TweenService:Create(bottom, out, { Position = UDim2.fromScale(0, 1.4) }):Play()
	TweenService:Create(black, out, { BackgroundTransparency = 1 }):Play()
	task.delay(0.5, function() bars:Destroy() end)
	playing = false
	return complete
end

return Film
