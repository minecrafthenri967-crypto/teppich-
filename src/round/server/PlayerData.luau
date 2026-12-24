--!strict
-- PlayerData: one saved profile per player (run, gems, story, missions, purchases).
-- Session lock: only the server whose id is stored in the profile may write it, so two servers never overwrite each
-- other. Every write goes through UpdateAsync and checks the lock again. Studio play uses its own store.
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local STORE_NAME = if RunService:IsStudio() then "Profile1_Studio" else "Profile1"
local LOCK_SECONDS = 150 -- a lock older than this belongs to a crashed server (autosave refreshes it every minute)
local ATTEMPTS = 4

export type Data = {
	version: number,
	run: any, -- RunState.Saved?
	gems: number,
	gemLevels: { [string]: number },
	counters: { [string]: number },
	finds: { [string]: boolean }, -- ids of Config/Finds the player has found
	quest: number, -- index in Story.quests; #quests + 1 = finished
	questId: string, -- of the same quest (Progress.keepQuest)
	designs: number, -- in the collection, at the last visit
	questBase: number, -- counter value when the quest started
	prestige: number,
	missionDay: number,
	missions: { { base: number, claimed: boolean } },
	introSeen: boolean,
	best: number, -- seconds of the fastest carpet with 3 stars, 0 = none yet
	receipts: { [string]: boolean },
	starter: boolean, -- has bought the starter pack
	neon: number, -- bought neon carpets that are still to come
	boostUntil: number, -- os.time() until which a bought money boost runs
	seenAt: number, -- os.time() of the last save, 0 = never
}
type Profile = { data: Data, saving: boolean, lost: boolean, stored: boolean }

local PlayerData = {}
PlayerData.retryDelay = 1
PlayerData.serverId = if game.JobId ~= "" then game.JobId else HttpService:GenerateGUID(false)

local store: any = nil
local profiles: { [number]: Profile } = {}
local visits: { [number]: number } = {} -- counts the loads per player: only the newest one may open the profile

function PlayerData.template(): Data
	return {
		version = 1, run = nil, gems = 0, gemLevels = {}, counters = {}, finds = {}, designs = 0, quest = 1, questId = "", questBase = 0, prestige = 0,
		missionDay = 0, missions = {}, introSeen = false, best = 0, receipts = {}, starter = false, neon = 0, boostUntil = 0, seenAt = 0,
	}
end

-- fills in everything a stored profile is missing; stored values of the wrong type fall back to the template
function PlayerData.repair(stored: any): Data
	local data: any = PlayerData.template()
	if type(stored) ~= "table" then return data end
	for key, default in data do
		local value = stored[key]
		if type(value) == type(default) and value == value then data[key] = value end
	end
	data.run = if type(stored.run) == "table" then stored.run else nil
	return data
end

local function getStore(): any
	if store == nil then store = DataStoreService:GetDataStore(STORE_NAME) end
	return store
end

local function key(userId: number): string
	return `User_{userId}`
end

local function studioWithoutAccess(err: any): boolean
	local text = tostring(err)
	return text:find("Studio access to API", 1, true) ~= nil or text:find("from studio if API access", 1, true) ~= nil
		or text:find("StudioAccessToApisNotAllowed", 1, true) ~= nil
		or text:find("publish this place", 1, true) ~= nil
end

-- Loads and locks the profile. Yields. Returns the data and whether it will be stored; nil when loading failed
-- (the caller must then not let the player play, or a later save would replace the real progress).
function PlayerData.load(userId: number): (Data?, boolean)
	if userId <= 0 then -- local test clients
		local data = PlayerData.template()
		profiles[userId] = { data = data, saving = false, lost = false, stored = false }
		return data, false
	end
	-- the same player left this server a moment ago: his last save has to be through first
	while profiles[userId] and profiles[userId].saving do task.wait(0.05) end
	local visit = (visits[userId] or 0) + 1
	visits[userId] = visit
	local delay = PlayerData.retryDelay
	local failures, waits = 0, 0
	while true do
		local locked = false
		local ok, result = pcall(function()
			return getStore():UpdateAsync(key(userId), function(old: any)
				local lock = if type(old) == "table" then old.lock else nil
				-- after enough waiting the other server is taken for dead and the lock is taken over
				if type(lock) == "table" and lock.server ~= PlayerData.serverId and os.time() - (tonumber(lock.time) or 0) < LOCK_SECONDS and waits < 8 then
					locked = true
					return nil
				end
				locked = false
				return { lock = { server = PlayerData.serverId, time = os.time() }, data = if type(old) == "table" then old.data else nil }, { userId }
			end)
		end)
		if visits[userId] ~= visit then return nil, false end -- the player left and came back while this load was waiting
		if ok and not locked then
			local data = PlayerData.repair(result and result.data)
			profiles[userId] = { data = data, saving = false, lost = false, stored = true }
			return data, true
		elseif ok then
			waits += 1
			task.wait(PlayerData.retryDelay * 5)
		else
			if RunService:IsStudio() and studioWithoutAccess(result) then
				warn("[PlayerData] Studio has no DataStore access: progress of this test is NOT saved")
				local data = PlayerData.template()
				profiles[userId] = { data = data, saving = false, lost = false, stored = false }
				return data, false
			end
			failures += 1
			if failures >= ATTEMPTS then
				warn(`[PlayerData] loading {userId} failed: {result}`)
				return nil, false
			end
			task.wait(delay)
			delay *= 2
		end
	end
end

-- Writes the profile. release = true also gives the lock back (player leaves). Yields. Returns true when stored.
function PlayerData.save(userId: number, release: boolean?): boolean
	local profile = profiles[userId]
	if not profile or not profile.stored or profile.lost then return false end
	while profile.saving do task.wait(0.05) end
	if profiles[userId] ~= profile then return false end -- released while waiting
	profile.saving = true
	local delay = PlayerData.retryDelay
	local done = false
	for attempt = 1, ATTEMPTS do
		local ok, err = pcall(function()
			getStore():UpdateAsync(key(userId), function(old: any)
				local lock = if type(old) == "table" then old.lock else nil
				if type(lock) == "table" and lock.server ~= PlayerData.serverId then
					profile.lost = true -- another server owns the profile now: never overwrite it
					return nil
				end
				return {
					lock = if release then nil else { server = PlayerData.serverId, time = os.time() },
					data = profile.data,
				}, { userId }
			end)
		end)
		if ok then
			done = not profile.lost
			break
		end
		if attempt == ATTEMPTS then
			warn(`[PlayerData] saving {userId} failed: {err}`)
		else
			task.wait(delay)
			delay *= 2
		end
	end
	profile.saving = false
	if release and profiles[userId] == profile then profiles[userId] = nil end
	return done
end

function PlayerData.isLost(userId: number): boolean
	local profile = profiles[userId]
	return profile ~= nil and profile.lost
end

function PlayerData._setStore(fake: any)
	store = fake
	table.clear(profiles)
end

return PlayerData
