--!strict
-- PayoutPrompts: the counter only offers the sale to somebody who brings clean carpets.
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local stand = workspace:WaitForChild("PayoutStandInteraction", 15)
if not stand then return end

local function refresh()
	for _, prompt in stand:GetDescendants() do
		if prompt:IsA("ProximityPrompt") then prompt.Enabled = player:GetAttribute("CarpetState") == "clean" end
	end
end
player:GetAttributeChangedSignal("CarpetState"):Connect(refresh)
stand.DescendantAdded:Connect(refresh)
refresh()
