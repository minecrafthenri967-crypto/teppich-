--!strict
-- shortcut: stub, replaced by Task 7 (Astra)
-- Same interface as Task 7; only the existing spray loop sound plays (new sounds are not uploaded yet).
local Sfx = require(script.Parent.Sfx)

local StepFx = {}
StepFx.__index = StepFx

export type StepFx = typeof(setmetatable({} :: { loop: AudioPlayer? }, StepFx))

function StepFx.new(_carpet: BasePart): StepFx
	return setmetatable({ loop = nil :: AudioPlayer? }, StepFx)
end

function StepFx.press(self: StepFx, stepId: string)
	self:release()
	if stepId == "spray" then
		local loop = Sfx.loop("spray", 0.8)
		loop:Play()
		self.loop = loop
	end
end

function StepFx.release(self: StepFx)
	if self.loop then
		self.loop:Destroy()
		self.loop = nil
	end
end

function StepFx.stroke(_self: StepFx, _stepId: string, _hit: Vector3, _moving: boolean, _nozzle: Attachment?) end
function StepFx.stepDone(_self: StepFx, _stepId: string) end
function StepFx.star(_self: StepFx, _n: number) end
function StepFx.showMissed(_self: StepFx, _uvs: { Vector2 }) end

function StepFx.destroy(self: StepFx)
	self:release()
end

return StepFx
