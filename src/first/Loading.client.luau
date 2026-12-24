--!strict
-- Loading: the first thing a player sees. Covers everything until the place, its models and its pictures are here, with the
-- real progress. Stands alone: at this moment nothing else has arrived yet.
-- Tells the game that it is ready with the player attribute Loaded; the game opens it with the attribute GameReady (Film).
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local PATIENCE = 20 -- seconds for pictures and models; whoever has a slow connection may play without the last ones
local WORKERS = 12
local BACKGROUND = "rbxassetid://70417826017379" -- assets/ui/glyphs/loading.jpg
local INK, WORDS, SOFT, ACCENT = Color3.fromHex("16181D"), Color3.fromHex("F4F1EA"), Color3.fromHex("A3A9B6"), Color3.fromHex("FFC23D")
local BIG = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
local SMALL = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold)
local TIPS = {
	"Tipp: Wisch ohne Pause, dann steigt deine Combo.",
	"Tipp: Neue Werkzeuge gibt es an der Werkbank.",
	"Tipp: Drei Sterne bringen doppelt so viel Geld.",
	"Tipp: Maschinen brauchen Mitarbeiter, die Teppiche bringen.",
}

local player = Players.LocalPlayer
local gui = Instance.new("ScreenGui")
gui.Name = "Loading"
gui.DisplayOrder, gui.ScreenInsets, gui.ResetOnSpawn = 1000, Enum.ScreenInsets.None, false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
local group = Instance.new("CanvasGroup") -- fades as one
group.Size, group.BackgroundColor3, group.BorderSizePixel = UDim2.fromScale(1, 1), INK, 0
group.Parent = gui
local picture = Instance.new("ImageLabel")
picture.Size, picture.BackgroundTransparency, picture.Image = UDim2.fromScale(1, 1), 1, BACKGROUND
picture.ScaleType, picture.ImageTransparency = Enum.ScaleType.Crop, 1
picture.Parent = group
local shade = Instance.new("Frame")
shade.Size, shade.BackgroundColor3, shade.BorderSizePixel = UDim2.fromScale(1, 1), INK, 0
local dark = Instance.new("UIGradient")
dark.Rotation = 90
dark.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 1), NumberSequenceKeypoint.new(0.85, 0.05), NumberSequenceKeypoint.new(1, 0) })
dark.Parent = shade
shade.Parent = group

-- sizes are shares of the screen, so it fits a phone as well as a television
local function text(value: string, font: Font, color: Color3, x: number, y: number, width: number, height: number, align: Enum.TextXAlignment): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency, label.Text, label.FontFace, label.TextColor3 = 1, value, font, color
	label.Position, label.Size = UDim2.fromScale(x, y), UDim2.fromScale(width, height)
	label.TextScaled, label.TextXAlignment = true, align
	label.Parent = group
	return label
end
local title = text("1.000.000 <font color=\"#FFC23D\">TEPPICHE</font>", BIG, WORDS, 0.055, 0.62, 0.89, 0.19, Enum.TextXAlignment.Left)
title.RichText = true
local doing = text("Lädt …", SMALL, WORDS, 0.055, 0.865, 0.6, 0.036, Enum.TextXAlignment.Left)
local percent = text("0 %", BIG, WORDS, 0.745, 0.855, 0.2, 0.052, Enum.TextXAlignment.Right)
text(TIPS[math.random(#TIPS)], SMALL, SOFT, 0.055, 0.915, 0.89, 0.032, Enum.TextXAlignment.Left)
local track = Instance.new("Frame")
track.Position, track.Size, track.BackgroundColor3, track.BorderSizePixel = UDim2.fromScale(0.055, 0.83), UDim2.fromScale(0.89, 0.013), Color3.fromHex("343945"), 0
track.Parent = group
local fill = Instance.new("Frame")
fill.Size, fill.BackgroundColor3, fill.BorderSizePixel = UDim2.fromScale(0, 1), ACCENT, 0
fill.Parent = track
for _, bar in { track, fill } do
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = bar
end
gui.Parent = player:WaitForChild("PlayerGui")
task.delay(90, gui.Destroy, gui) -- whatever goes wrong below: nobody is locked out
ReplicatedFirst:RemoveDefaultLoadingScreen()
task.spawn(function()
	pcall(ContentProvider.PreloadAsync, ContentProvider, { picture })
	TweenService:Create(picture, TweenInfo.new(0.4), { ImageTransparency = 0 }):Play()
end)

local wanted, shown = 0, 0
local ticker = RunService.RenderStepped:Connect(function(dt)
	shown += (wanted - shown) * math.min(1, dt * 7)
	fill.Size = UDim2.fromScale(shown, 1)
	percent.Text = `{math.floor(shown * 100 + 0.5)} %`
end)

-- the place itself: 0 to 25 percent, Roblox does not tell how far it is
doing.Text = "Teppiche werden abgeladen"
local began = os.clock()
while not game:IsLoaded() do
	wanted = 0.25 * (1 - math.exp(-(os.clock() - began) / 4))
	task.wait(0.1)
end

-- everything that is seen in the first minutes, one thing after the other so that it can be counted
doing.Text = "Wäscherei wird aufgebaut"
local list: { Instance } = {}
local known: { [string]: boolean } = {}
local function add(thing: Instance, id: string)
	if id == "" or known[id] then return end
	known[id] = true
	table.insert(list, thing)
end
for _, root in { player:WaitForChild("PlayerGui"), workspace, game:GetService("ReplicatedStorage"), game:GetService("Lighting") } :: { Instance } do
	for _, d in root:GetDescendants() do
		if d:IsA("MeshPart") then
			add(d, d.MeshId .. d.TextureID)
		elseif d:IsA("Decal") then -- also every Texture
			add(d, d.Texture)
		elseif d:IsA("ImageLabel") then
			add(d, d.Image)
		elseif d:IsA("SurfaceAppearance") then
			local part = d.Parent -- scripts may not read its picture: the model it belongs to tells them apart
			add(d, `surface {part and part.Name} {part and part.Parent and part.Parent.Name}`)
		end
	end
end
local nextOne, finished = 1, 0
for _ = 1, WORKERS do
	task.spawn(function()
		while nextOne <= #list do
			local thing = list[nextOne]
			nextOne += 1
			pcall(ContentProvider.PreloadAsync, ContentProvider, { thing })
			finished += 1
		end
	end)
end
began = os.clock()
while finished < #list and os.clock() - began < PATIENCE do
	wanted = 0.25 + 0.73 * finished / #list
	if finished > #list * 0.6 then doing.Text = "Opa sucht die Handbürste" end
	task.wait(0.05)
end
nextOne = #list + 1
wanted = 1
player:SetAttribute("Loaded", true)

began = os.clock()
while player:GetAttribute("GameReady") ~= true and os.clock() - began < 30 do task.wait() end
ticker:Disconnect()
fill.Size, percent.Text = UDim2.fromScale(1, 1), "100 %"
TweenService:Create(group, TweenInfo.new(0.45), { GroupTransparency = 1 }):Play()
task.wait(0.5)
gui:Destroy()
