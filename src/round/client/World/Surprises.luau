--!strict
-- Surprises: express orders, coins at the counter and the reward for every 100,000 carpets. The server decides and pays;
-- this shows it. Numbers: Config/Extras.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local Extras = require(Shared.Config.Extras)
local Format = require(Shared.Format)
local Net = require(Shared.Net)
local Hud = require(script.Parent.Parent.Hud.Hud)
local Juice = require(script.Parent.Parent.Hud.Juice)
local Ui = require(script.Parent.Parent.Hud.Ui)
local Sfx = require(script.Parent.Parent.Wipe.Sfx)

local Surprises = {}
type Banner = (text: string, below: string, seconds: number, color: string?, iconName: string?) -> ()

local player = Players.LocalPlayer

function Surprises.start(banner: Banner)
	---------------------------------------------------------------------------------------------- express orders

	player:GetAttributeChangedSignal("CarpetExpress"):Connect(function()
		if not player:GetAttribute("CarpetExpress") then return end
		task.wait(if player:GetAttribute("CarpetRarity") then 3 else 0) -- one banner after the other
		if not player:GetAttribute("CarpetExpress") then return end
		banner("EILAUFTRAG!", `Schnell sauber machen: {Extras.express.mult}x so viel Geld`, 2.4, "pink", "wait")
		Sfx.play("timeStart", 0.6, 1.1)
	end)
	Net.get("Express").OnClientEvent:Connect(function(inTime: boolean)
		Hud.praise(if inTime then "PÜNKTLICH! 2x GELD" else "ZU SPÄT", if inTime then Ui.accent else Ui.soft)
		if inTime then Sfx.play("tada", 0.5, 1.1) end
	end)
	player:GetAttributeChangedSignal("ExpressEndsAt"):Connect(function()
		local ends = player:GetAttribute("ExpressEndsAt")
		if type(ends) ~= "number" then return end
		for left = 5, 0, -1 do
			task.wait(ends - left - workspace:GetServerTimeNow())
			if player:GetAttribute("ExpressEndsAt") ~= ends then return end
			Sfx.play(if left > 0 then "timeTick" else "timeUp", 0.55, if left > 0 then 1.2 else 1)
		end
	end)

	---------------------------------------------------------------------------------------------- the counter

	-- the till overflows
	local coins: { ParticleEmitter } = {}
	Net.get("Reward").OnClientEvent:Connect(function()
		if #coins == 0 then
			local stand = workspace:FindFirstChild("PayoutStandInteraction")
			local sell = stand and stand:FindFirstChild("Sell")
			if not sell then return end
			local spot = Instance.new("Attachment")
			spot.Parent = sell
			for _, texture in { Juice.particles.coin, Juice.particles.money } do
				local p = Instance.new("ParticleEmitter")
				p.Texture, p.Rate = texture, 0
				p.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(0.15, 1.1), NumberSequenceKeypoint.new(0.8, 1), NumberSequenceKeypoint.new(1, 0) })
				p.Lifetime, p.Speed, p.SpreadAngle = NumberRange.new(0.9, 1.5), NumberRange.new(14, 24), Vector2.new(38, 38)
				p.Acceleration, p.Rotation, p.RotSpeed = Vector3.new(0, -38, 0), NumberRange.new(-60, 60), NumberRange.new(-260, 260)
				p.LightInfluence = 0
				p.Parent = spot
				table.insert(coins, p)
			end
		end
		for _, p in coins do p:Emit(9) end
	end)
	---------------------------------------------------------------------------------------------- every 100,000 carpets

	Net.get("Milestone").OnClientEvent:Connect(function(carpets: number, money: number, gems: number)
		banner(`{Format.count(carpets)} TEPPICHE!`, `+${Format.money(money)}   +{gems} Diamanten`, 3, "orange", "mountain")
		Sfx.play("cheer", 0.3, 1)
	end)
end

return Surprises
