--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Format = require(ReplicatedStorage.Shared.Format)

local PayoutStand = {}
export type Stand = {playSale: (Stand, BasePart, number) -> ()}
local PROMPT_RANGE = 13 -- from the edge of the green mat
local GREEN = Color3.fromRGB(142, 255, 131)
local DARK_GREEN = Color3.fromRGB(25, 55, 42)

local function anchor(name: string, frame: CFrame, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = Vector3.one
	part.CFrame = frame
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = parent
	return part
end

local function promptAt(parent: Part, action: string, object: string, callback: (Player) -> ())
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Prompt"
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.KeyboardKeyCode, prompt.GamepadKeyCode = Enum.KeyCode.E, Enum.KeyCode.ButtonX
	prompt.MaxActivationDistance = PROMPT_RANGE
	prompt.RequiresLineOfSight = false
	prompt.HoldDuration = 0
	prompt.Triggered:Connect(function(player)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if player.Parent ~= Players or not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then return end
		if (root.Position - parent.Position).Magnitude <= PROMPT_RANGE then
			callback(player)
		end
	end)
	prompt.Parent = parent
end

local function partNamed(model: Instance, name: string): BasePart?
	local found = model:FindFirstChild(name, true)
	return if found and found:IsA("BasePart") then found else nil
end

local function registerFeedback(folder: Folder, frame: CFrame, originalDigits: BasePart?): (number) -> ()
	local register = anchor("Register", frame, folder)
	if originalDigits then
		-- The exported example number is replaced by the live register readout.
		originalDigits.Transparency = 1
		register.Size = Vector3.new(originalDigits.Size.X * 2.45, originalDigits.Size.Y * 2.2, 0.015)
	else
		register.Size = Vector3.new(0.65, 0.2, 0.015)
	end
	local face = Instance.new("SurfaceGui")
	face.Face = Enum.NormalId.Front
	face.LightInfluence = 0
	face.CanvasSize = Vector2.new(256, 64)
	face.Parent = register
	local value = Instance.new("TextLabel")
	value.BackgroundColor3 = DARK_GREEN
	value.BorderSizePixel = 0
	value.TextColor3 = GREEN
	value.Size = UDim2.fromScale(1, 1)
	value.Font = Enum.Font.GothamBold
	value.TextScaled = true
	value.Text = "BEREIT"
	value.Parent = face

	local glow = Instance.new("PointLight")
	glow.Color = GREEN
	glow.Range = 4
	glow.Brightness = 0
	glow.Parent = register

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "PayoutReadout"
	billboard.Size = UDim2.fromOffset(168, 42)
	billboard.MaxDistance = 32
	billboard.AlwaysOnTop = false
	billboard.Enabled = false
	billboard.Parent = register
	local cash = Instance.new("TextLabel")
	cash.Size = UDim2.fromScale(1, 1)
	cash.BackgroundTransparency = 1
	cash.TextColor3 = GREEN
	cash.TextStrokeColor3 = DARK_GREEN
	cash.TextStrokeTransparency = 0.04
	cash.TextScaled = true
	cash.Font = Enum.Font.BuilderSansExtraBold
	cash.Parent = billboard

	local feedbackId = 0
	local lightTween: Tween?
	local riseTween: Tween?
	local fadeTween: Tween?
	return function(amount)
		feedbackId += 1
		local current = feedbackId
		if lightTween then lightTween:Cancel() end
		if riseTween then riseTween:Cancel() end
		if fadeTween then fadeTween:Cancel() end
		local text = "+$" .. Format.money(amount)
		value.Text, cash.Text = text, text
		glow.Brightness = 1.7
		cash.TextTransparency, cash.TextStrokeTransparency = 0, 0.04
		billboard.StudsOffsetWorldSpace = frame.LookVector * 0.24 + frame.UpVector * 0.47
		billboard.Enabled = true
		lightTween = TweenService:Create(glow, TweenInfo.new(0.6, Enum.EasingStyle.Quad), { Brightness = 0 })
		riseTween = TweenService:Create(billboard, TweenInfo.new(0.38, Enum.EasingStyle.Back), {
			StudsOffsetWorldSpace = frame.LookVector * 0.4 + frame.UpVector * 1.28,
		})
		lightTween:Play()
		riseTween:Play()
		task.delay(0.8, function()
			if feedbackId ~= current or not register.Parent then return end
			local fade = TweenService:Create(cash, TweenInfo.new(0.32), { TextTransparency = 1, TextStrokeTransparency = 1 })
			fadeTween = fade
			fade:Play()
			fade.Completed:Wait()
			if feedbackId ~= current or not register.Parent then return end
			billboard.Enabled = false
			value.Text = "BEREIT"
		end)
	end
end

function PayoutStand.new(onSell: (Player) -> ()): Stand?
	local model = workspace:FindFirstChild("CarpetPayoutStand", true)
	local belt = model and partNamed(model, "Conveyor - Silver")
	if not model or not belt then
		warn("PayoutStand: CarpetPayoutStand/Conveyor - Silver fehlt")
		return nil
	end
	local rim = partNamed(model, "Conveyor - Edge")
	local digits = partNamed(model, "12.50")
	local customerDigits = partNamed(model, "12.001")
	if customerDigits then customerDigits.Transparency = 1 end -- a second example price from the import
	local basis = belt.CFrame
	local runLength, width = belt.Size.X, belt.Size.Z
	-- The rail mesh's upper edge meets the roller tops; the silver group also contains taller bolts.
	local deckY = if rim then basis:PointToObjectSpace(rim.Position + rim.CFrame.UpVector * (rim.Size.Y * 0.5)).Y
		else belt.Size.Y * 0.3
	local registerFrame = if digits then digits.CFrame * CFrame.new(0, 0, -0.02)
		else basis * CFrame.new(-runLength * 1.72, deckY + 1.6, -width * 0.12)
	local registerLocal = basis:PointToObjectSpace(registerFrame.Position)
	local folder = Instance.new("Folder")
	folder.Name = "PayoutStandInteraction"
	-- Roblox only shows a prompt whose anchor is on the screen. Three anchors behind the counter, at eye level, keep one
	-- in view wherever a player stands in front of it. The middle one comes first: the guide arrows lead there.
	local left, right = runLength * 0.2, registerLocal.X
	for _, x in { (left + right) / 2, left, right } do
		local place = basis * CFrame.new(x, deckY + 1.7, width * 0.2)
		promptAt(anchor("Sell", place, folder), "Verkaufen", "Teppichabgabe", onSell)
	end
	local showRegister = registerFeedback(folder, registerFrame, digits)
	folder.Parent = workspace

	local nextVisualAt = 0
	local stand = {}
	function stand:playSale(roll: BasePart, amount: number)
		-- Sales resolve immediately. Stagger only the visuals so consecutive rolls stay separated.
		local now = os.clock()
		local startAt = math.max(nextVisualAt, now)
		nextVisualAt = startAt + 0.42
		task.delay(startAt - now, function()
			if not folder.Parent then
				roll:Destroy()
				return
			end
			roll.Name = "SoldCarpet"
			roll.Anchored = true
			roll.CanCollide, roll.CanTouch, roll.CanQuery = false, false, false
			local fit = math.min(1, width * 0.81 / roll.Size.X)
			local pieces = { roll } :: { BasePart } -- a round carpet's roll has a thicker middle on it
			for _, child in roll:GetChildren() do
				if child:IsA("BasePart") then table.insert(pieces, child) end
			end
			for _, piece in pieces do piece.Size *= Vector3.new(fit, 1, 1) end
			local radius = roll.Size.Y * 0.5
			local startX, endX = runLength * 0.43, -runLength * 0.44
			local function deckFrame(x: number, height: number, spin: number): CFrame
				local point = basis:PointToWorldSpace(Vector3.new(x, deckY + radius + height, 0))
				return CFrame.lookAt(point, point - basis.RightVector, basis.UpVector) * CFrame.Angles(-spin, 0, 0)
			end
			roll.CFrame = deckFrame(startX, 0.47, 0)
			roll.Parent = folder
			local land = TweenService:Create(roll, TweenInfo.new(0.15, Enum.EasingStyle.Quad), { CFrame = deckFrame(startX, 0, 0) })
			land:Play()
			land.Completed:Wait()
			if not roll.Parent then return end
			-- Independent pose samples preserve a consistent roll angle even across a full revolution.
			for i = 1, 8 do
				local fraction = i / 8
				local x = startX + (endX - startX) * fraction
				local frame = deckFrame(x, 0, (startX - x) / radius)
				local advance = TweenService:Create(roll, TweenInfo.new(0.085, Enum.EasingStyle.Linear), { CFrame = frame })
				advance:Play()
				advance.Completed:Wait()
				if not roll.Parent then return end
			end
			showRegister(amount)
			local drop = TweenService:Create(roll, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				CFrame = deckFrame(endX - radius, -0.4, (startX - endX) / radius + 1),
				Transparency = 1,
			})
			for _, child in roll:GetDescendants() do
				if child:IsA("Decal") or child:IsA("BasePart") then TweenService:Create(child, TweenInfo.new(0.22), { Transparency = 1 }):Play() end
			end
			drop:Play()
			drop.Completed:Wait()
			roll:Destroy()
		end)
	end
	return stand
end

return PayoutStand
