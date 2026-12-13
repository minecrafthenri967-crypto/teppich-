--!strict
-- Smoke test: proves the runner and Rojo sync work.
return function(t: any)
	-- The runner executes a trivial passing case.
	t.test("runner works", function()
		t.expect.equal(1 + 1, 2)
	end)
end
