--!strict
-- Visible automation: one robot per bought vacuum robot drives back and forth over its helper rug,
-- and the carpet pile in the corner shows the stage that matches the run's progress.
-- Cheap on purpose (spec 8.2): no EditableImage, just moving models.
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Net = require(Shared.Net)
local Types = require(Shared.Types)
local Map = require(Shared.Config.Map1)

local WorldView = {}

-- progress (carpets / goal) at which pile stage 1..5 appears
local PILE_STEPS = { 0.000001, 0.02, 0.1, 0.35, 0.7 }

local function setVisible(model: Instance, visible: boolean)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then d.Transparency = if visible then 0 else 1 end
	end
end

function WorldView.start()
	if not game:IsLoaded() then game.Loaded:Wait() end
	local hall = workspace:WaitForChild("Hall")
	local spots = hall:WaitForChild("HelperSpots")
	local pile = hall:WaitForChild("Pile")
	-- the shop's display robot doubles as the template (ServerStorage is not visible to clients)
	local template = hall:WaitForChild("Shop"):WaitForChild("Items"):WaitForChild("vacuumRobot"):WaitForChild("Display") :: Model
	local robotDef = Map.helpers[1]
	local up = Map.helperUpgrades.speed

	type Bot = { model: Model, rug: Model, phase: number }
	local bots: { Bot } = {}
	local cycle = robotDef.cycleSeconds

	local function ensureBots(count: number)
		local wanted = math.min(count, #spots:GetChildren())
		while #bots < wanted do
			-- lihfolk-ignore: findfirstchild-chain (nil-checked on the next line)
			local rug = spots:FindFirstChild(`Spot{#bots + 1}`) :: Model?
			if not rug then break end
			local model = template:Clone()
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide = false
					d.CanQuery = false
				end
			end
			model.Parent = workspace
			table.insert(bots, { model = model, rug = rug, phase = math.random() })
		end
	end

	local currentStage = -1 -- forces the first State to hide every stage at progress 0
	local function showStage(progress: number)
		local stage = 0
		for i, step in PILE_STEPS do
			if progress >= step then stage = i end
		end
		if stage == currentStage then return end
		currentStage = stage
		for i = 1, 5 do
			local m = pile:FindFirstChild(`Stage{i}`)
			if m then setVisible(m, i == stage) end
		end
	end

	Net.get("State").OnClientEvent:Connect(function(state: Types.RunSnapshot)
		local robot = state.helpers[robotDef.id]
		if robot then
			ensureBots(robot.count)
			cycle = robotDef.cycleSeconds / (1 + up.step * robot.speed)
		end
		showStage(state.carpets / state.goal)
	end)

	-- each robot sweeps its rug in a back-and-forth lane pattern once per cycle
	RunService.RenderStepped:Connect(function()
		local t = os.clock()
		for _, bot in bots do
			local cf, size = bot.rug:GetBoundingBox()
			local p = ((t / cycle) + bot.phase) % 1
			local lane = math.floor(p * 4) -- 4 lanes across the rug
			local along = (p * 4) % 1
			if lane % 2 == 1 then along = 1 - along end
			local x = (along - 0.5) * (size.X - 1.4)
			local z = ((lane + 0.5) / 4 - 0.5) * (size.Z - 1)
			local heading = if lane % 2 == 1 then math.pi else 0
			local pos = cf * CFrame.new(x, size.Y / 2 + 0.32, z) * CFrame.Angles(0, heading - math.pi / 2, 0)
			bot.model:PivotTo(pos)
		end
	end)
end

return WorldView
