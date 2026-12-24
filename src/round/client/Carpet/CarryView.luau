--!strict
-- CarryView: the carpets in the player's own hands, seen in first person: rolls stacked across the lower edge of the
-- picture that sway with every step. The other players see the rolls the server welds to the body instead.
local Shared = game:GetService("ReplicatedStorage").Shared
local CarpetRoll = require(Shared.CarpetRoll)
local Extras = require(Shared.Config.Extras)

local CarryView = {}

local LENGTH, THICK = 2.7, 0.78
local MUD = Color3.fromRGB(118, 72, 40)
-- where the rolls lie, seen from the camera: three below, two in the gaps, one on top
local PLACES = { Vector3.new(0, 0, 0), Vector3.new(0, 0.05, -THICK), Vector3.new(0, 0.62, -THICK / 2), Vector3.new(0, 0.1, -2 * THICK), Vector3.new(0, 0.67, -1.5 * THICK), Vector3.new(0, 1.2, -THICK) }

-- returns update(camera, dt), to be called every frame; camera nil hides the rolls
function CarryView.new(player: Player): (Camera?, number) -> ()
	local folder = Instance.new("Folder")
	folder.Name = "LocalCarry"
	folder.Parent = workspace
	local rolls: { Part } = {}
	local shown, phase, lift = "", 0, 0
	local function build(state: string, batch: string, rarity: string?)
		folder:ClearAllChildren()
		table.clear(rolls)
		lift = -1 -- they come up into the picture
		for i, variant in string.split(batch, ",") do
			if not PLACES[i] then break end
			local clean = state == "clean"
			local rare = if i == 1 and rarity then (Extras.rarities :: any)[rarity] else nil
			local roll = CarpetRoll.new(tonumber(variant) or 1, clean, LENGTH, THICK, rare and rare.color)
			roll.Anchored = true
			for k = 1, if clean then 0 else 6 do
				local spot = Instance.new("Part")
				spot.Shape, spot.Material, spot.Color = Enum.PartType.Ball, Enum.Material.SmoothPlastic, MUD
				spot.Size = Vector3.one * (0.2 + (k * 37 % 10) * 0.018)
				spot.Massless, spot.CanCollide, spot.CanQuery, spot.CanTouch, spot.CastShadow = true, false, false, false, false
				local weld = Instance.new("Weld")
				weld.C0 = CFrame.new((k - 3.5) * 0.36, math.cos(k * 2.4) * THICK * 0.42, math.sin(k * 2.4) * THICK * 0.42)
				weld.Part0, weld.Part1 = roll, spot
				weld.Parent = spot
				spot.Parent = roll
			end
			roll.Parent = folder
			rolls[i] = roll
		end
	end

	return function(camera, dt)
		local state = player:GetAttribute("CarpetState")
		local batch = player:GetAttribute("CarpetBatch")
		local rarity = player:GetAttribute("CarpetRarity")
		local key = if camera and (state == "carrying" or state == "clean") and type(batch) == "string" then `{state} {batch} {rarity}` else ""
		if key ~= shown then
			shown = key
			if key == "" then
				folder:ClearAllChildren()
				table.clear(rolls)
			else
				build(state :: string, batch :: string, if type(rarity) == "string" then rarity else nil)
			end
		end
		if key == "" or not camera then return end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local speed = if root and root:IsA("BasePart") then (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude else 0
		phase += dt * speed * 0.55
		lift += (0 - lift) * math.min(1, dt * 9)
		local sway = math.min(1, speed / 16)
		-- on an upright phone the picture is narrow: further away
		local size = camera.ViewportSize
		local away = if size.X < size.Y then 4 else 3.15
		local at = camera.CFrame * CFrame.new(math.sin(phase) * 0.05 * sway, -1.55 + lift + math.abs(math.cos(phase)) * 0.06 * sway, -away) * CFrame.Angles(0.12, 0.1, math.sin(phase) * 0.012 * sway)
		for i, roll in rolls do roll.CFrame = at * CFrame.new(PLACES[i]) end
	end
end

return CarryView
