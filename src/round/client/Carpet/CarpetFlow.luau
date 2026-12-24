--!strict
-- CarpetFlow: the whole carpet loop of the physics prototype (spec 10f), one carpet per player station:
-- Unroll, clean, roll up; then the next roll of the batch. When all are clean they are carried to the payout stand together.
-- The player walks freely; near the carpet the step's tool is in hand and holding the button (or a touch
-- that is not on the UI) works where the pointer hits. CarpetSim holds the material.
-- CarpetView renders its changing surface and ToolRig places the active tool.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local ContentProvider = game:GetService("ContentProvider")
local Shared = game:GetService("ReplicatedStorage").Shared
local Net = require(Shared.Net)
local Types = require(Shared.Types)
local Global = require(Shared.Config.Global)
local CarpetCatalog = require(Shared.Config.CarpetCatalog)
local Texts = require(Shared.Texts)
local Economy = require(Shared.Economy)
local Extras = require(Shared.Config.Extras)
local CarpetSim = require(Shared.CarpetSim)
local CarpetShape = require(Shared.CarpetShape)
local CarpetCarry = require(Shared.CarpetCarry)
local CarpetRoll = require(Shared.CarpetRoll)
local CarpetView = require(script.Parent.CarpetView)
local CarryView = require(script.Parent.CarryView)
local ToolRig = require(script.Parent.ToolRig)
local Wipe = script.Parent.Parent.Wipe
local StepFx = require(Wipe.StepFx)
local Sfx = require(Wipe.Sfx)
local StepHud = require(script.Parent.Parent.Hud.StepHud)
local ComboView = require(script.Parent.Parent.Hud.ComboView)
local Hud = require(script.Parent.Parent.Hud.Hud)
local Ui = require(script.Parent.Parent.Hud.Ui)
local Juice = require(script.Parent.Parent.Hud.Juice)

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
	local seed = tonumber(string.match(station.Name, "%d+")) or 1

	local sim = CarpetSim.new(CFG.simW, CFG.simH, seed)
	local view = CarpetView.new(anchor, nil, sim) -- the station starts empty: carpets come from the mountain
	local mudAmount, lastSplash = 0, 0
	local mudOrigin = Vector3.zero
	local hoseLoad = 0
	local rig = ToolRig.new(player)
	rig:avoid(view.origin, CFG.width / 2 + 0.6, CFG.depth / 2 + 0.6) -- the hose runs around the carpet, not across it
	local fx = StepFx.new(anchor)
	local gui = Hud.getControls()
	local hud = StepHud.new(gui)
	local done = Net.get("CarpetDone")

	-- First person throughout the game: the camera is locked, the work point is where the
	-- screen centre looks, Ctrl toggles the cursor for UI, E rolls up. New bindings use the Input Action System.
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
	dot.Size = UDim2.fromOffset(8, 8)
	dot.BackgroundColor3 = Color3.new(1, 1, 1)
	dot.BorderSizePixel = 0
	dot.Parent = aimGui
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(1, 0)
	round.Parent = dot
	local outline = Instance.new("UIStroke")
	outline.Thickness = 2
	outline.Color = Ui.ink
	outline.Transparency = 0.15
	outline.Parent = dot
	local showCombo = ComboView.new(aimGui)
	local carryView = CarryView.new(player)
	local cursorRelease = Instance.new("TextButton")
