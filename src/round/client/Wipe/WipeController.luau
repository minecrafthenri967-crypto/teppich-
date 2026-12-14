--!strict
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
local WipeGrid = require(Shared.WipeGrid)
local GridRenderer = require(script.Parent.GridRenderer)
local MaskRenderer = require(script.Parent.MaskRenderer)
local ToolCursor = require(script.Parent.ToolCursor)
local Sfx = require(script.Parent.Sfx)

local WipeController = {}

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
	local renderer: any = (not Global.debugForceGridFallback and MaskRenderer.new(carpet, size)) or GridRenderer.new(carpet, size)
	-- A failing EditableImage call (memory, security) must not break the wipe loop: fall back to the grid for good.
	local function render(method: string, ...: any)
		local ok, err = pcall(renderer[method], renderer, ...)
		if not ok then
			warn("[Wipe] renderer failed, switching to grid fallback:", err)
			pcall(renderer.destroy, renderer)
			renderer = GridRenderer.new(carpet, size)
		end
	end
	local grid = WipeGrid.new(size)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = {carpet}
	local active: InputObject? = nil
	local previous: Vector2? = nil
	local started = os.clock()
	local awaitingReward = false
	local awaitingSince = 0
	local done = Net.get("CarpetDone")

	local cursor = ToolCursor.new(carpet, size)
	-- shortcut: fun-test core modes (spec 10d), switched live by a Studio-only button
	local mode: string = Global.coreMode
	local shake = 0

	-- Wipe mode: the player walks freely; standing on the own mat zooms onto the carpet and enables wiping.
	local inWipe = false
	local mustLeave = false -- after "Aufstehen" the player has to step off the mat before it works again
	local gui = Instance.new("ScreenGui")
	gui.Name = "WipeModeGui"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.Parent = player:WaitForChild("PlayerGui")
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
	local hint = Instance.new("TextLabel")
	hint.AnchorPoint = Vector2.new(0.5, 0)
	hint.Position = UDim2.new(0.5, 0, 0.22, 0)
	hint.Size = UDim2.new(0.7, 0, 0, 44)
	hint.BackgroundTransparency = 1
	hint.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	hint.TextScaled = true
	hint.TextColor3 = Color3.new(1, 1, 1)
	hint.TextStrokeTransparency = 0
	hint.Text = Texts.wipe_foamHint
	hint.Visible = false
	hint.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = standUp
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromRGB(60, 30, 10)
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = standUp

	if RunService:IsStudio() then
		local switch = standUp:Clone()
		switch.AnchorPoint = Vector2.new(1, 0)
		switch.Position = UDim2.new(1, -16, 0, 90)
		switch.Size = UDim2.fromOffset(200, 48)
		switch.Visible = true
		switch.Text = "Modus: " .. Global.coreMode
		switch.Parent = gui
		local order = { "wipe", "beat", "spray" }
		switch.Activated:Connect(function()
			local i = (table.find(order, mode) or 1) % #order + 1
			mode = order[i]
			switch.Text = "Modus: " .. mode
		end)
	end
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
		GuiService.TouchControlsEnabled = not on
		if not on then
			active = nil
			previous = nil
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
	-- Mouse hover shows the tool before pressing; touch only shows it while the finger is down.
	local function hover(input: InputObject)
		local state = snapshot
		if not inWipe then return end
		local hit = state and not state.finished and cast(input)
		if state and hit then cursor:show(hit.Position, state.brushRadius, state.toolId, false) else cursor:hide() end
	end

	-- Step 1 of 2 (spec 10d): one tap on the carpet foams it; only a foamed carpet can be wiped.
	local foamed = false
	local foaming = false
	-- A Top SurfaceGui runs right toward -Z and down toward +X.
	local function uvOf(hit: RaycastResult): Vector2
		local pos = carpet.CFrame:PointToObjectSpace(hit.Position)
		return Vector2.new(0.5 - pos.Z / carpet.Size.Z, 0.5 + pos.X / carpet.Size.X)
	end
	local function burst(at: Vector3, color: Color3, count: number, speed: number)
		local attach = Instance.new("Attachment")
		attach.WorldPosition = at
		attach.Parent = carpet
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Color = ColorSequence.new(color)
		e.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 2.2)})
		e.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1)})
		e.Lifetime = NumberRange.new(0.4, 0.9)
		e.Speed = NumberRange.new(speed * 0.5, speed)
		e.SpreadAngle = Vector2.new(70, 70)
		e.EmissionDirection = Enum.NormalId.Top
		e.Enabled = false
		e.Parent = attach
		e:Emit(count)
		Debris:AddItem(attach, 1.2)
	end
	-- Fun-test "beat": every tap is a carpet-beater hit that knocks a big round patch clean.
	local function beatHit(hit: RaycastResult)
		local uv = uvOf(hit)
		render("apply", grid:paintStroke(uv.X, uv.Y, uv.X, uv.Y, Global.beatRadius), "clean")
		Sfx.play("beatWhump", 1)
		Sfx.play("beatThump", 0.7)
		shake = 0.35
		burst(hit.Position, Color3.fromRGB(70, 58, 48), 18, 9)
		for _ = 1, 5 do
			local chunk = Instance.new("Part")
			chunk.Size = Vector3.one * (0.12 + math.random() * 0.15)
			chunk.Color = Color3.fromRGB(45 + math.random(20), 36, 30)
			chunk.CanCollide = false
			chunk.CanQuery = false
			chunk.CFrame = CFrame.new(hit.Position + Vector3.yAxis * 0.2)
			chunk.AssemblyLinearVelocity = Vector3.new(math.random(-8, 8), math.random(10, 16), math.random(-8, 8))
			chunk.Parent = workspace
			Debris:AddItem(chunk, 1.2)
		end
	end
	-- Fun-test "spray": holding fires a pressure-washer jet; water mist where it lands.
	local sprayLoop: AudioPlayer? = nil
	local lastMist = 0
	local function sprayAt(at: Vector3)
		if os.clock() - lastMist < 0.05 then return end
		lastMist = os.clock()
		burst(at, Color3.fromRGB(200, 230, 255), 4, 6)
	end
	local function sprayStart()
		if sprayLoop then return end
		local loop = Sfx.loop("spray", 0.8)
		loop:Play()
		sprayLoop = loop
	end
	local function sprayStop()
		if sprayLoop then sprayLoop:Destroy() sprayLoop = nil end
	end
	local function sample(input: InputObject)
		local state = snapshot
		if not inWipe or (mode == "wipe" and not foamed) or not state or state.finished then return end
		local hit = cast(input)
		if not hit then previous = nil cursor:hide() return end
		local radius = if mode == "spray" then Global.sprayRadius else state.brushRadius
		if mode == "wipe" then cursor:show(hit.Position, radius, state.toolId, previous ~= nil) else cursor:hide() end
		if mode == "spray" then sprayAt(hit.Position) end
		local uv = uvOf(hit)
		local from = previous or uv
		render("apply", grid:paintStroke(from.X, from.Y, uv.X, uv.Y, radius), "clean")
		previous = uv
	end
	local function foam(at: Vector2)
		foaming = true
		-- the foam visibly spreads from the tap point, then the baked foam layer takes over
		local surface = carpet:FindFirstChild("WipeSurface")
		local base = surface and surface:FindFirstChildWhichIsA("ImageLabel")
		if base then
			local puff = Instance.new("ImageLabel")
			puff.BackgroundTransparency = 1
			puff.Image = Global.images.foam
			puff.AnchorPoint = Vector2.new(0.5, 0.5)
			puff.Position = UDim2.fromScale(at.X, at.Y)
			puff.Size = UDim2.fromScale(0.05, 0.05)
			puff.ZIndex = 5
			puff.Parent = base
			Tweens:Create(puff, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Size = UDim2.fromScale(2.4, 2.4)}):Play()
			Tweens:Create(puff, TweenInfo.new(0.2, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, 0.4), {ImageTransparency = 1}):Play()
			Debris:AddItem(puff, 0.7)
		end
		task.delay(0.35, function()
			render("fill", "foam")
			foaming = false
			foamed = true
		end)
		local splash = Instance.new("ParticleEmitter")
		splash.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		splash.Color = ColorSequence.new(Color3.new(1, 1, 1))
		splash.Size = NumberSequence.new(0.6, 0)
		splash.Lifetime = NumberRange.new(0.4, 0.7)
		splash.Speed = NumberRange.new(4, 8)
		splash.SpreadAngle = Vector2.new(80, 80)
		splash.Enabled = false
		splash.Parent = carpet
		splash:Emit(40)
		Debris:AddItem(splash, 1)
	end
	UIS.InputBegan:Connect(function(input, processed)
		if active or processed or not inWipe then return end
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			if mode == "beat" then
				local hit = cast(input)
				if hit then beatHit(hit) end
				return
			end
			if mode == "spray" then sprayStart() end
			if mode == "wipe" and not foamed then
				local hit = not foaming and cast(input)
				if hit then foam(uvOf(hit)) end
				return
			end
			active = input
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
			sprayStop()
			previous = nil
			if input.UserInputType == Enum.UserInputType.Touch then cursor:hide() end
		end
	end)
	UIS.WindowFocusReleased:Connect(function() active = nil previous = nil end)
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
		hint.Visible = inWipe and mode == "wipe" and not foamed
		if not inWipe then sprayStop() end
		local state = snapshot
		-- The server sends no Reward when it rejects a carpet; don't wait for it forever.
		if awaitingReward and os.clock() - awaitingSince > 3 then
			awaitingReward = false
			started = awaitingSince
		end
		if not state or state.finished or awaitingReward or grid:coverage() < Global.cleanThreshold
			or os.clock() - started < state.minWipeSeconds then return end
		awaitingReward = true
		awaitingSince = os.clock()
		done:FireServer()
		Sfx.play("coin", 0.9)
		shake = 0.2
		burst(carpet.Position, Color3.fromRGB(255, 215, 80), 25, 14)
		local roll = Instance.new("Part")
		roll.Shape = Enum.PartType.Cylinder
		roll.Material = Enum.Material.Fabric
		roll.Color = Color3.fromRGB(241, 194, 110)
		roll.Size = Vector3.new(carpet.Size.X, 0.65, 0.65)
		roll.Anchored = true
		roll.CanCollide = false
		roll.CanQuery = false
		roll.CFrame = carpet.CFrame * CFrame.new(0, 0.4, 0)
		roll.Parent = workspace
		local flash = Instance.new("Highlight")
		flash.FillColor = Color3.new(1, 1, 1)
		flash.OutlineTransparency = 1
		flash.Parent = roll
		Tweens:Create(flash, TweenInfo.new(0.2), {FillTransparency = 1}):Play()
		Tweens:Create(roll, TweenInfo.new(0.55), {CFrame = drop.CFrame * CFrame.Angles(math.pi, 0, 0)}):Play()
		Debris:AddItem(roll, 0.55)
		previous = nil
		grid:reset()
		render("reset")
		foamed = false
	end)
end

return WipeController
