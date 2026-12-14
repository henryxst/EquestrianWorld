--!strict

local Gaits = require("./Andamentos")

for gait, speed in ipairs(Gaits.speeds) do
	local low, high, alpha = Gaits.blend(speed)
	assert(low == gait-1 and high == gait and alpha == 1)
	assert(Gaits.durations[gait] > 0)
end

local low, high, alpha = Gaits.blend(0)
assert(low == 0 and high == 1 and alpha == 0)
low, high, alpha = Gaits.blend(13)
assert(low == 2 and high == 3 and alpha == 0.5)

local speed = 0
for _ = 1, 60 do speed = Gaits.approach(speed,22,0.05) end
assert(speed == 22)
for _ = 1, 60 do speed = Gaits.approach(speed,0,0.05) end
assert(speed == 0)

assert(Gaits.leg("front_shoulder.L") == 1 and Gaits.leg("front_toe.R") == 2)
assert(Gaits.leg("shin.L") == 3 and Gaits.leg("thigh.R") == 4 and Gaits.leg("ear.R") == nil)
assert(Gaits.samplePhase(1,1,0.75)==0.75)
assert(Gaits.samplePhase(2,1,0)==49/54 and Gaits.samplePhase(2,4,0)==17/54)
assert(Gaits.samplePhase(3,1,0.28)==49/54 and Gaits.samplePhase(3,4,0.28)==17/54)
assert(Gaits.samplePhase(4,2,0.62)==20/54)
for gait = 2, 4 do
	for limb = 1, 4 do
		for frame = 0, 100 do
			local phase = Gaits.samplePhase(gait,limb,frame/100)
			assert(phase>=0 and phase<1)
		end
	end
end
print("Andamentos: velocidades, aceleração, pares de apoio e amostragem aprovados")
