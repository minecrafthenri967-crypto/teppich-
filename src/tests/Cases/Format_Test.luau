--!strict
-- Format: German number display for the HUD (Review Focus 5: no "e+10").
local ReplicatedStorage = game:GetService("ReplicatedStorage")

return function(t: any)
	local Format = require(ReplicatedStorage.Shared.Format) :: any

	t.test("count groups thousands with dots", function()
		t.expect.equal(Format.count(0), "0")
		t.expect.equal(Format.count(1_000_000), "1.000.000")
	end)

	t.test("money below one million is floored and grouped", function()
		t.expect.equal(Format.money(999), "999")
		t.expect.equal(Format.money(1234), "1.234")
		t.expect.equal(Format.money(12.7), "12")
	end)

	t.test("money from one million uses short German units", function()
		t.expect.equal(Format.money(1_234_567), "1,23 Mio.")
		t.expect.equal(Format.money(12_345_678_901), "12,3 Mrd.")
		t.expect.equal(Format.money(898_820_000), "899 Mio.")
		t.expect.equal(Format.money(2.5e12), "2,50 Bio.")
	end)

	t.test("percent has three, two or no decimals and never says 100 too early", function()
		t.expect.equal(Format.percent(0), "0,000 %")
		t.expect.equal(Format.percent(10 / 1_000_000), "0,001 %")
		t.expect.equal(Format.percent(0.00042), "0,042 %")
		t.expect.equal(Format.percent(0.0317), "3,17 %")
		t.expect.equal(Format.percent(0.46999), "46 %")
		t.expect.equal(Format.percent(0.999999), "99 %")
		t.expect.equal(Format.percent(1), "100 %")
	end)

	t.test("time shows minutes, seconds and tenths", function()
		t.expect.equal(Format.time(83.46), "1:23,5")
		t.expect.equal(Format.time(59.97), "1:00,0")
	end)

	t.test("rounding up to 1000 moves to the next unit", function()
		t.expect.equal(Format.money(999_999_999), "1,00 Mrd.")
	end)
end
