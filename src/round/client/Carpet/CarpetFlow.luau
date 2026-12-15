--!strict
-- CarpetFlow: the whole carpet loop of the physics prototype (spec 10f), one carpet per player station:
-- unroll -> hose -> shampoo -> brush -> squeegee -> roll up (CarpetDone(stars)) -> fetch the next dirty carpet from the carpet mountain (E) and carry it back.
-- The player walks freely; near the carpet the step's tool is in hand and holding the button (or a touch
-- that is not on the UI) works where the pointer hits. CarpetSim holds the material, CarpetMesh/CarpetPaint
-- show it, FoamProps the 3D foam/wave/clumps, ToolRig the tool, StepFx/StepHud/Rituals the rest.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local Tweens = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Shared = game:GetService("ReplicatedStorage").Shared
local Net = require(Shared.Net)
local Types = require(Shared.Types)
local Global = require(Shared.Config.Global)
local Format = require(Shared.Format)
local Texts = require(Shared.Texts)
local Economy = require(Shared.Economy)
local CarpetSim = require(Shared.CarpetSim)
local CarpetCarry = require(Shared.CarpetCarry)
local CarpetMesh = require(script.Parent.CarpetMesh)
local CarpetPaint = require(script.Parent.CarpetPaint)
local FoamProps = require(script.Parent.FoamProps)
local ToolRig = require(script.Parent.ToolRig)
local Wipe = script.Parent.Parent.Wipe
local StepFx = require(Wipe.StepFx)
local Rituals = require(Wipe.Rituals)
local StepHud = require(script.Parent.Parent.Hud.StepHud)
local Style = require(script.Parent.Parent.Hud.Style)

local CarpetFlow = {}

local CFG = Global.carpet
local CELL = CFG.width / CFG.simW -- studs per sim cell
local PROGRESS_EVERY = 0.1 -- seconds between share() checks


local function findStation(player: Player): Instance
	local stations = workspace:WaitForChild("Hall"):WaitForChild("Stations")
	while true do
		for _, candidate in stations:GetChildren() do
			if candidate:GetAttribute("OwnerUserId") == player.UserId then return candidate end
		end
		task.wait(0.1)
	end
end

function CarpetFlow.start()
	local player = Players.LocalPlayer
	local snapshot: Types.RunSnapshot? = nil
	Net.get("State").OnClientEvent:Connect(function(state) snapshot = state end)
	local station = findStation(player)
	local anchor = station:WaitForChild("Carpet") :: BasePart
	local drop = workspace.Hall:WaitForChild("PileDrop") :: BasePart
	local seed = tonumber(string.match(station.Name, "%d+")) or 1

	local sim = CarpetSim.new(CFG.simW, CFG.simH, seed)
	local mesh = CarpetMesh.new(anchor, seed)
	mesh:setRoll(0)
	mesh:part().LocalTransparencyModifier = 1 -- the station starts empty: carpets come from the mountain
	local paint = CarpetPaint.new(sim, Global.images.carpetClean, Global.images.dirtCrust, Global.images.foam)
	paint:attach(mesh)
	paint:flush(true)
	local props = FoamProps.new(mesh)
	local rig = ToolRig.new(player)
	rig:avoid(mesh.origin, CFG.width / 2 + 0.6, CFG.depth / 2 + 0.6) -- the hose runs around the carpet, not across it
	local fx = StepFx.new(anchor)
	local gui = Instance.new("ScreenGui")
	gui.Name = "CarpetGui"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.Parent = player:WaitForChild("PlayerGui")
	local hud = StepHud.new(gui)
	local done = Net.get("CarpetDone")

	-- First person throughout the game: the camera is locked, the work point is where the
	-- screen centre looks, Alt frees the cursor for UI, E rolls up. New bindings use the Input Action System.
	local fpActive = false
	local cursorFree = false
	local aimGui = Instance.new("ScreenGui")
	aimGui.Name = "AimDot"
	aimGui.ResetOnSpawn = false
	aimGui.IgnoreGuiInset = true
	aimGui.Parent = player:WaitForChild("PlayerGui")
	local dot = Instance.new("Frame")
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromScale(0.5, 0.5)
	dot.Size = UDim2.fromOffset(4, 4)
	dot.BackgroundColor3 = Color3.new(1, 1, 1)
	dot.BorderSizePixel = 0
	dot.Parent = aimGui
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(1, 0)
	round.Parent = dot
	local outline = Instance.new("UIStroke")
	outline.Thickness = 1
	outline.Transparency = 0.35
	outline.Parent = dot
	local cursorRelease = Instance.new("TextButton")
