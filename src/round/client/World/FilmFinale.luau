--!strict
-- FilmFinale: the pile is gone. Grandpa finds the wedding carpet, Grandma has known it all along, and the two dance on
-- it (World/Dance) until the player starts a new pile. Words and lengths: Config/Film.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config.Film)
local Juice = require(script.Parent.Parent.Hud.Juice)
local Sfx = require(script.Parent.Parent.Wipe.Sfx)
local Dance = require(script.Parent.Dance)
local Film = require(script.Parent.Film)
local Puppet = require(script.Parent.Puppet)

local V, C, R = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad
local smooth = Film.smooth

local STAGE = V(196, 1.5, -112) -- middle of the carpet on the golden stage; lamps stand around it, 11.6 studs away
local JOY = { RightShoulder = R(rad(168), 0, rad(18)), LeftShoulder = R(rad(168), 0, rad(-18)), Neck = R(rad(10), 0, 0) }
local SORRY = { RightShoulder = R(rad(120), 0, rad(40)), RightElbow = R(rad(60), 0, 0), LeftShoulder = R(rad(120), 0, rad(-40)), LeftElbow = R(rad(60), 0, 0), Neck = R(rad(6), 0, rad(9)) }
local HIPS = { RightShoulder = R(rad(-28), 0, rad(38)), RightElbow = R(rad(75), 0, rad(-40)), LeftShoulder = R(rad(-28), 0, rad(-38)), LeftElbow = R(rad(75), 0, rad(40)) }
local ASK = { LeftShoulder = R(rad(88), 0, rad(-4)), RightShoulder = R(rad(-24), 0, rad(16)), RightElbow = R(rad(70), 0, 0), Waist = R(rad(-22), 0, 0) } -- the arm on the far side, so it does not hide his face

local FilmFinale = {}

local FRONT = V(0.1, 0, 1).Unit -- they party towards the hall
local function party(opa: Puppet.Puppet, oma: Puppet.Puppet)
	Sfx.music("story", "musicMain2")
	Dance.startParty(opa, oma, workspace:WaitForChild("StoryStages"):WaitForChild("Stage6"), STAGE, FRONT)
end

-- the new pile is coming: both go back to their places
function FilmFinale.stop(opa: Puppet.Puppet, oma: Puppet.Puppet)
	Dance.stop()
	Sfx.music("story", nil)
	opa:goHome()
	oma:goHome()
end

