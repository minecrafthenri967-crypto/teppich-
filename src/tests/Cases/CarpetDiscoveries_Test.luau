--!strict
-- CarpetDiscoveries: union saves, load race, no notify on load, failures never overwrite. Uses a fake store and fake players.
local ServerScriptService = game:GetService("ServerScriptService")

return function(t: any)
	local isolatedModule = ServerScriptService.Round.CarpetDiscoveries:Clone()
	local CD = require(isolatedModule) :: any
	isolatedModule:Destroy()
	CD.retryDelay = 0

	local nextId = 1000
	local function fakePlayer(): any
		nextId += 1
		local folder = Instance.new("Folder")
		return setmetatable({ UserId = nextId, folder = folder }, {
			__index = {
				SetAttribute = function(self, k, v)
					self.folder:SetAttribute(k, v)
				end,
				GetAttribute = function(self, k)
					return self.folder:GetAttribute(k)
				end,
			},
		})
	end

	-- data: key -> value; gate: when set, GetAsync yields until gate.open
	local function fakeStore(data: { [string]: any }, opts: any?)
		local o = opts or {}
		return {
			GetAsync = function(_, key)
				while o.gate and not o.gate.open do
					task.wait()
				end
				if o.failGet then
					error("502: busy")
				end
				return data[key]
			end,
			UpdateAsync = function(_, key, fn)
				if o.failUpdate then
					error("502: busy")
				end
				local value = fn(data[key])
				if value ~= nil then
					data[key] = value
				end
				return value
			end,
		}
	end

	t.test("load publishes stored carpets without notifying; a new sale notifies and saves a union", function()
		local p = fakePlayer()
		local data = { [tostring(p.UserId)] = { "02_schachbrett", "zz_retired" } }
		CD._setStore(fakeStore(data))
		CD.load(p)
		t.expect.equal(p:GetAttribute("CarpetDiscovered"), "02_schachbrett")
		t.expect.equal(p:GetAttribute("CarpetLastDiscovery"), nil)

		t.expect.truthy(CD.discover(p, "01_flammen"))
		t.expect.falsy(CD.discover(p, "01_flammen")) -- not new twice
		t.expect.falsy(CD.discover(p, "99_fake")) -- not in the catalog
		t.expect.equal(p:GetAttribute("CarpetDiscovered"), "01_flammen,02_schachbrett")
		t.expect.equal(p:GetAttribute("CarpetLastDiscovery"), "01_flammen")

		-- another server adds an entry meanwhile; our save must keep it
		table.insert(data[tostring(p.UserId)], "40_burger")
		CD.discover(p, "03_orientteppich")
		CD.release(p)
		local saved = table.concat(data[tostring(p.UserId)], ",")
		t.expect.truthy(saved:find("zz_retired", 1, true))
		t.expect.truthy(saved:find("40_burger", 1, true))
		t.expect.truthy(saved:find("01_flammen", 1, true))
		t.expect.truthy(saved:find("03_orientteppich", 1, true))
	end)

	t.test("a sale during the load only notifies if the store did not already have it", function()
		local p = fakePlayer()
		local gate = { open = false }
		CD._setStore(fakeStore({ [tostring(p.UserId)] = { "05_creme_lauefer" } }, { gate = gate }))
		task.spawn(CD.load, p)
		CD.discover(p, "05_creme_lauefer")
		t.expect.equal(p:GetAttribute("CarpetLastDiscovery"), nil)
		gate.open = true
		task.wait(0.1)
		t.expect.equal(p:GetAttribute("CarpetLastDiscovery"), nil)
		t.expect.equal(p:GetAttribute("CarpetDiscovered"), "05_creme_lauefer")

		local q = fakePlayer()
		local gate2 = { open = false }
		CD._setStore(fakeStore({}, { gate = gate2 }))
		task.spawn(CD.load, q)
		CD.discover(q, "06_goldstern")
		gate2.open = true
		task.wait(0.1)
		t.expect.equal(q:GetAttribute("CarpetLastDiscovery"), "06_goldstern")
		CD.release(p)
		CD.release(q)
	end)

	t.test("a failed load or save never deletes stored carpets", function()
		local p = fakePlayer()
		local key = tostring(p.UserId)
		local data = { [key] = { "10_pizza" } }
		local opts = { failGet = true, failUpdate = true }
		CD._setStore(fakeStore(data, opts))
		CD.load(p)
		t.expect.equal(p:GetAttribute("CarpetDiscovered"), "")
		CD.discover(p, "11_jackpot")
		task.wait(0.1)
		t.expect.equal(#data[key], 1) -- save failed, nothing touched
		opts.failUpdate = false
		CD.release(p) -- retried on release, as a union
		t.expect.deepEqual(data[key], { "10_pizza", "11_jackpot" })
	end)

	t.test("unknown stored formats are left alone", function()
		local p = fakePlayer()
		local key = tostring(p.UserId)
		local data: { [string]: any } = { [key] = "corrupt" }
		CD._setStore(fakeStore(data))
		CD.load(p)
		CD.discover(p, "12_zickzack")
		CD.release(p)
		t.expect.equal(data[key], "corrupt")
	end)
end
