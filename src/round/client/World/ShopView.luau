--!strict
-- Wall shop signs: shows name, price and state (owned / next affordable glows / locked) for every
-- Workspace.Hall.Shop.Items.<id> and enables its prompt only when buying makes sense for this player.
local Shared = game:GetService("ReplicatedStorage").Shared
local Net = require(Shared.Net)
local Types = require(Shared.Types)
local Economy = require(Shared.Economy)
local Format = require(Shared.Format)
local Texts = require(Shared.Texts)
local Map = require(Shared.Config.Map1)

local ShopView = {}

local Global = require(Shared.Config.Global)
local ui = Global.uiImages

type Sign = { item: Instance, kind: string, tag: ImageLabel, price: TextLabel, glow: Highlight, prompt: ProximityPrompt? }

local function text(parent: Instance, value: string, pos: UDim2, size: UDim2, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.Position = pos
	label.Size = size
	label.BackgroundTransparency = 1
	label.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeTransparency = 0
	label.TextStrokeColor3 = Color3.fromRGB(53, 26, 42)
	label.Text = value
	label.Parent = parent
	return label
end

local function image(parent: Instance, key: string, pos: UDim2, size: UDim2): ImageLabel
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.ScaleType = Enum.ScaleType.Fit
	img.Image = ui[key]
	img.Position = pos
	img.Size = size
	img.Parent = parent
	return img
end

-- name plaque on top, round hanging price tag below (user's UI kit images)
local function makeSign(item: Instance, kind: string): Sign?
	local board = item:FindFirstChild("Sign")
	if not (board and board:IsA("BasePart")) then return nil end
	local isTool = kind == "tool"
	-- Keep the display clear of the pegboard and robot pedestal without moving the purchase anchors.
	local display = Instance.new("Part")
	display.Name = "ShopSignDisplay"
	display.Size = board.Size
	display.CFrame = board.CFrame + (if isTool
		then board.CFrame.LookVector * 0.7 + Vector3.new(0, -0.45, 0)
		else Vector3.new(0, 0.95, 0))
	display.Anchored = true
	display.Transparency = 1
	display.CanCollide = false
	display.CanTouch = false
	display.CanQuery = false
	display.Parent = board
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 80
	gui.LightInfluence = 0
	local plaque = image(gui, "plaque", UDim2.fromScale(0, if isTool then 0.28 else 0), UDim2.fromScale(1, if isTool then 0.28 else 0.38))
	local name = text(plaque, Texts[`{kind}_{item.Name}`] or item.Name, UDim2.fromScale(0.21, 0.28), UDim2.fromScale(0.58, 0.44), Color3.fromRGB(66, 33, 28))
	name.TextStrokeTransparency = 1
	local tagTop = if isTool then 0.54 else 0.4
	local tag = image(gui, "tagYellow", UDim2.fromScale(0.5, tagTop), UDim2.fromScale(0.6, 1 - tagTop))
	tag.AnchorPoint = Vector2.new(0.5, 0)
	local price = text(tag, "", UDim2.fromScale(0.18, 0.37), UDim2.fromScale(0.64, 0.36), Color3.new(1, 1, 1))
	gui.Parent = display
	local glow = Instance.new("Highlight")
	glow.FillTransparency = 1
	glow.OutlineColor = Color3.fromRGB(90, 255, 120)
	glow.Enabled = false
	glow.Adornee = item
	glow.Parent = item
	return { item = item, kind = kind, tag = tag, price = price, glow = glow, prompt = nil }
end

function ShopView.start()
	-- the shop replicates after this script starts: wait for the place, then also catch late items
	if not game:IsLoaded() then game.Loaded:Wait() end
	local items = workspace:WaitForChild("Hall"):WaitForChild("Shop"):WaitForChild("Items")
	local signs: { Sign } = {}
	local function add(item: Instance)
		local kind = item:GetAttribute("ItemType")
		if kind ~= "tool" and kind ~= "helper" then return end
		item:WaitForChild("Sign", 5)
		local sign = makeSign(item, kind)
		if sign then table.insert(signs, sign) end
	end
	items.ChildAdded:Connect(add)
	for _, item in items:GetChildren() do task.spawn(add, item) end
	local toolIndex: { [string]: number } = {}
	for i, tool in Map.tools do toolIndex[tool.id] = i end
	local helperDefs: { [string]: Types.HelperDef } = {}
	for _, def in Map.helpers do helperDefs[def.id] = def end

	Net.get("State").OnClientEvent:Connect(function(state: Types.RunSnapshot)
		local current = toolIndex[state.toolId] or 1
		for _, sign in signs do
			-- prompts are created by the server and replicate a moment later
			sign.prompt = sign.prompt or sign.item:FindFirstChildWhichIsA("ProximityPrompt", true)
			local cost, canBuy, owned = 0, false, false
			if sign.kind == "tool" then
				local index = toolIndex[sign.item.Name]
				if not index then continue end
				owned = index <= current
				cost = Map.tools[index].price
				canBuy = index == current + 1
			else
				local def = helperDefs[sign.item.Name]
				if not def then continue end
				local count = state.helpers[def.id] and state.helpers[def.id].count or 0
				cost = Economy.helperPrice(def, count)
				canBuy = count < def.maxCount
			end
			local affordable = canBuy and state.money >= cost and not state.finished
			sign.price.Text = if owned then "✓" else Format.money(cost)
			sign.tag.Image = ui[if owned then "tagGreen" elseif canBuy then "tagYellow" else "tagGrey"]
			sign.glow.Enabled = affordable
			if sign.prompt then sign.prompt.Enabled = canBuy and not state.finished end
		end
	end)
end

return ShopView
