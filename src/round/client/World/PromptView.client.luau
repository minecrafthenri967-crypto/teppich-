--!strict
-- PromptView: every "press E" prompt in the look of the interface instead of Roblox' grey default.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Texts = require(game:GetService("ReplicatedStorage").Shared.Texts)
local Juice = require(script.Parent.Parent.Hud.Juice)
local Sfx = require(script.Parent.Parent.Wipe.Sfx)
local Ui = require(script.Parent.Parent.Hud.Ui)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local function restyle(d: Instance)
	if d:IsA("ProximityPrompt") then d.Style = Enum.ProximityPromptStyle.Custom end
end
workspace.DescendantAdded:Connect(restyle)
for _, d in workspace:GetDescendants() do restyle(d) end

local PAD = { [Enum.KeyCode.ButtonX] = "X", [Enum.KeyCode.ButtonY] = "Y", [Enum.KeyCode.ButtonA] = "A", [Enum.KeyCode.ButtonB] = "B" }

-- Invisible interaction anchors disappear from the 3D view at close range. Dock the action
-- in the safe area between the thumb controls. The prompt still owns distance and input.
local root = playerGui:WaitForChild("CarpetGameHUD"):WaitForChild("HUD") :: Frame
local controls = root:WaitForChild("CarpetControls") :: Frame
local canvasScale = root:WaitForChild("CanvasScale") :: UIScale

ProximityPromptService.PromptShown:Connect(function(prompt, inputType)
	local canvas = Ui.frame(controls, UDim2.new(0.5, 0, 1, -24), UDim2.fromOffset(370, 108))
	canvas.AnchorPoint = Vector2.new(0.5, 1)
	canvas.Name = "InteractionPrompt"
	canvas.ZIndex = 3
	local scale = Instance.new("UIScale")
	scale.Parent = canvas
	local function fit()
		-- Keep the physical target large enough to tap on short landscape screens.
		local minimum = if UserInputService.TouchEnabled then 0.69 else 0.53
		scale.Scale = math.max(1, minimum / math.max(canvasScale.Scale, 0.01))
	end
	local function visibility()
		canvas.Position = UDim2.new(0.5, 0, 1, -24 - (tonumber(controls:GetAttribute("BottomClear")) or 0))
		local dialogue = root:FindFirstChild("Dialogue")
		local roll = controls:FindFirstChild("RollUp")
		canvas.Visible = controls:GetAttribute("PanelOpen") ~= true and player:GetAttribute("Cutscene") ~= true
			and not (dialogue and dialogue:IsA("GuiObject") and dialogue.Visible)
			and not (roll and roll:IsA("GuiObject") and roll.Visible)
	end
	fit()
	visibility()
	local hasObject = prompt.ObjectText ~= ""
	local card, face = Ui.card(canvas, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(330, 80), "glass")
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	local cap, capFace = Ui.card(card, UDim2.fromOffset(40, 40), UDim2.fromOffset(58, 58), "green", 13)
	cap.AnchorPoint = Vector2.new(0.5, 0.5)
	cap.ZIndex = 2
	Juice.animate(cap, function(t) Juice.scale(cap).Scale = 1 + math.max(0, math.sin(t * 6)) * 0.12 end)
	local key: string
	if inputType == Enum.ProximityPromptInputType.Touch then
		key = "Tipp"
	elseif inputType == Enum.ProximityPromptInputType.Gamepad then
		key = PAD[prompt.GamepadKeyCode] or prompt.GamepadKeyCode.Name
	else
		key = UserInputService:GetStringForKeyCode(prompt.KeyboardKeyCode)
	end
	Ui.text(capFace, key, UDim2.fromOffset(4, 4), UDim2.new(1, -8, 1, -8), if key == "Tipp" then 28 else 42, Ui.white)
	local action = Ui.text(face, prompt.ActionText, UDim2.fromOffset(82, if hasObject then 4 else 16), UDim2.new(1, -94, 0, if hasObject then 42 else 46), 34)
	local object = Ui.text(face, prompt.ObjectText, UDim2.fromOffset(82, 46), UDim2.new(1, -94, 0, 26), 21, Ui.soft)

	local connections: { RBXScriptConnection } = {
		canvasScale:GetPropertyChangedSignal("Scale"):Connect(fit),
		controls:GetAttributeChangedSignal("PanelOpen"):Connect(visibility),
		controls:GetAttributeChangedSignal("BottomClear"):Connect(visibility),
		player:GetAttributeChangedSignal("Cutscene"):Connect(visibility),
		prompt:GetPropertyChangedSignal("ActionText"):Connect(function() action.Text = prompt.ActionText end),
		prompt:GetPropertyChangedSignal("ObjectText"):Connect(function() object.Text = prompt.ObjectText end),
	}
	local function watch(d: Instance)
		if (d.Name == "Dialogue" or d.Name == "RollUp") and d:IsA("GuiObject") then
			table.insert(connections, d:GetPropertyChangedSignal("Visible"):Connect(visibility))
			visibility()
		end
	end
	for _, parent in {root, controls} do
		table.insert(connections, parent.ChildAdded:Connect(watch))
		for _, child in parent:GetChildren() do watch(child) end
	end
	if prompt.HoldDuration > 0 then
		local track, fill = Ui.bar(card, UDim2.new(0, 82, 1, 0), UDim2.new(1, -94, 0, 16), "green")
		track.Visible = false
		local size = track:FindFirstChildWhichIsA("Frame") :: Frame
		table.insert(connections, prompt.PromptButtonHoldBegan:Connect(function()
			track.Visible = true
			fill(0, true)
			size.Visible = true
			TweenService:Create(size, TweenInfo.new(prompt.HoldDuration, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 1) }):Play()
		end))
		table.insert(connections, prompt.PromptButtonHoldEnded:Connect(function() track.Visible = false end))
	end
	table.insert(connections, prompt.Triggered:Connect(function()
		if prompt.ActionText == Texts.button_tooExpensive then
			Sfx.play("denied", 0.5, 1)
			return
		end
		Juice.bump(card, 1.15)
		Juice.burst(cap, { "glint", "star" }, 10, 100)
	end))

	-- tapping or clicking the card works like the key
	local button = Instance.new("TextButton")
	button.Text = ""
	button.BackgroundTransparency = 1
	button.Size = UDim2.fromScale(1, 1)
	button.ZIndex = 3
	local holding = false
	button.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			holding = true
			prompt:InputHoldBegin()
		end
	end)
	button.InputEnded:Connect(function(input)
		if holding and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
			holding = false
			prompt:InputHoldEnd()
		end
	end)
	button.Parent = card
	Ui.pop(card, 0.5)

	prompt.PromptHidden:Wait()
	if holding then prompt:InputHoldEnd() end
	for _, connection in connections do connection:Disconnect() end
	canvas:Destroy()
end)
