--!strict
-- Sfx: every sound of this player through the Audio API (AudioPlayer -> Wire -> output, or a speaker in the world):
-- one-shots, loops, machine hums and the music. Assets: Config/Global.sounds.
-- 3D sounds are heard by the listener Roblox puts on the camera (SoundService.DefaultListenerLocation = Camera).
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Config = game:GetService("ReplicatedStorage").Shared.Config
local Global = require(Config.Global)

local Sfx = {}
local IDS = (Global.sounds :: any) :: { [string]: string }
local SAME = 4 -- one sound plays at most this often at the same time
local SPEAKERS = 3 -- so many machines of a kind are heard; more would only get louder

local output = Instance.new("AudioDeviceOutput")
output.Parent = SoundService

-- the wire lives and dies with owner
local function connect(from: Instance, to: Instance, owner: Instance)
	local wire = Instance.new("Wire")
	wire.SourceInstance, wire.TargetInstance = from, to
	wire.Parent = owner
end
local function source(id: string, volume: number, to: Instance): AudioPlayer
	local p = Instance.new("AudioPlayer")
	p.Asset = id
	p.Volume = volume
	connect(p, to, p)
	p.Parent = SoundService
	return p
end

---------------------------------------------------------------------------------------------------- one-shots and loops

local pools: { [string]: { AudioPlayer } } = {}
local function free(key: string): AudioPlayer?
	if not IDS[key] then return nil end
	local pool = pools[key] or {}
	pools[key] = pool
	for _, p in pool do
		if not p.IsPlaying then return p end
	end
	local p = if #pool < SAME then source(IDS[key], 1, output) else table.remove(pool, 1) :: AudioPlayer
	p:Stop()
	table.insert(pool, p)
	return p
end

-- plays once; without a speed the pitch varies a little, so repeats don't sound robotic
function Sfx.play(key: string, volume: number?, speed: number?)
	local p = free(key)
	if not p then return end
	p.Volume = volume or 1
	p.PlaybackSpeed = speed or (0.94 + math.random() * 0.12)
	p.TimePosition = 0
	p:Play()
end

-- a looping sound that the caller starts, stops and destroys (e.g. the pressure washer while held)
function Sfx.loop(key: string, volume: number): AudioPlayer
	local p = source(IDS[key] or "", volume, output)
	p.Looping = true
	return p
end

---------------------------------------------------------------------------------------------------- sounds in the world

-- full volume close by, about half at a third of the range, silent at its end
local function speaker(part: Instance, range: number): AudioEmitter
	local emitter = Instance.new("AudioEmitter")
	emitter:SetDistanceAttenuation({ [range * 0.12] = 1, [range * 0.35] = 0.45, [range * 0.65] = 0.14, [range] = 0 })
	emitter.Parent = part
	return emitter
end

-- plays once at a part
function Sfx.at(key: string, part: Instance, volume: number?, speed: number?, range: number?)
	if not IDS[key] then return end
	local emitter = speaker(part, range or 70)
	local p = source(IDS[key], volume or 1, emitter)
	p.PlaybackSpeed = speed or (0.94 + math.random() * 0.12)
	local function clean()
		p:Destroy()
		emitter:Destroy()
	end
	p.Ended:Once(clean)
	task.delay(12, clean)
	p:Play()
end

-- an endless machine sound: every part passed here is a speaker of the same player until it is destroyed
type Hum = { player: AudioPlayer, speakers: { AudioEmitter } }
local hums: { [string]: Hum } = {}
function Sfx.hum(key: string, part: Instance, volume: number, range: number): AudioPlayer?
	if not IDS[key] then return nil end
	local hum = hums[key]
	if not hum then
		local p = Instance.new("AudioPlayer")
		p.Asset, p.Volume, p.Looping = IDS[key], volume, true
		p.Parent = SoundService
		hum = { player = p, speakers = {} }
		hums[key] = hum
	end
	if #hum.speakers < SPEAKERS then
		local emitter = speaker(part, range)
		connect(hum.player, emitter, emitter)
		table.insert(hum.speakers, emitter)
		if not hum.player.IsPlaying then hum.player:Play() end
		emitter.Destroying:Once(function()
			table.remove(hum.speakers, table.find(hum.speakers, emitter) :: number)
			if #hum.speakers == 0 then hum.player:Stop() end
		end)
	end
	return hum.player
end

---------------------------------------------------------------------------------------------------- music

-- the first layer that is set plays; without one the calm tracks take turns
local LAYERS = { "story", "event" }
local CALM = { "musicMain", "musicMain2", "musicMain3", "musicMain4", "musicMain5" }
local ONCE = { musicFilm = true }
local MUSIC_VOLUME = 0.3
local bus = Instance.new("AudioFader") -- all music runs through here: the shop's switch mutes it
bus.Parent = SoundService
connect(bus, output, bus)

local listener = Players.LocalPlayer
listener:GetAttributeChangedSignal("MusicOff"):Connect(function()
	TweenService:Create(bus, TweenInfo.new(0.3), { Volume = if listener:GetAttribute("MusicOff") then 0 else 1 }):Play()
end)
if listener:GetAttribute("MusicOff") then bus.Volume = 0 end

local wanted: { [string]: string } = {}
local track: { key: string, player: AudioPlayer }? = nil
local calm = math.random(#CALM)
local function refresh(): AudioPlayer?
	local key = CALM[calm]
	for _, layer in LAYERS do
		if wanted[layer] then
			key = wanted[layer]
			break
		end
	end
	local old = track
	if old and old.key == key then
		if wanted.story or wanted.event then old.player.Looping = true end -- it began as one of the calm tracks, which end
		return old.player
	end
	if not IDS[key] then return nil end
	if old then
		TweenService:Create(old.player, TweenInfo.new(1), { Volume = 0 }):Play()
		task.delay(1.1, function() old.player:Destroy() end)
	end
	local atOnce = key == wanted.story -- the film is cut to its music
	local p = source(IDS[key], if atOnce then MUSIC_VOLUME else 0, bus)
	local resting = key == CALM[calm]
	p.Looping = not resting and not (ONCE :: any)[key]
	p:Play()
	if not atOnce then TweenService:Create(p, TweenInfo.new(1.5), { Volume = MUSIC_VOLUME }):Play() end
	track = { key = key, player = p }
	if resting then
		task.spawn(function()
			while p.Parent and not p.IsReady do task.wait(0.2) end
			task.wait(p.TimeLength - 1.5)
			if track and track.player == p then -- nothing came in between: the next calm track fades in
				calm = calm % #CALM + 1
				refresh()
			end
		end)
	end
	return p
end

-- Sets or (key nil) ends the music of a layer: "story" or "event". The first call starts the music at all.
function Sfx.music(layer: string, key: string?): AudioPlayer?
	wanted[layer] = (if key and IDS[key] then key else nil) :: any
	return refresh()
end

---------------------------------------------------------------------------------------------------- loading

-- The short sounds load right away, a few at a time: the first click must not wait for its download.
task.spawn(function()
	local n = 0
	for key in IDS do
		if string.find(key, "^music") or string.find(key, "^amb") or string.find(key, "Loop$") then continue end
		free(key)
		n += 1
		if n % 6 == 0 then task.wait(0.1) end
	end
end)

return Sfx