cursorRelease.Name = "CursorRelease"
cursorRelease.BackgroundTransparency = 1
cursorRelease.Text = ""
cursorRelease.Size = UDim2.fromOffset(1, 1)
cursorRelease.Modal = true
cursorRelease.Visible = false
cursorRelease.Parent = gui
	local cursorHint = Style.label(gui, Texts.carpet_cursorLocked, UDim2.new(1, -14, 1, -10), UDim2.fromOffset(240, 22), 18)
	cursorHint.AnchorPoint = Vector2.new(1, 1)
	cursorHint.TextXAlignment = Enum.TextXAlignment.Right
	cursorHint.Visible = false
	local controls = Instance.new("InputContext")
	controls.Name = "CarpetControls"
	local function inputAction(name: string, keys: { Enum.KeyCode }, button: GuiButton?): InputAction
		local action = Instance.new("InputAction")
		action.Name = name
		for _, key in keys do
			local binding = Instance.new("InputBinding")
			binding.KeyCode = key
			binding.Parent = action
		end
		if button then -- touch: the on-screen button itself
			local binding = Instance.new("InputBinding")
			binding.UIButton = button
			binding.Parent = action
		end
		action.Parent = controls
		return action
	end
	local freeCursorAction = inputAction("FreeCursor", { Enum.KeyCode.LeftAlt, Enum.KeyCode.RightAlt })
	-- Carrying: the station's carpet comes from the carpet mountain. The server owns the state
	-- (player attribute CarpetState) and the roll under the arm; the client shows prompt and status.
	local CARRY = Global.carry
	local pickupEvent = Net.get("CarpetPickup")
	local placedEvent = Net.get("CarpetPlaced")
	local carryPrompt = Style.button(gui, "", UDim2.new(0.5, 0, 0.62, 0), UDim2.fromOffset(240, 50), 24)
	carryPrompt.Name = "CarryPrompt"
	carryPrompt.AnchorPoint = Vector2.new(0.5, 0.5)
	carryPrompt.Visible = false
	local carryCaption = carryPrompt:WaitForChild("Caption") :: TextLabel
	local carryStatus = Style.label(gui, "", UDim2.new(0.5, 0, 1, -24), UDim2.new(1, -32, 0, 30), 24)
	carryStatus.Name = "CarryStatus"
	carryStatus.AnchorPoint = Vector2.new(0.5, 1)
	-- one E for everything at the carpet: pick up at the mountain, unroll at the station, roll up when clean
	local interactAction = inputAction("Interact", { Enum.KeyCode.E, Enum.KeyCode.ButtonX }, hud.rollUp)
	local promptBinding = Instance.new("InputBinding")
	promptBinding.UIButton = carryPrompt
	promptBinding.Parent = interactAction
	controls.Parent = game:GetService("ReplicatedStorage")

	local origin = mesh.origin
	local topY = mesh:worldAt(0.5, 0.5).Y
	local stepIndex = 1
	local phase: "empty" | "unrolling" | "working" | "rolling" = "empty"
	local holding: InputObject? = nil
	local equippedKey = ""
	local hudShown = false
	local carryVolume, carryGrime = 0, 0 -- squeegee wave
	local lastUV: Vector2? = nil -- squeegee lip on the carpet last frame
	local lastOnCarpet: Vector3? = nil
	local brushLoad = 0 -- smoothed 0..1: how much dirt the machine is loosening (spin, wobble, sound, splatter)
	local lastPop = 0
	local pourTime = 0
	local progressAt = 0
	local stars = 0
	local bestClean = 0
	local lastProgress = os.clock()
	local missedShown = false
	local started = os.clock()
	local awaitingReward = false
	local awaitingSince = 0

	local function step(): Types.StepDef
		return Global.steps[stepIndex]
	end
	local function machineCells(): number
		return Economy.machineCells(if snapshot then snapshot.brushRadius else 8)
	end
	local function root(): BasePart?
		local character = player.Character
		local part = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not part or not part:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then return nil end
		return part
	end
	-- horizontal distance from the carpet's rectangle (math.huge without a live character)
	local function carpetDistance(): number
		local r = root()
		if not r then return math.huge end
		return CarpetCarry.rectDistance(origin, CFG.width, CFG.depth, r.Position)
	end
	-- horizontal distance from the foot of the carpet mountain (the server publishes the point)
	local function mountainDistance(): number
		local r = root()
		local point = workspace:GetAttribute("CarpetPickupPoint")
		if not r or typeof(point) ~= "Vector3" then return math.huge end
		return CarpetCarry.rectDistance(CFrame.new(point), 0, 0, r.Position)
	end
	local function setBodyHidden(hidden: boolean)
		local character = player.Character
		if not character then return end
		for _, d in character:GetDescendants() do
			-- the carried roll stays visible: in first person its front end peeks into the bottom of the view
			if d:IsA("BasePart") or d:IsA("Decal") then
				local roll = d.Name == "CarriedCarpet" or (d.Parent ~= nil and d.Parent.Name == "CarriedCarpet")
				d.LocalTransparencyModifier = if hidden and not roll then 1 else 0
			end
		end
	end
	local function setFirstPerson()
        fpActive = true
        player.CameraMode = Enum.CameraMode.LockFirstPerson
    end
	local function releaseCursor(free: boolean)
        cursorFree = free
        cursorRelease.Visible = free
		dot.Visible = not free
        cursorHint.Text = if free then Texts.carpet_cursorFree else Texts.carpet_cursorLocked
    end
    freeCursorAction.Pressed:Connect(function() releaseCursor(true) end)
    freeCursorAction.Released:Connect(function() releaseCursor(false) end)
    UIS.WindowFocusReleased:Connect(function() releaseCursor(false) end)
    -- the visible surface height at a point: crust on the carpet, the floor next to it
	local function surfaceY(p: Vector3): number
		local uv = mesh:uvAt(p)
		if not uv then return origin.Position.Y end
		return topY + mesh:liftAt(uv.X, uv.Y)
	end
	local function surfacePoint(u: number, v: number): Vector3
		return mesh:worldAt(u, v) + Vector3.yAxis * mesh:liftAt(u, v)
	end
	-- aim ray on the carpet plane (also off the carpet, so the head can leave it); nil without an aim.
	-- First person: the screen centre (aim by looking); with the cursor freed or in third person: the pointer.
	local function pointer(): Vector3?
		local camera = workspace.CurrentCamera
		if not camera then return nil end
		local screen: Vector2
		if fpActive and not cursorFree then
			screen = camera.ViewportSize / 2
		elseif holding and holding.UserInputType == Enum.UserInputType.Touch then
			local inset = GuiService:GetGuiInset()
			screen = Vector2.new(holding.Position.X + inset.X, holding.Position.Y + inset.Y)
		elseif UIS.MouseEnabled then
			screen = UIS:GetMouseLocation()
		else
			return nil
		end
		local ray = camera:ViewportPointToRay(screen.X, screen.Y)
		if ray.Direction.Y > -1e-3 then return nil end
		local t = (topY - ray.Origin.Y) / ray.Direction.Y
		if t < 0 or t > 300 then return nil end
		return ray.Origin + ray.Direction * t
	end

	-- Stops working: a carried wave stays as a pile where it was let go (back into the sim), loops stop.
	local function stopWork()
		if carryVolume > 0 and lastUV and lastOnCarpet then
			props:pile(lastOnCarpet, carryVolume, carryGrime / (carryVolume + carryGrime))
			sim:dropFoam(lastUV.X, lastUV.Y, carryVolume, carryGrime)
		end
		props:wave(Vector3.zero, Vector3.xAxis, 0)
		carryVolume, carryGrime = 0, 0
		lastUV, lastOnCarpet = nil, nil
		mesh:dent(nil)
		fx:release()
		rig:release()
	end
	local function putAway()
		stopWork()
		if equippedKey ~= "" then
			rig:unequip()
			equippedKey = ""
		end
	end

	local tryUnroll: () -> ()
	local function finish()
		if phase ~= "working" then return end
		phase = "rolling"
		local earned = Economy.starsFor(sim:share("clean"))
		putAway()
		fx:showMissed({})
		hud:showRollUp(false)
		task.spawn(function()
			-- too early for the server: hold the carpet until the minimum time is over, never drop it
			while awaitingReward or os.clock() - started < (if snapshot then snapshot.minWipeSeconds else 0) do
				task.wait(0.05)
			end
			awaitingReward = true
			awaitingSince = os.clock()
			done:FireServer(earned)
			props:clear()
			Rituals.rollUp(mesh, drop, Global.ritualSeconds / 2)
			sim:reset()
			paint:reset()
			paint:flush(true)
			stepIndex, stars, bestClean, missedShown = 1, 0, 0, false
			hud:setStep(1)
			hud:setCoverage(0)
			hud:setStars(0)
			phase = "empty" -- the next dirty carpet has to be fetched from the mountain
			tryUnroll()
		end)
	end
	-- the server accepted the placement: the carried roll becomes the station's carpet
	tryUnroll = function()
		if phase ~= "empty" or player:GetAttribute("CarpetState") ~= "placed" then return end
		phase = "unrolling"
		task.spawn(function()
			Rituals.unroll(mesh, Global.ritualSeconds / 2)
			props:spawnClumps(mesh, sim)
			started = os.clock()
			phase = "working"
		end)
	end
	player:GetAttributeChangedSignal("CarpetState"):Connect(tryUnroll)
	local function tryRollUp()
		if stepIndex == #Global.steps and sim:share("clean") >= Global.rollUpAt then finish() end
	end
	-- what E does right now (nil: nothing), and the prompt text for it
	local function interaction(): ("pickup" | "place" | "rollUp")?
		if phase == "working" then return "rollUp" end
		if phase ~= "empty" then return nil end
		local carpet = player:GetAttribute("CarpetState")
		if carpet == "carrying" and carpetDistance() <= CARRY.placeRange then return "place" end
		if carpet == nil and mountainDistance() <= CARRY.pickupRange then return "pickup" end
		return nil
	end
	local lastInteract = 0
	local function interact()
		-- the prompt button fires through its InputBinding and Activated; one press is one action
		if os.clock() - lastInteract < 0.25 then return end
		lastInteract = os.clock()
		local action = interaction()
		if action == "rollUp" then
			tryRollUp()
		elseif action == "place" then
			placedEvent:FireServer()
		elseif action == "pickup" then
			pickupEvent:FireServer()
		end
	end
	hud.rollUp.Activated:Connect(tryRollUp) -- with the cursor freed (Alt)
	carryPrompt.Activated:Connect(interact)
	interactAction.Pressed:Connect(interact) -- E / gamepad X / the prompt or roll-up button on touch

	local function progress(now: number)
		local current = step()
		if current.doneAt then
			local share = sim:share(current.metric)
			hud:setCoverage(share)
			if share >= current.doneAt then
				-- the step ends here; what is still missing stays and is taken along by the next steps
				fx:stepDone(current.id, mesh:part())
				stepIndex += 1
				hud:setStep(stepIndex)
				pourTime = 0
				lastUV, lastOnCarpet = nil, nil
				mesh:dent(nil)
				if holding then fx:press(step().id) end
			end
			return
		end
		local clean = sim:share("clean")
		hud:setCoverage(clean)
		if clean >= Global.rollUpAt and bestClean < Global.rollUpAt then
			sim:flattenCrust()
			paint:flush()
		end
		if clean > bestClean + 1e-4 then
			bestClean = clean
			lastProgress = now
			if missedShown then
				missedShown = false
				fx:showMissed({})
			end
		end
		local n = Economy.starsFor(clean)
		if n > stars then
			stars = n
			fx:star(n)
			hud:setStars(n)
		end
		hud:showRollUp(clean >= Global.rollUpAt)
		if clean >= Global.autoRollAt then
			finish()
		elseif not missedShown and clean >= Global.missedShowAt and now - lastProgress >= Global.missedIdleSeconds then
			missedShown = true
			local points = {}
			for k, uv in sim:missedSpots(Global.missedBlock, Global.missedMax, Global.missedBlock ^ 2 / 4) do
				points[k] = surfacePoint(uv.X, uv.Y)
			end
			fx:showMissed(points)
		end
	end

	-- one working frame of the current step at the tool head
	local function work(head: Vector3, dt: number, now: number)
		local current = step()
		local uv = mesh:uvAt(head)
		local r = root()
		local away = if r then head - r.Position else Vector3.zAxis
		if current.id == "squeegee" then
			local blade = rig:bladeDirection() or Vector3.xAxis
			if uv then
				local from = lastUV or uv
				local volume, grime = sim:squeegee(from.X, from.Y, uv.X, uv.Y)
				carryVolume += volume
				carryGrime += grime
				lastUV, lastOnCarpet = uv, head
				props:absorb(head, blade, Global.squeegee.halfWidth * CELL)
				props:wave(head, blade, carryVolume, if carryVolume > 0 then carryGrime / (carryVolume + carryGrime) else 0)
				fx:stroke("squeegee", head, nil)
			else
				-- the lip left the carpet: the wave goes over the edge into the drain
				if carryVolume > 0 then props:dump(head, carryVolume) end
				carryVolume, carryGrime = 0, 0
				lastUV, lastOnCarpet = nil, nil
				fx:idle()
			end
			return
		end
		-- disc tools work along the path since the last frame (a fast swipe or a low frame rate leaves no gaps);
		-- dt is split over the sub-steps, so the rate per second stays the same
		local function along(radiusCells: number, effect: (number, number, number) -> ())
			local to = uv :: Vector2
			local from = lastUV or to
			lastUV = to
			local n = math.clamp(math.ceil(((to - from) * Vector2.new(sim.w, sim.h)).Magnitude / (0.5 * radiusCells)), 1, 24)
			for k = 1, n do
				local p = from:Lerp(to, k / n)
				-- Keep fast hose sweeps effective without increasing stationary pressure.
				local exposure = if current.id == "hose" then math.min(dt, math.max(dt / n, 1 / 180)) else dt / n
				effect(p.X, p.Y, exposure)
			end
		end
		if current.id == "shampoo" then
			if not uv then lastUV = nil return end
			pourTime = math.min(0.65, pourTime + dt)
			along(Global.shampoo.radius, function(u, v, t) sim:pourSoap(u, v, t) end)
			return
		end
		if current.id == "hose" then
			-- the spray covers exactly the sim's effect disc; it also hits the floor, but only the carpet gets wet
			local hoseRadius = Global.hose.radius * (if snapshot then snapshot.brushRadius / 8 else 1)
			local radiusCells = hoseRadius
			fx:stroke(current.id, head, rig:nozzle(), radiusCells * CELL)
			if not uv then
				lastUV = nil
				return
			end
			if current.id == "hose" then
				local removed = 0
				local localFlow = origin:VectorToObjectSpace(away)
				local flow = Vector2.new(localFlow.X, localFlow.Z)
				along(hoseRadius, function(u, v, t) removed += sim:hose(u, v, t, hoseRadius, flow) end)
				if removed > 0.001 and now - lastPop > 0.06 then
					lastPop = now
					fx:mud(head, away)
				end
				props:blast(head, away, hoseRadius * CELL + 0.25, 14)

			end
			return
		end
		-- brush (floor machine)
		if not uv then
			lastUV = nil
			mesh:dent(nil)
			fx:idle()
			return
		end
		local cells = machineCells()
		local radius = cells * CELL
		local loosened, pops = 0, 0
		along(cells, function(u, v, t)
			local l, p = sim:brush(u, v, cells, t)
			loosened += l
			pops += p
		end)
		-- load: dirt loosened per second against brush.loadFull (spin, wobble, sound pitch, splatter)
		local target = math.clamp(loosened / math.max(dt, 1e-3) / Global.brush.loadFull, 0, 1)
		brushLoad += (target - brushLoad) * (1 - math.exp(-dt * 8))
		rig:setLoad(brushLoad)
		if pops > 0 and now - lastPop > 0.12 then -- a crust spot broke loose
			lastPop = now
			fx:pop(head)
		end
		mesh:dent(uv.X, uv.Y, radius, 0.05 + 0.04 * brushLoad)
		paint:swirl(uv.X, uv.Y, cells)
		props:blast(head, away, radius, 6)
		fx:stroke("brush", head, nil, radius, brushLoad)
	end

	local function frame(dt: number)
		local now = os.clock()
		local distance = carpetDistance()
		local near = distance <= Global.work.equipDistance
		-- First person throughout the hall, including away from the carpet.
		setFirstPerson()
		if fpActive then
			setBodyHidden(true) -- every frame: the default camera scripts write it too
			UIS.MouseBehavior = if cursorFree then Enum.MouseBehavior.Default else Enum.MouseBehavior.LockCenter
			UIS.MouseIconEnabled = cursorFree
			cursorHint.Visible = UIS.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
		end
		local showHud = near and phase ~= "empty"
		if showHud ~= hudShown then
			hudShown = showHud
			hud:setVisible(showHud)
		end
		local carpet = player:GetAttribute("CarpetState")
		local action = interaction()
		carryPrompt.Visible = action == "pickup" or action == "place"
		if carryPrompt.Visible then
			carryCaption.Text = if action == "pickup" then Texts.carry_pickup else Texts.carry_place
		end
		carryStatus.Text = if carpet == "carrying" then Texts.carry_carrying
			elseif carpet == nil and phase == "empty" then Texts.carry_fetch
			else ""
		local state = snapshot
		if phase == "working" and near and state and not state.finished then
			local current = step()
			local key = `{current.id}/{state.toolId}/{machineCells()}`
			if key ~= equippedKey then
				stopWork()
				rig:unequip()
				rig:equip(current.id, state.toolId, machineCells() * CELL)
				equippedKey = key
			end
			local working = holding ~= nil
			local camera = workspace.CurrentCamera
			rig:aim(pointer(), surfaceY, working, dt, if fpActive and camera then camera.CFrame else nil, pourTime / 0.65)
			local head = rig:headPosition()
			if working and head then
				-- Studio-only test hook: the player attribute DebugWorkScale speeds up the work (MCP mouse input is slow)
				local scale = if RunService:IsStudio() then tonumber(player:GetAttribute("DebugWorkScale")) or 1 else 1
				work(head, dt * scale, now)
			elseif working then
				fx:idle()
			end
		else
			putAway()
		end
		sim:tick(dt)
		paint:flush()
		if phase == "working" and now - progressAt >= PROGRESS_EVERY then
			progressAt = now
			progress(now)
		end
		-- the server sends no Reward when it rejects a carpet; don't wait for it forever
		if awaitingReward and now - awaitingSince > 3 then
			awaitingReward = false
			started = awaitingSince
		end
	end
	RunService:BindToRenderStep("CarpetFlow", Enum.RenderPriority.Camera.Value + 1, frame)

	UIS.InputBegan:Connect(function(input, processed)
		if processed or holding then return end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			holding = input
			if phase == "working" then fx:press(step().id) end
		end
	end)
	UIS.InputEnded:Connect(function(input)
		if input == holding then
			holding = nil
			stopWork()
		end
	end)
	UIS.WindowFocusReleased:Connect(function()
		holding = nil
		stopWork()
	end)
	player.CharacterAdded:Connect(function()
		holding = nil
		putAway()
		setFirstPerson() -- keep first person after respawning
	end)

	Net.get("Reward").OnClientEvent:Connect(function(money)
		awaitingReward = false
		started = os.clock()
		local popup = Instance.new("BillboardGui")
		popup.Size = UDim2.fromOffset(150, 42)
		popup.StudsOffsetWorldSpace = Vector3.yAxis
		popup.AlwaysOnTop = true
		popup.Parent = anchor
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.TextScaled = true
		label.TextStrokeTransparency = 0.3
		label.TextColor3 = Color3.fromRGB(255, 227, 98)
		label.Text = `+{Format.money(money)} {Texts.hud_money}`
		label.Parent = popup
		Tweens:Create(popup, TweenInfo.new(0.8), { StudsOffsetWorldSpace = Vector3.yAxis * 3 }):Play()
		Debris:AddItem(popup, 0.8)
	end)
end

return CarpetFlow