cursorRelease.Name = "CursorRelease"
cursorRelease.BackgroundTransparency = 1
cursorRelease.Text = ""
cursorRelease.Size = UDim2.fromOffset(1, 1)
cursorRelease.Modal = true
cursorRelease.Visible = false
cursorRelease.Parent = gui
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
	local freeCursorAction = inputAction("FreeCursor", { Enum.KeyCode.LeftControl, Enum.KeyCode.RightControl })
	-- Carrying: the station's carpet comes from the carpet mountain. The server owns the state
	-- (player attribute CarpetState) and the roll under the arm; the client shows prompt and status.
	local CARRY = Global.carry
	local pickupEvent = Net.get("CarpetPickup")
	local placedEvent = Net.get("CarpetPlaced")
	local prompt = Ui.button(gui, UDim2.new(0.5, 0, 0.66, 0), UDim2.fromOffset(380, 88), "green", "", "collection", 34)
	local carryPrompt = prompt.button
	carryPrompt.Name = "CarryPrompt"
	carryPrompt.AnchorPoint = Vector2.new(0.5, 0.5)
	carryPrompt.Visible = false
	local carryCaption = prompt.caption :: TextLabel
	-- one E for everything at the carpet: pick up at the mountain, unroll at the station, roll up when clean
	local interactAction = inputAction("Interact", { Enum.KeyCode.E, Enum.KeyCode.ButtonX }, hud.rollUp)
	local promptBinding = Instance.new("InputBinding")
	promptBinding.UIButton = carryPrompt
	promptBinding.Parent = interactAction
	controls.Parent = game:GetService("ReplicatedStorage")

	local origin = view.origin
	local topY = view:worldAt(0.5, 0.5).Y
	local stepIndex = 1
	local phase: "empty" | "unrolling" | "working" | "rolling" = "empty"
	local holding: InputObject? = nil
	local equippedKey = ""
	local hudShown = false
	local carryVolume, carryGrime = 0, 0 -- squeegee wave
	local lastUV: Vector2? = nil -- previous contact on the carpet for swept tool strokes
	local lastOnCarpet: Vector3? = nil
	local brushLoad = 0 -- smoothed 0..1: how much dirt the machine is loosening (spin, wobble, sound, splatter)
	local lastPop = 0
	local equippedSize = 0
	local CANNON_SECONDS = 0.4
	local shotAt: number? = nil -- the foam cannon was fired
	-- the combo (Extras.combo): level, how far the next one is, the best share of the running step and when it last grew
	local combo, comboFill, comboShare, comboSeen = 1, 0, 0, os.clock()
	local findAt: Vector2? = nil -- where the carpet still hides something
	local progressAt, wetTime = 0, 0
	local stars = 0
	local bestClean = 0
	local bestProcess = 0
	local lastProgress = os.clock()
	local missedShown = false
	local started = os.clock()

	local function step(): Types.StepDef
		return Global.steps[stepIndex]
	end
	local function owns(pass: string): boolean
		return player:GetAttribute("Pass_" .. pass) == true
	end
	-- what the device of a step reaches (radius, squeegee: half its width), in sim cells
	local function cells(stepId: string): number
		return (if snapshot then (snapshot.reach :: any)[stepId] else 10) * Extras.comboMult(combo)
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
	-- Everything of the own body is invisible in first person, also the rolls on it (CarryView shows them). Only the flying
	-- carpet under the feet stays.
	-- The parts are remembered, because the default camera scripts write the value, too, and this runs every frame.
	local bodyParts: { [Instance]: boolean } = {}
	local function isBody(d: Instance): boolean
		return (d:IsA("BasePart") or d:IsA("Decal")) and d:FindFirstAncestor("FlyingRug") == nil
	end
	local function rememberBody(character: Model)
		table.clear(bodyParts)
		for _, d in character:GetDescendants() do
			if isBody(d) then bodyParts[d] = true end
		end
		character.DescendantAdded:Connect(function(d) if isBody(d) then bodyParts[d] = true end end)
		character.DescendantRemoving:Connect(function(d) bodyParts[d] = nil end)
	end
	player.CharacterAdded:Connect(rememberBody)
	if player.Character then rememberBody(player.Character) end
	local function hideBody()
		for d in bodyParts do (d :: any).LocalTransparencyModifier = 1 end
	end
	local function setFirstPerson()
        fpActive = true
        player.CameraMode = Enum.CameraMode.LockFirstPerson
    end
	local function releaseCursor(free: boolean)
        cursorFree = free
        cursorRelease.Visible = free
		dot.Visible = not free
    end
    freeCursorAction.Pressed:Connect(function() releaseCursor(not cursorFree) end) -- Ctrl toggles lock / free
    UIS.WindowFocusReleased:Connect(function() releaseCursor(false) end)
    -- the visible surface height at a point: crust on the carpet, the floor next to it
	local function surfaceY(p: Vector3): number
		return if view:uvAt(p) then topY else origin.Position.Y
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

	local function drain(blade: Vector3)
		if carryVolume > 0 then view:dump(blade) end
		carryVolume, carryGrime = 0, 0
		sim.carryFoam, sim.carryGrime = 0, 0
	end

	-- Let the wave drain once the rug can be rolled up. Otherwise only the small amount
	-- still clinging to the lip falls back, never the entire volume of all previous passes.
	local function stopWork()
		if carryVolume > 0 and lastUV and lastOnCarpet then
			if phase == "working" and sim:share("clean") < Global.rollUpAt then
				local retained = math.min(carryVolume, 6)
				sim:dropFoam(lastUV.X, lastUV.Y, retained, carryGrime * retained / carryVolume)
			else
				drain(rig:bladeDirection() or Vector3.xAxis)
			end
		end
		view:wave(Vector3.zero, Vector3.xAxis, 0, 0)
		carryVolume, carryGrime = 0, 0
		lastUV, lastOnCarpet = nil, nil
		mudAmount, hoseLoad, mudOrigin = 0, 0, Vector3.zero
		brushLoad = 0
		rig:setLoad(0)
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
		if phase ~= "working" or (snapshot and snapshot.finished) then return end
		phase = "rolling"
		hud:setProgress(1)
		local earned = Economy.starsFor(sim:share("clean"))
		if earned == 3 then
			Hud.praise("PERFEKT!", Ui.colors.yellow[3])
			Juice.confetti(24)
		end
		fx:glitter(false)
		Sfx.play("allClean", 0.5, 1)
		putAway()
		view:clearResidue()
		fx:showMissed({})
		hud:showRollUp(false)
		task.spawn(function()
			local index = player:GetAttribute("CarpetIndex")
			local function waiting(): boolean -- the server has not answered yet
				return player:GetAttribute("CarpetState") == "placed" and player:GetAttribute("CarpetIndex") == index
			end
			view:rollUp(Global.rollUpSeconds)
			-- too early for the server: the roll lies there until the minimum time is over
			while os.clock() - started < (if snapshot then snapshot.minWipeSeconds else 0) + 0.1 do
				task.wait(0.05)
			end
			done:FireServer(earned, combo)
			local deadline = os.clock() + 3
			while waiting() and os.clock() < deadline do
				task.wait()
			end
			if waiting() then
				view:unroll(Global.unrollSeconds)
				phase = "working"
				hud:setProgress(bestProcess)
				return
			end
			stepIndex, stars, bestClean, missedShown = 1, 0, 0, false
			hud:setStep(1)
			hud:setStars(0)
			phase = "empty" -- the next roll of the batch, or a new batch from the mountain
			tryUnroll()
		end)
	end
	-- the server accepted the placement: the carried roll becomes the station's carpet
	tryUnroll = function()
		if phase ~= "empty" or player:GetAttribute("CarpetState") ~= "placed" then return end
		phase = "unrolling"
		bestProcess, shotAt, comboShare = 0, nil, 0
		hud:setProgress(0)
		task.spawn(function()
			local variant = player:GetAttribute("CarpetVariant")
			local entry = if type(variant) == "number" then CarpetCatalog[variant] else nil
			view:destroy()
			local shapeSeed = if entry then 1000 + variant else seed
			sim = CarpetSim.new(CFG.simW, CFG.simH, shapeSeed)
			view = CarpetView.new(anchor, if entry then variant :: number else nil, sim)
			findAt = if player:GetAttribute("CarpetFind") then sim:randomSpot() else nil
			mudAmount = 0
			view:unroll(Global.unrollSeconds)
			started = os.clock()
			comboSeen = started
			phase = "working"
			if player:GetAttribute("CarpetState") == "placed" then hud:setProgress(0) end
		end)
	end
	-- Loading just the carried design on the walk to the hall prevents the white flash
	-- when the rug reaches the belt or the floor. Never block interaction on the network.
	local function warmDesign()
		local variant = player:GetAttribute("CarpetVariant")
		local entry = if type(variant) == "number" then CarpetCatalog[variant] else nil
		local models = game.ReplicatedStorage:FindFirstChild("RugModels")
		local model = if entry and models then models:FindFirstChild(entry.name) else nil
		if not model or not model:IsA("Model") then return end
		local part = model.PrimaryPart
		if part and part:IsA("MeshPart") then
			-- Preload with typed instances. Raw IDs may be requested as the wrong asset type.
			local mesh = part:Clone()
			mesh:ClearAllChildren()
			local image = Instance.new("ImageLabel")
			image.Image = part.TextureID
			mesh.TextureID = ""
			pcall(function() ContentProvider:PreloadAsync({ mesh, image }) end)
			mesh:Destroy()
			image:Destroy()
		end
	end
	player:GetAttributeChangedSignal("CarpetVariant"):Connect(warmDesign)
	task.spawn(warmDesign)
	player:GetAttributeChangedSignal("CarpetState"):Connect(function()
		local carpet = player:GetAttribute("CarpetState")
		if carpet == "placed" then
			tryUnroll()
		elseif phase == "working" then
			-- the server took it back (a new mountain started while a carpet lay here): clear the station, or nothing
			-- new could ever be picked up
			putAway()
			hud:showRollUp(false)
			fx:showMissed({})
			view:destroy()
			stepIndex, stars, bestClean, missedShown, findAt = 1, 0, 0, false, nil
			hud:setStep(1)
			hud:setStars(0)
			phase = "empty"
		end
	end)
	-- the rest of the batch lies next to the station: dirty rolls on the left, clean ones on the right
	local stacks = Instance.new("Folder")
	stacks.Name = "LocalStacks"
	stacks.Parent = workspace
	local function showStacks()
		stacks:ClearAllChildren()
		if player:GetAttribute("CarpetState") ~= "placed" then return end
		local variants = string.split(tostring(player:GetAttribute("CarpetBatch")), ",")
		local index = tonumber(player:GetAttribute("CarpetIndex")) or 1
		hud:setBatch(index, #variants)
		local dirty, clean = 0, 0
		for i, variant in variants do
			if i == index then continue end
			local isClean = i < index
			local n = if isClean then clean else dirty
			if isClean then clean += 1 else dirty += 1 end
			local row, layer = if n < 3 then n else n - 2.5, if n < 3 then 0 else 1 -- three at the bottom, two on top
			local roll = CarpetRoll.new(tonumber(variant) or 1, isClean, CARRY.rollLength, CARRY.rollDiameter)
			roll.Anchored = true
			roll.CFrame = origin * CFrame.new(if isClean then 3.6 else -3.6, CARRY.rollDiameter * (0.5 + layer * 0.87), CFG.depth / 2 + 0.95 + row * CARRY.rollDiameter)
			roll.Parent = stacks
		end
	end
	for _, name in { "CarpetIndex", "CarpetState" } do player:GetAttributeChangedSignal(name):Connect(showStacks) end
	local function tryRollUp()
		if stepIndex == #Global.steps and sim:share("clean") >= Global.rollUpAt then finish() end
	end
	-- what E does right now (nil: nothing), and the prompt text for it
	local function interaction(): ("pickup" | "place" | "rollUp" | "shoot")?
		if (snapshot and snapshot.finished) or gui:GetAttribute("PanelOpen") == true or player:GetAttribute("Cutscene") == true then return nil end
		if phase == "working" then return if carpetDistance() <= Global.work.equipDistance then "rollUp" else nil end
		if phase ~= "empty" then return nil end
		local carpet = player:GetAttribute("CarpetState")
		if carpet == "carrying" and carpetDistance() <= CARRY.placeRange then return "place" end
		if carpet == "clean" and owns("rugCannon") and carpetDistance() <= CARRY.placeRange then return "shoot" end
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
		elseif action == "shoot" then
			Net.get("ShootCarpets"):FireServer()
		end
	end
	hud.rollUp.Activated:Connect(tryRollUp) -- with the cursor freed (Alt)
	carryPrompt.Activated:Connect(interact)
	interactAction.Pressed:Connect(interact) -- E / gamepad X / the prompt or roll-up button on touch

	-- grows with every new spot, falls level by level when none comes
	local function countCombo(share: number, now: number)
		local cfg = Extras.combo
		if share > comboShare + 0.001 then
			comboFill += (share - comboShare) / cfg.perLevel
			comboShare, comboSeen = share, now
			if comboFill >= 1 then
				comboFill = if combo < cfg.max then comboFill - 1 else 1
				if combo < cfg.max then
					combo += 1
					Sfx.play("star", 0.35, 0.9 + combo * 0.12)
				end
			end
		elseif now - comboSeen > cfg.idle then
			comboSeen = now
			comboFill = if combo > 1 then 0.6 else 0
			combo = math.max(1, combo - 1)
		end
	end
	local function hideMissed()
		lastProgress = os.clock()
		if missedShown then
			missedShown = false
			fx:showMissed({})
		end
	end

	local function progress(now: number)
		local current = step()
		if findAt and sim:crustAt(findAt.X, findAt.Y) < 0.1 then -- the mud above it is gone
			fx:found(view:worldAt(findAt.X, findAt.Y), player:GetAttribute("CarpetFind") :: string)
			findAt = nil
			Net.get("Uncovered"):FireServer()
		end
		local share = sim:share(current.metric)
		countCombo(share, now)
		local clean = share -- the last step measures "clean"
		if share > bestClean + 1e-4 then
			bestClean = share
			hideMissed()
		elseif not missedShown and share >= Global.missedShowAt and now - lastProgress >= Global.missedIdleSeconds then
			missedShown = true
			local points = {}
			for k, uv in sim:missedSpots(Global.missedBlock, Global.missedMax, Global.missedBlock ^ 2 / 8, current.metric) do
				points[k] = view:worldAt(uv.X, uv.Y)
			end
			fx:showMissed(points)
		end
		local stageProgress = math.clamp(share / (current.doneAt or Global.autoRollAt), 0, 1)
		-- The four stages contribute one segment each; backtracking within a stage never moves the HUD backwards.
		bestProcess = math.max(bestProcess, (stepIndex - 1 + stageProgress) / #Global.steps)
		hud:setProgress(bestProcess)
		if current.doneAt then
			if share >= current.doneAt then
				-- the step ends here; what is still missing stays and is taken along by the next steps
				fx:stepDone(current.id, view.rug)
				stepIndex += 1
				hud:setStep(stepIndex)
				shotAt, bestClean, comboShare = nil, 0, sim:share(step().metric)
				hideMissed()
				fx:release()
				lastUV, lastOnCarpet = nil, nil
				if holding then fx:press(step().id) end
			end
			return
		end
		if clean >= Global.rollUpAt and stars == 0 then sim:flattenCrust() end
		local n = Economy.starsFor(clean)
		if n > stars then
			stars = n
			fx:star(n)
			hud:setStars(n)
		end
		hud:showRollUp(clean >= Global.rollUpAt and not (snapshot and snapshot.finished))
		fx:glitter(clean >= Global.rollUpAt)
		if clean >= Global.autoRollAt then finish() end
	end

	-- one working frame of the current step at the tool head
	local function work(head: Vector3, dt: number, now: number)
		local current = step()
		local uv = view:uvAt(head)
		local r = root()
		local away = if r then head - r.Position else Vector3.zAxis
		if current.id == "squeegee" then
			local blade = rig:bladeDirection() or Vector3.xAxis
			if uv then
				local from = lastUV or uv
				local volume, grime = sim:squeegee(from.X, from.Y, uv.X, uv.Y, cells("squeegee"))
				carryVolume += volume
				carryGrime += grime
				lastUV, lastOnCarpet = uv, head
				-- Measure the curved silhouette, not the rectangular station. A wave reaches
				-- the rim before the handle does, including the inner edge of a ring-shaped rug.
				if CarpetShape.distance(uv.X, uv.Y, sim.seed) >= -0.28 then
					drain(blade)
				else
					view:wave(head, blade, cells("squeegee") * CELL, carryVolume, if carryVolume > 0 then carryGrime / (carryVolume + carryGrime) else 0)
				end
				fx:stroke("squeegee", head, nil)
			else
				-- the lip left the carpet: the wave goes over the edge into the drain
				drain(blade)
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
			-- At high sensitivity, the water still crosses each sampled spot.
			-- Cap the extra sweep exposure so this does not become an instant full rinse.
			local exposure = dt / n
			if current.id == "hose" and n > 1 then
				exposure = math.min(dt, math.max(exposure, 1 / 135))
			end
			for k = 1, n do
				local p = from:Lerp(to, k / n)
				effect(p.X, p.Y, exposure)
			end
		end
		if current.id == "shampoo" then
			if owns("foamCannon") then
				if not shotAt then
					shotAt = now
					rig:recoil()
					fx:cannon(view:worldAt(0.5, 0.5))
				end
				return
			end
			if not uv or not rig:flowing() then
				lastUV = nil
				return
			end
			along(cells("shampoo"), function(u, v, t) sim:streamSoap(u, v, cells("shampoo"), t) end)
			fx:soapSplash(head)
			return
		end
		if current.id == "hose" then
			-- the spray covers exactly the sim's effect disc; it also hits the floor, but only the carpet gets wet
			local hoseRadius = cells("hose")
			local nozzle = rig:nozzle()
			if not uv then
				lastUV = nil
				mudAmount, hoseLoad, mudOrigin = 0, 0, Vector3.zero
				fx:stroke("hose", head, nozzle, hoseRadius * CELL, 0)
				return
			end
			local removed = 0
			along(hoseRadius, function(u, v, t)
				local loosened = sim:hose(u, v, t, hoseRadius)
				if loosened > 0 then mudOrigin += view:worldAt(u, v) * loosened end
				removed += loosened
			end)
			if removed > 0 then mudAmount += removed end
			local contact = math.clamp(removed / math.max(dt, 0.001) / 180, 0, 1)
			hoseLoad += (contact - hoseLoad) * (1 - math.exp(-dt * 19))
			fx:stroke("hose", head, nozzle, hoseRadius * CELL, hoseLoad)
			view:shake(head, hoseRadius * CELL, 26 * dt)
			if mudAmount > 0.16 and now - lastSplash >= 0.045 then
				lastSplash = now
				-- The push follows the jet across the cloth, even while strafing.
				local direction = if nozzle then (head - nozzle.WorldPosition) * Vector3.new(1, 0, 1) else away
				fx:mud(mudOrigin / mudAmount, if direction.Magnitude > 0.1 then direction.Unit else away, mudAmount)
				mudAmount, mudOrigin = 0, Vector3.zero
			end
			return
		end
		-- brush (floor machine)
		if not uv then
			lastUV = nil
			brushLoad = 0
			rig:setLoad(0)
			fx:idle()
			return
		end
		local discCells = cells("brush")
		local radius = discCells * CELL
		local loosened, pops = 0, 0
		along(discCells, function(u, v, t)
			local l, p = sim:brush(u, v, discCells, t)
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
		view:shake(head, radius * 1.05, 45 * dt, 9 * dt) -- the foam swirls along with the disc
		fx:stroke("brush", head, nil, radius, brushLoad)
	end

	-- Studio-only test hook: the player attribute DebugHold presses the button, so a test player can clean without a mouse
	local function pressed(): boolean
		return holding ~= nil or RunService:IsStudio() and player:GetAttribute("DebugHold") == true
	end

	local function frame(dt: number)
		local now = os.clock()
		local distance = carpetDistance()
		local near = distance <= Global.work.equipDistance
		-- First person throughout the hall, including away from the carpet.
		setFirstPerson()
		if fpActive and player:GetAttribute("Cutscene") ~= true then
			hideBody()
			local panelOpen = gui:GetAttribute("PanelOpen") == true
			local released = cursorFree or panelOpen
			UIS.MouseBehavior = if released then Enum.MouseBehavior.Default else Enum.MouseBehavior.LockCenter
			UIS.MouseIconEnabled = released
			dot.Visible = not released
		else
			dot.Visible = false
		end
		local showHud = near and phase ~= "empty"
		if showHud ~= hudShown then
			hudShown = showHud
			hud:setVisible(showHud)
		end
		local action = interaction()
		local offer = (action == "pickup" or action == "place" or action == "shoot") and gui:GetAttribute("PanelOpen") ~= true
		if offer and not carryPrompt.Visible then Ui.pop(carryPrompt) elseif not offer then carryPrompt.Visible = false end
		if carryPrompt.Visible then
			local count = if action == "pickup" then (if snapshot and not snapshot.last then snapshot.capacity else 1) else #string.split(tostring(player:GetAttribute("CarpetBatch")), ",")
			local caption = if count > 1 and action ~= "shoot" then string.format(if action == "pickup" then Texts.carry_pickupMany else Texts.carry_placeMany, count)
				elseif action == "shoot" then Texts.carry_shoot
				elseif action == "pickup" then (if snapshot and snapshot.last then Texts.carry_last else Texts.carry_pickup) else Texts.carry_place
			carryCaption.Text = if UIS.PreferredInput == Enum.PreferredInput.Touch then string.gsub(caption, "^%[E%] ", "")
				elseif UIS.PreferredInput == Enum.PreferredInput.Gamepad then string.gsub(caption, "^%[E%]", "[X]") else caption
		end
		local state = snapshot
		if shotAt and phase == "working" and step().id == "shampoo" then -- the foam of the cannon spreads over everything
			sim:pourSoap(0.5, 0.5, 92, (now - shotAt) / CANNON_SECONDS)
			if now - shotAt >= CANNON_SECONDS then shotAt = nil end
		end
		carryView(if player:GetAttribute("Cutscene") ~= true then workspace.CurrentCamera else nil, dt)
		local blocked = gui:GetAttribute("PanelOpen") == true or player:GetAttribute("Cutscene") == true
		if blocked then holding = nil end
		if phase == "working" and near and not blocked and state and not state.finished then
			local current = step()
			local gold, cannon = owns("goldSet"), owns("foamCannon")
			local key, size = `{current.id}/{state.toolId}/{gold}/{cannon}`, cells(current.id)
			if key == equippedKey and size ~= equippedSize and (current.id == "brush" or current.id == "squeegee") then
				rig:equip(current.id, state.toolId, size * CELL) -- the combo has changed its size: go on working with it
				equippedSize = size
			end
			if key ~= equippedKey then
				stopWork()
				rig.gold, rig.cannon = gold, cannon
				CarpetView.soap = if gold then Color3.fromRGB(255, 205, 84) else nil
				rig:equip(current.id, state.toolId, size * CELL)
				equippedKey, equippedSize = key, size
				fx:setTool(state.toolId)
			end
			local working = pressed()
			local camera = workspace.CurrentCamera
			local target = pointer()
			local pouringStage = current.id == "shampoo"
			if pouringStage and not (target and view:uvAt(target)) then
				working = false -- soap only on the carpet
			end
			rig:aim(target, surfaceY, working, dt, if fpActive and camera then camera.CFrame else nil)
			local head = rig:headPosition()
			if working and head then
				-- Studio-only test hook: the player attribute DebugWorkScale speeds up the work (MCP mouse input is slow)
				local scale = if RunService:IsStudio() then tonumber(player:GetAttribute("DebugWorkScale")) or 1 else 1
				work(head, dt * scale, now)
			elseif working then
				if current.id == "brush" or current.id == "hose" then
					lastUV = nil
					mudAmount, hoseLoad, mudOrigin = 0, 0, Vector3.zero
					brushLoad = 0
					rig:setLoad(0)
				end
				fx:idle()
			end
		else
			putAway()
		end
		wetTime += dt
		if phase == "working" and wetTime >= 0.1 then -- water creeps slowly enough for ten steps a second
			sim:tick(wetTime)
			wetTime = 0
		end
		view:update(dt)
		if phase == "working" and near and not blocked and now - progressAt >= PROGRESS_EVERY then
			-- away from the carpet or behind a menu nothing counts, so the combo waits
			if now - progressAt > 1 then comboSeen = now end
			progressAt = now
			progress(now)
		end
		showCombo(if phase == "working" and near and not blocked and (combo > 1 or comboFill > 0) then combo else nil, comboFill)
	end
	RunService:BindToRenderStep("CarpetFlow", Enum.RenderPriority.Camera.Value + 1, frame)

	UIS.InputBegan:Connect(function(input, processed)
		if processed or holding or gui:GetAttribute("PanelOpen") == true then return end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch or input.KeyCode == Enum.KeyCode.ButtonR2 then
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
end

return CarpetFlow
