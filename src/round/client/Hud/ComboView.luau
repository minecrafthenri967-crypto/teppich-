--!strict
-- ComboView: a ring around the aim point that fills while the player keeps cleaning, and the level next to it.
local Extras = require(game:GetService("ReplicatedStorage").Shared.Config.Extras)
local Juice = require(script.Parent.Juice)
local Ui = require(script.Parent.Ui)

local ComboView = {}
local TICKS, RADIUS = 28, 58

-- returns show(level, fill 0..1); level nil hides it
function ComboView.new(gui: ScreenGui): (number?, number) -> ()
	local root = Ui.frame(gui, UDim2.fromScale(0.5, 0.5), UDim2.new())
	root.Name = "Combo"
	root.Visible = false
	local scale = Instance.new("UIScale")
	scale.Parent = root
	local function fit() scale.Scale = math.clamp(math.min(gui.AbsoluteSize.X / 1100, gui.AbsoluteSize.Y / 860), 0.5, 1.5) end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	local ticks: { Frame } = {}
	for i = 1, TICKS do
		local angle = (i - 0.5) / TICKS * 2 * math.pi
		local tick = Ui.frame(root, UDim2.fromOffset(math.sin(angle) * RADIUS, -math.cos(angle) * RADIUS), UDim2.fromOffset(2 * math.pi * RADIUS / TICKS + 1, 8))
		tick.AnchorPoint, tick.Rotation = Vector2.new(0.5, 0.5), math.deg(angle)
		ticks[i] = tick
	end
	local level = Ui.text(root, "", UDim2.fromOffset(74, -44), UDim2.fromOffset(110, 58), 52, Ui.accent, Enum.TextXAlignment.Left)
	local bonus = Ui.text(root, "", UDim2.fromOffset(76, 12), UDim2.fromOffset(190, 24), 19, Ui.words, Enum.TextXAlignment.Left)
	local last = 0
	return function(now, fill)
		root.Visible = now ~= nil
		if not now then return end
		local lit = math.floor(fill * TICKS + 0.5)
		for i, tick in ticks do
			local on = i <= lit
			tick.BackgroundTransparency = if on then 0.05 else 0.62
			tick.BackgroundColor3 = if on then Ui.accent else Ui.ink
		end
		if now == last then return end
		level.Visible, bonus.Visible = now > 1, now > 1
		level.Text = `x{now}`
		bonus.Text = `+{math.round((Extras.comboMult(now) - 1) * 100)} % Tempo, Geld`
		if now > last and last > 0 then Juice.bump(level, 1.45) end
		last = now
	end
end

return ComboView
