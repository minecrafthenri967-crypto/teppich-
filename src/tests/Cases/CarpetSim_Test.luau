--!strict
-- CarpetSim: material simulation (dirt, hardness, wetness, foam, grime). Spec 10f, "Ausmal-Verbot".
local ReplicatedStorage = game:GetService("ReplicatedStorage")

return function(t: any)
	local Shared = ReplicatedStorage.Shared
	local CarpetSim = require(Shared.CarpetSim) :: any
	local CarpetShape = require(Shared.CarpetShape) :: any
	local Global = require(Shared.Config.Global) :: any
	local W, H, SEED = Global.carpet.simW, Global.carpet.simH, 7
	local DT = 1 / 60
	local CENTER = (H // 2) * W + W // 2 -- index of the cell at u = v = 0.5

	local function new()
		return CarpetSim.new(W, H, SEED)
	end

	local function softAll(sim: any)
		for i = 0, W * H - 1 do
			sim:setHardness(i, 0)
		end
	end

	-- snapshot of every field of every cell
	local function snapshot(sim: any): { number }
		local out = {}
		for i = 0, W * H - 1 do
			local d, h, w, f, g = sim:cell(i)
			table.insert(out, d + h * 7 + w * 13 + f * 17 + g * 19)
		end
		return out
	end

	-- drives fn(u, v) along horizontal lanes `step` cells apart at `speed` cells per second
	local function lanes(step: number, speed: number, fn: (number, number) -> ())
		local frames = math.ceil((W + 2 * step) / speed / DT)
		local y = step / 2
		while y < H + step / 2 do
			for f = 0, frames do
				fn((-step + f * speed * DT) / W, y / H)
			end
			y += step
		end
	end

	t.test("shape is deterministic, has an inside and a margin outside", function()
		t.expect.truthy(CarpetShape.inside(0.5, 0.5, SEED))
		t.expect.falsy(CarpetShape.inside(0.002, 0.002, SEED))
		local differs = false
		for k = 0, 200 do
			local a = k / 200
			t.expect.equal(CarpetShape.inside(a, 0.03, SEED), CarpetShape.inside(a, 0.03, SEED))
			if CarpetShape.inside(a, 0.03, SEED) ~= CarpetShape.inside(a, 0.03, SEED + 1) then
				differs = true
			end
		end
		t.expect.truthy(differs) -- the wobble depends on the seed
	end)

	t.test("new sim: dirt 1 inside, hardness 0..0.9 with some crusts", function()
		local sim = new()
		local crust = 0
		for i = 0, W * H - 1 do
			local d, h, w, f, g = sim:cell(i)
			if sim:isInside(i) then
				t.expect.near(d, 1)
			end
			t.expect.truthy(h >= 0 and h <= 0.9 + 1e-6)
			t.expect.truthy(not (h > 0.2 + 1e-6 and h < 0.6 - 1e-6))
			if h >= 0.6 then
				crust += 1
			end
			t.expect.equal(w + f + g, 0)
		end
		t.expect.truthy(crust > 0 and crust < W * H * 0.25)
	end)

	t.test("a single hose frame never cleans a cell", function()
		local sim = new()
		softAll(sim)
		sim:hose(0.5, 0.5, DT)
		local d, _, w = sim:cell(CENTER)
		t.expect.truthy(d > 0.99)
		t.expect.truthy(w > 0)
		for _ = 1, 600 do
			sim:hose(0.5, 0.5, DT)
		end
		t.expect.truthy((sim:cell(CENTER)) >= 0.7 - 1e-6) -- rinsing never goes below 0.7
	end)

	t.test("dry brushing barely removes dirt", function()
		local sim = new()
		softAll(sim)
		for _ = 1, 60 do
			sim:brush(0.5, 0.5, 8, DT)
		end
		t.expect.truthy(1 - (sim:cell(CENTER)) < 0.05)
	end)

	t.test("wet + foam brushing removes dirt over time, hard spots slower", function()
		local function loss(hard: number): number
			local sim = new()
			for i = 0, W * H - 1 do
				sim:setHardness(i, hard)
			end
			for _ = 1, 60 do
				sim:hose(0.5, 0.5, DT)
				sim:shampoo(0.5, 0.5, DT)
			end
			local before = sim:cell(CENTER)
			for _ = 1, 15 do -- 0.25 s: soft dirt is not used up yet, so this compares rates
				sim:brush(0.5, 0.5, 8, DT)
			end
			return before - (sim:cell(CENTER))
		end
		local soft, hard = loss(0), loss(0.9)
		t.expect.truthy(soft > 0.1)
		t.expect.truthy(soft >= 3 * hard)
		-- one frame never takes a cell from dirty to clean
		t.expect.truthy(Global.brush.power * DT < 1 - Global.levels.clean)
	end)

	t.test("brushing moves dirt into grime and keeps total", function()
		local sim = new()
		for _ = 1, 60 do
			sim:hose(0.5, 0.5, DT)
			sim:shampoo(0.5, 0.5, DT)
		end
		local before = {}
		for i = 0, W * H - 1 do
			local d, _, _, _, g = sim:cell(i)
			before[i] = d + g
		end
		for k = 1, 90 do
			sim:brush(0.45 + k * 0.001, 0.5, 10, DT)
		end
		for i = 0, W * H - 1 do
			local d, _, _, _, g = sim:cell(i)
			t.expect.near(d + g, before[i], 1e-6)
		end
		local _, _, _, _, g = sim:cell(CENTER)
		t.expect.truthy(g > 0)
	end)

	t.test("squeegee collects foam and returns its volume", function()
		local sim = new()
		for _ = 1, 30 do
			sim:shampoo(0.3, 0.5, DT)
			sim:shampoo(0.5, 0.5, DT)
		end
		local inPath, total = 0, 0
		local hw = Global.squeegee.halfWidth
		for i = 0, W * H - 1 do
			local _, _, _, f = sim:cell(i)
			total += f
			local x, y = i % W + 0.5, i // W + 0.5
			local cx, cy = math.clamp(x, 0.2 * W, 0.6 * W), 0.5 * H
			if (x - cx) ^ 2 + (y - cy) ^ 2 <= hw * hw then
				inPath += f
			end
		end
		t.expect.truthy(inPath > 1)
		local volume = sim:squeegee(0.2, 0.5, 0.6, 0.5)
		t.expect.near(volume, inPath, 1e-3)
		local left = 0
		for i = 0, W * H - 1 do
			local _, _, _, f = sim:cell(i)
			left += f
		end
		t.expect.near(left, total - inPath, 1e-3)
		local _, _, _, f, g = sim:cell(CENTER)
		t.expect.equal(f + g, 0)
	end)

	t.test("dropFoam puts the volume back and cells are not clean", function()
		local sim = new()
		softAll(sim)
		for i = 0, W * H - 1 do -- a carpet that is clean except for the dropped pile
			buffer.writef32(sim.dirt, (i) * 4, 0)
		end
		t.expect.truthy(sim:share("clean") > 0.999)
		sim:dropFoam(0.5, 0.5, 40, 10)
		local foam, grime = 0, 0
		for i = 0, W * H - 1 do
			local _, _, _, f, g = sim:cell(i)
			foam += f
			grime += g
		end
		t.expect.near(foam, 40, 1e-3)
		t.expect.near(grime, 10, 1e-3)
		local _, _, _, f = sim:cell(CENTER)
		t.expect.truthy(f > 0)
		t.expect.truthy(sim:share("clean") < 0.999)
		-- picking the pile up again returns it
		local volume, picked = sim:squeegee(0.3, 0.5, 0.7, 0.5)
		t.expect.truthy(volume > 0 and picked > 0)
	end)

	t.test("share counts only cells inside the shape", function()
		local sim = new()
		local outside = -1
		for i = 0, W * H - 1 do
			if not sim:isInside(i) then
				outside = i
				break
			end
		end
		t.expect.truthy(outside >= 0)
		t.expect.equal(sim:share("clean"), 0)
		buffer.writef32(sim.dirt, (outside) * 4, 0)
		buffer.writef32(sim.wet, (outside) * 4, 1)
		t.expect.equal(sim:share("clean"), 0)
		t.expect.equal(sim:share("wet"), 0)
		for i = 0, W * H - 1 do
			if sim:isInside(i) then
				buffer.writef32(sim.wet, (i) * 4, 1)
			end
		end
		t.expect.near(sim:share("wet"), 1)
	end)

	t.test("full sequence reaches 3 stars", function()
		local sim = new()
		local speed = 32 -- cells per second (3 studs per second) for hose, shampoo and squeegee
		local function work(cellsPerSecond: number, fn: (number, number) -> ())
			lanes(6, cellsPerSecond, function(u, v)
				fn(u, v)
				sim:tick(DT)
			end)
		end
		work(speed, function(u, v) sim:hose(u, v, DT) end)
		t.expect.truthy(sim:share("wet") >= 0.85)
		work(speed, function(u, v) sim:shampoo(u, v, DT) end)
		t.expect.truthy(sim:share("foam") >= 0.85)
		for _ = 1, 2 do
			work(16, function(u, v) sim:brush(u, v, 8, DT) end) -- a floor machine moves slower (1.5 studs per second)
		end
		t.expect.truthy(sim:share("scrubbed") >= 0.8)
		local lastU, lastV = nil :: number?, nil :: number?
		lanes(12, speed, function(u, v)
			if lastU and lastV and lastV == v then
				sim:squeegee(lastU, lastV, u, v)
			end
			lastU, lastV = u, v
		end)
		t.expect.truthy(sim:share("clean") >= 0.99)
	end)

	t.test("tick spreads wetness but never above the source", function()
		local sim = new()
		softAll(sim)
		buffer.writef32(sim.wet, (CENTER) * 4, 1)
		sim:hose(0.5, 0.5, DT) -- marks the centre as the last changed rect
		for _ = 1, 120 do
			sim:tick(DT)
		end
		local _, _, centre = sim:cell(CENTER)
		local _, _, right = sim:cell(CENTER + 1)
		t.expect.truthy(right > 0)
		t.expect.truthy(right <= centre)
		for i = 0, W * H - 1 do
			local _, _, w = sim:cell(i)
			t.expect.truthy(w <= 1 + 1e-6)
		end
	end)

	t.test("dirty rect covers every changed cell", function()
		local sim = new()
		sim:takeDirtyRect()
		t.expect.equal(sim:takeDirtyRect(), nil)
		local before = snapshot(sim)
		sim:hose(0.3, 0.4, DT)
		sim:shampoo(0.7, 0.6, DT)
		sim:brush(0.5, 0.5, 6, DT)
		sim:squeegee(0.1, 0.9, 0.2, 0.95)
		sim:dropFoam(0.8, 0.2, 5)
		sim:tick(DT)
		local x0, y0, x1, y1 = sim:takeDirtyRect()
		t.expect.truthy(x0 ~= nil)
		local after = snapshot(sim)
		for i = 0, W * H - 1 do
			if before[i + 1] ~= after[i + 1] then
				local x, y = i % W, i // W
				t.expect.truthy(x >= x0 and x <= x1 and y >= y0 and y <= y1)
			end
		end
		t.expect.equal(sim:takeDirtyRect(), nil)
	end)

	t.test("missedSpots finds the dirtiest blocks inside the shape", function()
		local sim = new()
		for i = 0, W * H - 1 do
			buffer.writef32(sim.dirt, (i) * 4, 0)
		end
		for y = 40, 55 do
			for x = 60, 75 do
				buffer.writef32(sim.dirt, (y * W + x) * 4, 1)
			end
		end
		local spots = sim:missedSpots(16, 3, 16)
		t.expect.truthy(#spots >= 1)
		t.expect.truthy(math.abs(spots[1].X - 68 / W) < 0.1 and math.abs(spots[1].Y - 48 / H) < 0.15)
	end)
end
