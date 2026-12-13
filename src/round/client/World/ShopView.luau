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

type Sign = { item: Instance, kind: string, label: TextLabel, price: TextLabel, glow: Highlight, prompt: ProximityPrompt? }

local function makeSign(item: Instance, kind: string): Sign?
	local board = item:FindFirstChild("Sign")
	if not (board and board:IsA("BasePart")) then return nil end
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 60
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 0.45)
	label.BackgroundTransparency = 1
	label.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0
	label.Text = Texts[`{kind}_{item.Name}`] or item.Name
	label.Parent = gui
	local price = label:Clone()
	price.Position = UDim2.fromScale(0, 0.5)
	price.TextColor3 = Color3.fromRGB(255, 214, 70)
	price.Parent = gui
	gui.Parent = board
	local glow = Instance.new("Highlight")
	glow.FillTransparency = 1
	glow.OutlineColor = Color3.fromRGB(90, 255, 120)
	glow.Enabled = false
	glow.Adornee = item
	glow.Parent = item
	return { item = item, kind = kind, label = label, price = price, glow = glow, prompt = nil }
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
			sign.price.Text = if owned then "✓" elseif canBuy then Format.money(cost) else "🔒 " .. Format.money(cost)
			sign.glow.Enabled = affordable
			if sign.prompt then sign.prompt.Enabled = canBuy and not state.finished end
		end
	end)
end

return ShopView
