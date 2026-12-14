--!strict
-- The hand-cleaning flow (spec 10e): unroll -> spray -> scrub -> squeegee -> roll up.
-- Input, camera and the step flow live here; looks are in the renderers, StepFx, StepHud and Rituals.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local Tweens = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Shared = game.ReplicatedStorage.Shared
local Net = require(Shared.Net)
local Types = require(Shared.Types)
local Global = require(Shared.Config.Global)
local Format = require(Shared.Format)
local Texts = require(Shared.Texts)
local Economy = require(Shared.Economy)
local CarpetSteps = require(Shared.CarpetSteps)
local GridRenderer = require(script.Parent.GridRenderer)
local MaskRenderer = require(script.Parent.MaskRenderer)
local ToolCursor = require(script.Parent.ToolCursor)
local Sfx = require(script.Parent.Sfx)
local StepFx = require(script.Parent.StepFx)
local Rituals = require(script.Parent.Rituals)
local StepHud = require(script.Parent.Parent.Hud.StepHud)

local WipeController = {}

-- tool model per step; scrub uses the bought tool
local STEP_MODELS = { spray = "sprayGun", squeegee = "squeegee" }

function WipeController.start()
	local player = Players.LocalPlayer
	local snapshot: Types.RunSnapshot? = nil
	Net.get("State").OnClientEvent:Connect(function(state) snapshot = state end)
	local hall = workspace:WaitForChild("Hall")
	local stations = hall:WaitForChild("Stations")
	local station: Instance? = nil
	repeat
		for _, candidate in stations:GetChildren() do
			if candidate:GetAttribute("OwnerUserId") == player.UserId then station = candidate break end
		end
		if not station then task.wait(0.1) end
	until station
	local carpet = station:WaitForChild("Carpet") :: BasePart
	local stand = station:WaitForChild("Stand") :: BasePart
	local point = station:WaitForChild("CameraPoint") :: BasePart
	local drop = hall:WaitForChild("PileDrop") :: BasePart
	local size = Global.gridSize
	local steps = CarpetSteps.new(Global.steps, size)
	local reveal = 0 -- last roll reveal, restored after a renderer fallback
	local renderer: any = (not Global.debugForceGridFallback and MaskRenderer.new(carpet, size)) or GridRenderer.new(carpet, size)
	-- A failing EditableImage call (memory, security) must not break the flow: fall back to the grid for good,
	-- rebuilt to the current state (previous layer everywhere, current layer where already done).
	local function render(method: string, ...: any)
		if method == "setReveal" then reveal = ... end
		local ok, err = pcall(renderer[method], renderer, ...)
		if not ok then
			warn("[Wipe] renderer failed, switching to grid fallback:", err)
			pcall(renderer.destroy, renderer)
			renderer = GridRenderer.new(carpet, size)
			local index = steps:index()
			if index > 1 then renderer:fill(Global.steps[index - 1].layer) end
			renderer:apply(steps:cleaned(), steps:step().layer)
			renderer:setReveal(reveal)
		end
	end
	render("setReveal", 0) -- rolled up until the player first steps on the mat
	local revealer = { setReveal = function(_, f: number) render("setReveal", f) end }
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = {carpet}
	local active: InputObject? = nil
	local previous: Vector2? = nil
	local started = os.clock()
	local awaitingReward = false
	local awaitingSince = 0
	local done = Net.get("CarpetDone")
	local phase: "unrolling" | "working" | "rolling" = "unrolling"
	local unrolledOnce = false
	local stars = 0
	local lastNewCell = os.clock()
	local missedShown = false
	local yaw: number? = nil -- squeegee turn, follows the pull direction
	local yawFrom: Vector2? = nil

	local cursor = ToolCursor.new(carpet, size)
	local fx = StepFx.new(carpet)
	local shake = 0

	-- Wipe mode: the player walks freely; standing on the own mat zooms onto the carpet and enables wiping.
	local inWipe = false
	local mustLeave = false -- after "Aufstehen" the player has to step off the mat before it works again
	local gui = Instance.new("ScreenGui")
	gui.Name = "WipeModeGui"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.Parent = player:WaitForChild("PlayerGui")
	local hud = StepHud.new(gui)
	local standUp = Instance.new("TextButton")
	standUp.AnchorPoint = Vector2.new(0.5, 1)
	standUp.Position = UDim2.new(0.5, 0, 1, -20)
	standUp.Size = UDim2.fromOffset(190, 56)
	standUp.BackgroundColor3 = Color3.fromRGB(255, 140, 40)
	standUp.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	standUp.TextScaled = true
	standUp.TextColor3 = Color3.new(1, 1, 1)
	standUp.Text = Texts.wipe_standUp
	standUp.Visible = false
	standUp.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = standUp
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromRGB(60, 30, 10)
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = standUp
	local function layoutActions()
		local paired = hud.rollUp.Visible
		standUp.AnchorPoint = Vector2.new(if paired then 1 else 0.5, 1)
		standUp.Position = UDim2.new(0.5, if paired then -4 else 0, 1, -20)
		standUp.Size = if paired then hud.rollUp.Size else UDim2.fromOffset(190, 56)
	end
	hud.rollUp:GetPropertyChangedSignal("Visible"):Connect(layoutActions)
	hud.rollUp:GetPropertyChangedSignal("Size"):Connect(layoutActions)

	local function setHidden(hidden: boolean)
		local character = player.Character
		if not character then return end
		for _, d in character:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then d.LocalTransparencyModifier = hidden and 1 or 0 end
		end
	end
	local function onMat(): boolean
		local character = player.Character
		-- lihfolk-ignore: findfirstchild-chain (result is nil-checked on the next line)
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then return false end
		local rel = stand.CFrame:PointToObjectSpace(root.Position)
		return math.abs(rel.X) <= stand.Size.X / 2 + 0.6 and math.abs(rel.Z) <= stand.Size.Z / 2 + 0.6
			and rel.Y > -1 and rel.Y < 6
	end
	local function setMode(on: boolean)
		if inWipe == on then return end
		inWipe = on
		standUp.Visible = on
		hud:setVisible(on)
		GuiService.TouchControlsEnabled = not on
		if on and not unrolledOnce then
			unrolledOnce = true
			task.spawn(function()
				Rituals.unroll(carpet, revealer, Global.ritualSeconds / 2)
				phase = "working"
			end)
		end
		if not on then
			-- progress stays; loops stop at once
			active = nil
			previous = nil
			fx:release()
			cursor:hide()
			setHidden(false)
			local camera = workspace.CurrentCamera
			if camera then
				camera.CameraType = Enum.CameraType.Custom
				camera.FieldOfView = 70
			end
		end
	end
	standUp.Activated:Connect(function()
		mustLeave = true
		setMode(false)
	end)
	RunService:BindToRenderStep("WipeCamera", Enum.RenderPriority.Camera.Value + 1, function()
		local on = onMat()
		if not on then mustLeave = false end
		setMode(on and not mustLeave)
		if not inWipe then return end
		setHidden(true) -- re-applied every frame because the default camera scripts also write it
		local camera = workspace.CurrentCamera
		if camera then
			camera.CameraType = Enum.CameraType.Scriptable
			camera.CFrame = point.CFrame * CFrame.new((math.random() - 0.5) * shake, (math.random() - 0.5) * shake, 0)
			shake *= 0.8
			camera.FieldOfView = math.deg(2 * math.atan(math.max(0.39, 0.49 * camera.ViewportSize.Y / math.max(1, camera.ViewportSize.X))))
		end
	end)

	local function cast(input: InputObject): RaycastResult?
		local camera = workspace.CurrentCamera
		if not camera then return nil end
		local inset = GuiService:GetGuiInset()
		local ray = camera:ViewportPointToRay(input.Position.X + inset.X, input.Position.Y + inset.Y)
		return workspace:Raycast(ray.Origin, ray.Direction * 100, params)
	end
	-- A Top SurfaceGui runs right toward -Z and down toward +X.
	local function uvOf(hit: RaycastResult): Vector2
		local pos = carpet.CFrame:PointToObjectSpace(hit.Position)
		return Vector2.new(0.5 - pos.Z / carpet.Size.Z, 0.5 + pos.X / carpet.Size.X)
	end
	local function modelFor(stepId: string, state: Types.RunSnapshot): string
		return STEP_MODELS[stepId] or state.toolId
	end
	local function radiusFor(state: Types.RunSnapshot): number
		return steps:step().radius or state.brushRadius
	end
	-- Mouse hover shows the tool before pressing; touch only shows it while the finger is down.
	local function hover(input: InputObject)
		local state = snapshot
		if not inWipe then return end
		local hit = state and not state.finished and phase == "working" and cast(input)
		if state and hit then
			cursor:show(hit.Position, radiusFor(state), modelFor(steps:step().id, state), false, yaw)
		else
			cursor:hide()
		end
	end

	local function finish()
		if phase ~= "working" then return end
		phase = "rolling"
		local earned = Economy.starsFor(steps:coverage())
		active = nil
		previous = nil
		fx:release()
		fx:showMissed({})
		cursor:hide()
		hud:showRollUp(false)
		render("fill", "clean")
		task.spawn(function()
			-- too early for the server: hold the carpet until the minimum time is over, never drop it
			while awaitingReward or os.clock() - started < (if snapshot then snapshot.minWipeSeconds else 0) do
				task.wait(0.05)
			end
			awaitingReward = true
			awaitingSince = os.clock()
			done:FireServer(earned)
			Sfx.play("coin", 0.9)
			shake = 0.2
			Rituals.rollUp(carpet, revealer, drop, Global.ritualSeconds / 2)
			steps:reset()
			render("reset")
			stars = 0
			missedShown = false
			yaw = nil
			hud:setStep(1)
			hud:setCoverage(0)
			hud:setStars(0)
			Rituals.unroll(carpet, revealer, Global.ritualSeconds / 2)
			phase = "working"
		end)
	end
	hud.rollUp.Activated:Connect(function()
		if steps:isFinal() and steps:coverage() >= Global.rollUpAt then finish() end
	end)

	local function progress()
		if steps:shouldAdvance() then
			local finishedId = steps:step().id
			render("apply", steps:advance(), Global.steps[steps:index() - 1].layer)
			previous = nil -- the next step must not draw a line from the old point
			yawFrom = nil
			fx:stepDone(finishedId)
			hud:setStep(steps:index())
			if active then fx:press(steps:step().id) end
		end
		local coverage = steps:coverage()
		hud:setCoverage(coverage)
		if steps:isFinal() then
			local n = Economy.starsFor(coverage)
			if n > stars then
				stars = n
				fx:star(n)
				hud:setStars(n)
			end
			hud:showRollUp(coverage >= Global.rollUpAt)
			if coverage >= Global.autoRollAt then finish() end
		end
	end

	local function sample(input: InputObject)
		local state = snapshot
		if not inWipe or phase ~= "working" or not state or state.finished then return end
		local hit = cast(input)
		if not hit then previous = nil yawFrom = nil cursor:hide() return end
		local step = steps:step()
		local uv = uvOf(hit)
		if step.id == "squeegee" then
			if not yawFrom then
				yawFrom = uv
			elseif ((uv - yawFrom :: Vector2).Magnitude * size > 2) then
				-- carpet-local pull direction: x = v * Size.X, z = -u * Size.Z
				local d = uv - yawFrom :: Vector2
				yaw = math.atan2(-d.Y * carpet.Size.X, d.X * carpet.Size.Z)
				yawFrom = uv
			end
		end
		local moving = previous ~= nil
		cursor:show(hit.Position, radiusFor(state), modelFor(step.id, state), moving, if step.id == "squeegee" then yaw else nil)
		fx:stroke(step.id, hit.Position, moving, cursor:nozzle())
		local from = previous or uv
		local fresh = steps:paint(from.X, from.Y, uv.X, uv.Y, radiusFor(state))
		previous = uv
		if #fresh > 0 then
			render("apply", fresh, step.layer)
			lastNewCell = os.clock()
			if missedShown then
				missedShown = false
				fx:showMissed({})
			end
			progress()
		end
	end
	UIS.InputBegan:Connect(function(input, processed)
		if active or processed or not inWipe or phase ~= "working" then return end
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			active = input
			fx:press(steps:step().id)
			sample(input)
		end
	end)
	UIS.InputChanged:Connect(function(input, processed)
		if active and (input == active or (active.UserInputType == Enum.UserInputType.MouseButton1
			and input.UserInputType == Enum.UserInputType.MouseMovement)) then
			if processed then previous = nil else sample(input) end
		elseif not active and input.UserInputType == Enum.UserInputType.MouseMovement then
			if processed then cursor:hide() else hover(input) end
		end
	end)
	UIS.InputEnded:Connect(function(input)
		if input == active then
			active = nil
			previous = nil
			yawFrom = nil
			fx:release()
			if input.UserInputType == Enum.UserInputType.Touch then cursor:hide() end
		end
	end)
	UIS.WindowFocusReleased:Connect(function()
		active = nil
		previous = nil
		fx:release()
	end)
	Net.get("Reward").OnClientEvent:Connect(function(money)
		awaitingReward = false
		started = os.clock()
		local popup = Instance.new("BillboardGui")
		popup.Size = UDim2.fromOffset(150, 42)
		popup.StudsOffsetWorldSpace = Vector3.yAxis
		popup.AlwaysOnTop = true
		popup.Parent = carpet
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.TextScaled = true
		label.TextStrokeTransparency = 0.3
		label.TextColor3 = Color3.fromRGB(255, 227, 98)
		label.Text = `+{Format.money(money)} {Texts.hud_money}`
		label.Parent = popup
		Tweens:Create(popup, TweenInfo.new(0.8), {StudsOffsetWorldSpace = Vector3.yAxis * 3}):Play()
		Debris:AddItem(popup, 0.8)
	end)
	RunService.Heartbeat:Connect(function()
		-- The server sends no Reward when it rejects a carpet; don't wait for it forever.
		if awaitingReward and os.clock() - awaitingSince > 3 then
			awaitingReward = false
			started = awaitingSince
		end
		-- missed spots: final step, nearly done, no new cell for a moment
		if phase == "working" and not missedShown and steps:isFinal() and steps:coverage() >= Global.missedShowAt
			and os.clock() - lastNewCell >= Global.missedIdleSeconds then
			missedShown = true
			fx:showMissed(steps:missedSpots(Global.missedBlock, Global.missedMax, Global.missedBlock ^ 2 / 4))
		end
	end)
end

return WipeController
