--!strict
-- 2D sound effects through the Audio API (AudioPlayer -> Wire -> AudioDeviceOutput).
local SoundService = game:GetService("SoundService")
local Global = require(game.ReplicatedStorage.Shared.Config.Global)

local Sfx = {}
local output = Instance.new("AudioDeviceOutput")
output.Parent = SoundService

local function player(id: string, volume: number, speed: number, loop: boolean): AudioPlayer
	local p = Instance.new("AudioPlayer")
	p.Asset = id
	p.Volume = volume
	p.PlaybackSpeed = speed
	p.Looping = loop
	local wire = Instance.new("Wire")
	wire.SourceInstance = p
	wire.TargetInstance = output
	wire.Parent = p
	p.Parent = SoundService
	return p
end

-- one-shot with a little pitch variation so repeats don't sound robotic
function Sfx.play(key: string, volume: number?, speed: number?)
	local p = player(Global.sounds[key], volume or 1, speed or (0.9 + math.random() * 0.2), false)
	p:Play()
	p.Ended:Once(function() p:Destroy() end)
	task.delay(5, function() if p.Parent then p:Destroy() end end)
end

-- a looping sound that the caller starts/stops (e.g. the pressure washer while held)
function Sfx.loop(key: string, volume: number): AudioPlayer
	return player(Global.sounds[key], volume, 1, true)
end

return Sfx
