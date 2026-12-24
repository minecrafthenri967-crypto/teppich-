--!strict
-- Mood: every mountain has its own time of day - the first one is cleaned in the evening light of the place, the second on
-- a bright morning, the third under the stars, and so on. Local to this client, so everybody sees his own.
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local hex = Color3.fromHex
type Look = { light: { [string]: any }, air: { [string]: any } }
local LOOKS: { Look } = {
	{
		light = { Brightness = 3.05, ExposureCompensation = 0.07, Ambient = hex("777687"), OutdoorAmbient = hex("9AA8B5"), ClockTime = 15.9 },
		air = { Density = 0.36, Haze = 2.4, Glare = 0.4, Color = hex("FFAA78"), Decay = hex("BE5F5A") },
	},
	{
		light = { Brightness = 3, ExposureCompensation = 0.02, Ambient = hex("8A93A6"), OutdoorAmbient = hex("A9BCCB"), ClockTime = 10.4 },
		air = { Density = 0.3, Haze = 1.4, Glare = 0.1, Color = hex("BFE4FF"), Decay = hex("7FB8E8") },
	},
	{
		light = { Brightness = 3, ExposureCompensation = 0.42, Ambient = hex("7C80B8"), OutdoorAmbient = hex("B2B6F0"), ClockTime = 20.6 },
		air = { Density = 0.34, Haze = 2, Glare = 0, Color = hex("8A7BE0"), Decay = hex("4A3F9E") },
	},
}

local Mood = {}
local shown = 1 -- the place is saved in the first look

-- mountains: how many the player has finished; seconds: how long the change takes
function Mood.set(mountains: number, seconds: number)
	local index = mountains % #LOOKS + 1
	if index == shown then return end
	shown = index
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	TweenService:Create(Lighting, info, LOOKS[index].light):Play()
	local air = Lighting:FindFirstChildOfClass("Atmosphere")
	if air then TweenService:Create(air, info, LOOKS[index].air):Play() end
end

return Mood
