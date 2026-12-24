--!strict
-- ShopView: the signs in the hall. Every Workspace.Hall.Shop.Items.<id> gets a paper sign with icon, name and price tag;
-- the tag is green when it can be bought now, yellow when owned, grey otherwise. Prompts only show when buying makes sense.
local Shared = game:GetService("ReplicatedStorage").Shared
local Net = require(Shared.Net)
local Types = require(Shared.Types)
local Economy = require(Shared.Economy)
local Format = require(Shared.Format)
local Texts = require(Shared.Texts)
local Map = require(Shared.Config.Map1)
local Ui = require(script.Parent.Parent.Hud.Ui)

local ShopView = {}

type Sign = { item: Instance, kind: string, tag: Frame, price: TextLabel, prompt: ProximityPrompt?, shown: string }

local function makeSign(item: Instance, kind: string): Sign?
	local board = item:FindFirstChild("Sign")
	if not (board and board:IsA("BasePart")) then return nil end
	local isTool = kind == "tool"
	local display = Instance.new("Part")
	display.Name = "ShopSignDisplay"
	display.Size = Vector3.new(3.1, 2.1, 0.12)
	display.CFrame = board.CFrame * CFrame.new(0, if isTool then -0.6 else -0.45, if isTool then -0.45 else -0.1) * CFrame.Angles(math.rad(if isTool then 0 else 12), 0, 0)
	display.Anchored = true
	display.CanCollide, display.CanTouch, display.CanQuery = false, false, false
	display.Transparency = 1
	display.Parent = board
	local gui = Instance.new("SurfaceGui")
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Face = Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(310, 210)
	gui.LightInfluence = 0.2
	local plate, face = Ui.card(gui, UDim2.fromOffset(8, 8), UDim2.fromOffset(294, 104), "white")
	Ui.icon(plate, item.Name, UDim2.fromOffset(-2, -4), 108)
	Ui.text(face, (Texts :: any)[`{kind}_{item.Name}`] or item.Name, UDim2.fromOffset(98, 10), UDim2.new(1, -108, 1, -20), 40)
	local tag, tagFace = Ui.card(gui, UDim2.fromOffset(38, 104), UDim2.fromOffset(234, 82), "grey")
	tag.ZIndex = 2
	local price = Ui.text(tagFace, "", UDim2.fromOffset(12, 4), UDim2.new(1, -24, 1, -8), 52, Ui.white)
	gui.Parent = display
	return { item = item, kind = kind, tag = tag, price = price, prompt = nil, shown = "" }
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
				local count = state.helpers[def.id].count
				cost = Economy.helperPrice(def, count)
				canBuy = count < def.maxCount
				owned = not canBuy
			end
			local color = if owned then "yellow" elseif canBuy and state.money >= cost and not state.finished then "green" else "grey"
			local text = if owned then (if sign.kind == "tool" then "Gekauft" else "MAX") else "$" .. Format.money(cost)
			if sign.shown ~= color .. text then
				sign.shown = color .. text
				sign.price.Text = text
				Ui.recolor(sign.tag, color)
			end
			if sign.prompt then
				sign.prompt.Enabled = canBuy and not state.finished
				sign.prompt.ActionText = if state.money >= cost then Texts.button_buy else Texts.button_tooExpensive
			end
		end
	end)
end

return ShopView
