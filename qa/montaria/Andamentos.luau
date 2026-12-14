--!strict

local speeds = table.freeze({5, 10, 16, 22})
local durations = table.freeze({1.792, 1.10, 0.96, 0.78})
-- Approximate contacts from the four toe traces measured in the original Horse_walk.
local origins = table.freeze({49/54, 20/54, 42/54, 17/54})
local sourceSupport = table.freeze({22/54, 24/54, 19/54, 20/54})
-- FL, FR, HL, HR. Trot uses diagonal pairs. Canter and gallop use a right lead.
local contacts = table.freeze({
	table.freeze({0, 0.5, 0.5, 0}),
	table.freeze({0.28, 0.54, 0, 0.28}),
	table.freeze({0.43, 0.62, 0, 0.17}),
})
local supports = table.freeze({0.43, 0.40, 0.32})

local function approach(speed: number, goal: number, dt: number): number
	local rate = if math.abs(goal)>math.abs(speed) and speed*goal>=0 then 10 else 16
	return speed + math.clamp(goal - speed, -rate*dt, rate*dt)
end

local function blend(speed: number): (number, number, number)
	local v = math.abs(speed)
	local lowSpeed = 0
	for i, highSpeed in ipairs(speeds) do
		if v <= highSpeed then
			return i-1, i, (v-lowSpeed)/(highSpeed-lowSpeed)
		end
		lowSpeed = highSpeed
	end
	return 4, 4, 0
end

local function leg(name: string): number?
	local limb, side = name:match("^([a-z_]+)%.([LR])$")
	if not limb or not side then return nil end
	if limb:sub(1,6)=="front_" then return if side=="L" then 1 else 2 end
	if limb=="shoulder" or limb=="thigh" or limb=="shin" or limb=="foot" or limb=="toe" then
		return if side=="L" then 3 else 4
	end
	return nil
end

local function samplePhase(gait: number, limb: number?, phase: number): number
	if gait<=1 or not limb then return phase%1 end
	local pattern = gait-1
	local relative = (phase-contacts[pattern][limb])%1
	local support = supports[pattern]
	local original = sourceSupport[limb]
	local sampled = if relative < support then relative/support*original
		else original + (relative-support)/(1-support)*(1-original)
	return (origins[limb]+sampled)%1
end

return table.freeze({speeds=speeds, durations=durations, approach=approach, blend=blend, leg=leg, samplePhase=samplePhase})