-- yields until the film is over; the couple goes on dancing
function FilmFinale.play(opa: Puppet.Puppet, oma: Puppet.Puppet)
	local opaAt, omaAt = STAGE + V(-1.9, 0, 2.2), STAGE + V(2, 0, 2.2)
	-- both speak to each other, but turned so far to the camera that their faces can be seen
	local OPA_SIDE, OMA_SIDE = V(0.75, 0, 0.66), V(-0.6, 0, 0.8)
	local shots: { [string]: { start: (Film.Stage) -> (), frame: (Film.Stage, number) -> (CFrame, number) } } = {}

	shots.found = {
		start = function(stage: Film.Stage)
			opa:loop("idle")
			opa:feel("happy")
			opa:pose(JOY, 9)
			opa:stand(CFrame.lookAt(opaAt, opaAt + V(0.1, 0, 1)))
			oma:stand(C(0, -300, 0))
			stage.sound("tada", 0.7)
			Juice.confetti(110)
		end,
		frame = function(_: Film.Stage, t: number): (CFrame, number)
			local s = smooth(t / 4.6)
			opa:stand(CFrame.lookAt(opaAt, opaAt + V(0.1, 0, 1)) + V(0, math.abs(math.sin(t * 5)) * 0.5 * (1 - s), 0))
			return CFrame.lookAt(V(213, 26, -68):Lerp(V(201.6, 6.4, -98.8), s), STAGE + V(-0.8 * s, 1.9 * s, 0)), 56 - 8 * s
		end,
	}
	shots.knew = {
		start = function(stage: Film.Stage)
			opa:pose(SORRY, 9)
			opa:feel("nervous")
			oma:feel("suspicious")
			oma:loop("walk", 1.2)
			stage.sound("uhOh", 0.5)
		end,
		frame = function(_: Film.Stage, t: number): (CFrame, number)
			local s = smooth(t / 1.1)
			local from = omaAt + V(7, 0, 3)
			opa:stand(CFrame.lookAt(opaAt, opaAt + OPA_SIDE))
			if s < 1 then
				oma:stand(CFrame.lookAt(from:Lerp(omaAt, s), omaAt - V(3, 0, 1.2)))
			else
				oma:loop("idle")
				oma:pose(if t < 3 then HIPS else {}, 10)
				oma:stand(CFrame.lookAt(omaAt, omaAt + OMA_SIDE))
			end
			return CFrame.lookAt(V(198.7, 5.7, -101.4 - t * 0.15), V(196.1, 5, -109.8)), 42
		end,
	}
	shots.ask = {
		start = function(stage: Film.Stage)
			opa:pose(ASK, 7)
			opa:feel("happy")
			oma:feel("happy")
			oma:pose({})
			stage.sound("churchBells", 0.4)
		end,
		frame = function(_: Film.Stage, t: number): (CFrame, number)
			opa:stand(CFrame.lookAt(opaAt, opaAt + V(1, 0, 0.3)))
			oma:stand(CFrame.lookAt(omaAt, omaAt + OMA_SIDE))
			return CFrame.lookAt(V(197.6 - t * 0.2, 5.4, -101.8), V(196.1, 4.7, -109.8)), 42
		end,
	}
	shots.dance = {
		start = function()
			opa:feel("happy")
			oma:feel("happy")
			Dance.startWaltz(opa, oma, STAGE)
		end,
		frame = function(_: Film.Stage, t: number): (CFrame, number)
			-- close to the two at first, then around them and up, inside the ring of lamps
			local s = smooth(t / 15)
			local a = 1.1 + t * 0.11
			local reach = 9.4 + 1.4 * s
			return CFrame.lookAt(STAGE + V(math.cos(a) * reach, 4.2 + 2 * s, math.sin(a) * reach), STAGE + V(0, 2.6 - 0.3 * s, 0)), 50
		end,
	}
	shots.party = {
		start = function(stage: Film.Stage)
			party(opa, oma)
			stage.sound("tada", 0.5)
		end,
		frame = function(_: Film.Stage, t: number): (CFrame, number)
			local a = 1.47 + math.sin(t * 0.5) * 0.4
			local reach = 10.6 - 1.6 * smooth(t / 9)
			return CFrame.lookAt(STAGE + V(math.cos(a) * reach, 3.4 + 0.5 * math.sin(t * 0.7), math.sin(a) * reach), STAGE + V(0, 3.3, 0)), 56
		end,
	}
	shots.thanks = {
		start = function(stage: Film.Stage)
			stage.sound("cheer", 0.6)
			Juice.confetti(90)
		end,
		frame = function(_: Film.Stage, t: number): (CFrame, number)
			local away = 14 + t * 1.8 -- backwards through the gap between two lamps
			return CFrame.lookAt(STAGE + V(0.383 * away, 4.5 + t * 0.9, 0.924 * away), STAGE + V(0, 2.4 + t * 0.4, 0)), 46 + t
		end,
	}

	local list: { Film.Shot } = {}
	for i, scene in Config.finale do
		list[i] = { scene = scene, start = shots[scene.id].start, frame = shots[scene.id].frame }
	end
	Film.play(list, {
		music = "musicWaltz",
		speak = function(who, seconds, mood) (if who == "Oma" then oma else opa):talk(seconds, mood) end,
	})
	party(opa, oma) -- and they go on, also when the film was skipped
end

return FilmFinale
