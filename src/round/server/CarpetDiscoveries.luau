--!strict
-- CarpetDiscoveries: which catalog carpets a player has sold at least once, saved across sessions.
-- Player attributes: CarpetDiscovered = catalog names in catalog order, comma-separated;
-- CarpetLastDiscovery = the name a NEW sale just unlocked (never set by loading).
-- Saving only ever unions into the stored list (UpdateAsync), so a failed load or two servers at once never lose entries.
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Catalog = require(ReplicatedStorage.Shared.Config.CarpetCatalog)

-- Studio play writes to its own store so testing never touches live player data.
local STORE_NAME = if RunService:IsStudio() then "CarpetDisc1_Studio" else "CarpetDisc1"
local ATTEMPTS = 3
local SHUTDOWN_TIMEOUT = 25

type State = {
	set: { [string]: boolean },
	early: { string }, -- discovered before the load finished; notify decided once we know what was stored
	loaded: boolean, failed: boolean,
	dirty: boolean,
	saving: boolean,
}

local CarpetDiscoveries = {}
CarpetDiscoveries.retryDelay = 1 -- seconds, doubled per attempt; tests set 0

local known: { [string]: boolean } = {}
for _, entry in Catalog do
	known[entry.name] = true
end

local store: any = nil
local available = true -- false once DataStores turn out to be off (Studio without API access)
local states: { [Player]: State } = {}

local function getStore(): any
	if store == nil then
		local ok, result = pcall(DataStoreService.GetDataStore, DataStoreService, STORE_NAME)
		if not ok then
			error(result)
		end
		store = result
	end
	return store
end

local function disable(err: string)
	if available then
		available = false
		warn("[CarpetDiscoveries] DataStore unavailable, discoveries this session are NOT saved: " .. err)
	end
end

-- Runs fn with bounded retries. Returns ok, result. Stops at once when DataStores are off for this place.
local function retry(fn: () -> any): (boolean, any)
	local delay = CarpetDiscoveries.retryDelay
	local err: any
	for attempt = 1, ATTEMPTS do
		if not available then
			return false, nil
		end
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		err = result
		local text = tostring(result)
		-- Studio without API access fails as "502: ... Studio access to APIs is not allowed."; retrying cannot help
		if text:find("Studio access to APIs", 1, true) or text:find("StudioAccessToApisNotAllowed", 1, true) then
			disable(text)
			return false, nil
		end
		if attempt < ATTEMPTS then
			task.wait(delay)
			delay *= 2
		end
	end
	warn("[CarpetDiscoveries] gave up after " .. ATTEMPTS .. " attempts: " .. tostring(err))
	return false, nil
end

local function publish(player: Player, s: State)
	local names = {}
	for _, entry in Catalog do
		if s.set[entry.name] then
			table.insert(names, entry.name)
		end
	end
	player:SetAttribute("CarpetDiscovered", table.concat(names, ","))
end

local function persists(player: Player): boolean
	return player.UserId > 0 -- local test clients have negative ids
end

-- Writes the session set into the store as a union. Serialised per player; a failed save stays dirty for the next flush.
local function flush(player: Player, s: State)
	while s.saving do
		task.wait(0.1)
	end
	if not s.dirty or not available or not persists(player) then
		return
	end
	s.saving = true
	s.dirty = false
	local mine = table.clone(s.set)
	local userId = player.UserId
	local ok = retry(function()
		return getStore():UpdateAsync(tostring(userId), function(old: any)
			if old ~= nil and type(old) ~= "table" then
				return nil -- unknown format: cancel rather than overwrite
			end
			local merged = table.clone(old or {})
			local have = {}
			for _, name in merged do
				have[name] = true
			end
			local added = false
			for name in mine do
				if not have[name] then
					table.insert(merged, name)
					added = true
				end
			end
			if not added then
				return nil -- nothing new: cancel the write
			end
			return merged, { userId }
		end)
	end)
	if not ok then
		s.dirty = true
	end
	s.saving = false
end

-- Loads the stored discoveries. Yields; call it in task.spawn. Calling twice is a no-op.
function CarpetDiscoveries.load(player: Player)
	if states[player] then
		return
	end
	local s: State = { set = {}, early = {}, loaded = false, failed = false, dirty = false, saving = false }
	states[player] = s
	publish(player, s)

	local stored: any = nil
	if persists(player) then
		local userId = player.UserId
		local ok, result = retry(function()
			return getStore():GetAsync(tostring(userId))
		end)
		if ok then stored = result else s.failed = available end -- not known is not the same as "owns nothing"
	end
	if states[player] ~= s then
		return -- released while loading
	end

	local had = {}
	if type(stored) == "table" then
		for _, name in stored do
			if type(name) == "string" and known[name] then
				had[name] = true
				s.set[name] = true
			end
		end
	end
	s.loaded = true
	publish(player, s)
	-- a sale that happened during the load only counts as new if the store did not already have it
	local last: string? = nil
	for _, name in s.early do
		if not had[name] then
			last = name
		end
	end
	s.early = {}
	if last then
		player:SetAttribute("CarpetLastDiscovery", last)
	end
	if s.dirty then
		task.spawn(flush, player, s)
	end
end

-- Records a sale of catalog carpet `name`. Server-only; returns true when this is the player's first time.
function CarpetDiscoveries.discover(player: Player, name: string): boolean
	local s = states[player]
	if not s or type(name) ~= "string" or not known[name] or s.set[name] then
		return false
	end
	s.set[name] = true
	s.dirty = true
	publish(player, s)
	if s.loaded then
		player:SetAttribute("CarpetLastDiscovery", name)
		task.spawn(flush, player, s) -- discoveries are rare (40 max), so save each one right away
	else
		table.insert(s.early, name) -- saved once the load ends, else the load could read it back as "already had"
	end
	return not s.failed -- no reward twice when the store could not be read
end

-- Final save, then forget the player. Yields; call on PlayerRemoving.
function CarpetDiscoveries.release(player: Player)
	local s = states[player]
	if not s then
		return
	end
	flush(player, s)
	if states[player] == s then
		states[player] = nil
	end
end

game:BindToClose(function()
	local pending = 0
	for player, s in states do
		pending += 1
		task.spawn(function()
			flush(player, s)
			pending -= 1
		end)
	end
	local deadline = os.clock() + SHUTDOWN_TIMEOUT
	while pending > 0 and os.clock() < deadline do
		task.wait(0.1)
	end
end)

-- Test hook: swap in a fake store and reset the availability flag.
function CarpetDiscoveries._setStore(fake: any)
	store = fake
	available = true
end

return CarpetDiscoveries
