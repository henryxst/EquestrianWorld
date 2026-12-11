--!strict

export type State = "Idle" | "Walk" | "Trot" | "MarchaPicada" | "MarchaBatida" | "Canter" | "Gallop"
	| "Backward" | "Jump" | "Stop" | "Mount" | "Dismount" | "FearReaction"
export type Rule = {
	read minimum: number, read maximum: number, read reference: number?, read blend: number,
	read acceleration: number, read braking: number,
}
export type Conditions = { read grounded: boolean, read canWork: boolean, read saddled: boolean, read mounted: boolean,
	read allowsPicada: boolean, read allowsBatida: boolean, read slopeDegrees: number }

type Edges = { [State]: { State } }
local edges: Edges = {
	Idle = { "Walk", "Backward", "Mount", "Dismount", "FearReaction" },
	Walk = { "Trot", "MarchaPicada", "MarchaBatida", "Canter", "Stop", "FearReaction" },
	Trot = { "Walk", "Canter", "Stop", "FearReaction" },
	MarchaPicada = { "Walk", "Stop", "FearReaction" },
	MarchaBatida = { "Walk", "Stop", "FearReaction" },
	Canter = { "Trot", "Walk", "Gallop", "Jump", "Stop", "FearReaction" },
	Gallop = { "Canter", "Stop", "FearReaction" },
	Backward = { "Stop", "FearReaction" },
	Jump = { "Canter", "Stop", "FearReaction" },
	Stop = { "Idle", "FearReaction" },
	Mount = { "Idle", "Stop", "FearReaction" },
	Dismount = { "Idle", "Stop", "FearReaction" },
	FearReaction = { "Stop", "Idle" },
}
local motions: { [State]: boolean? } = {
	Walk = true, Trot = true, MarchaPicada = true, MarchaBatida = true, Canter = true, Gallop = true, Backward = true, Jump = true,
}

local function checked(n: number, lo: number, hi: number): number
	assert(type(n) == "number" and n >= lo and n <= hi, "parâmetro cinemático inválido")
	return n
end

-- Rules are supplied by an approved model/physics adapter. Test envelopes are not Aurora measurements.
local function new(rules: { [State]: Rule }, maxSlope: number)
	checked(maxSlope, 0, 65)
	local config: { [State]: Rule } = {}
	for state in pairs(edges) do
		local r = assert(rules[state], "perfil cinemático ausente")
		checked(r.minimum, 0, 120)
		checked(r.maximum, r.minimum, 120)
		checked(r.blend, 0, 3)
		checked(r.acceleration, 0.1, 120)
		checked(r.braking, 0.1, 120)
		if r.reference then checked(r.reference, 0.05, 120) end
		assert(motions[state] or r.maximum == 0, "estado estacionário não desloca o cavalo")
		config[state] = table.freeze(table.clone(r))
	end
	local state: State = "Idle"
	local speed, blend, carriedPhase = 0, 0, 0

	local function transition(target: State, c: Conditions, measuredSpeed: number, normalizedPhase: number): (boolean, string?)
		checked(measuredSpeed, 0, 120)
		checked(normalizedPhase, 0, 1)
		checked(c.slopeDegrees, -90, 90)
		if state == target then return false, "same_state" end
		if not table.find(edges[state], target) then return false, "edge" end
		if not c.grounded and target ~= "FearReaction" then return false, "ground" end
		if state == "Jump" and not c.grounded then return false, "ground" end
		if (target == "Mount" or target == "Dismount" or target == "Idle") and measuredSpeed > 0.15 then
			return false, "speed"
		end
		if (target == "Mount" and (c.mounted or not c.saddled or not c.canWork)) or (target == "Dismount" and not c.mounted) then
			return false, "ride"
		end
		if motions[target] then
			if not c.canWork or math.abs(c.slopeDegrees) > maxSlope then return false, "condition" end
			if target == "MarchaPicada" and not c.allowsPicada or target == "MarchaBatida" and not c.allowsBatida then
				return false, "gait"
			end
			if target == "Jump" and (not c.mounted or not c.saddled) then return false, "ride" end
			local destination = config[target]
			if measuredSpeed < destination.minimum or measuredSpeed > destination.maximum then return false, "speed" end
		end
		blend = config[target].blend
		carriedPhase = if motions[state] and motions[target] and target ~= "Jump" and state ~= "Jump" then normalizedPhase % 1 else 0
		state, speed = target, measuredSpeed
		return true, nil
	end

	local function step(seconds: number, serverTarget: number, measuredSpeed: number)
		checked(seconds, 0, 0.25)
		checked(serverTarget, 0, 120)
		checked(measuredSpeed, 0, 120)
		local rule = config[state]
		local goal = math.min(serverTarget, rule.maximum)
		if goal > speed then speed = math.min(goal, speed + rule.acceleration * seconds)
		else speed = math.max(goal, speed - rule.braking * seconds) end
		local reference = rule.reference
		local rate = if reference then math.clamp(measuredSpeed / reference, 0.7, 1.35) else 1
		return { state = state, speed = speed, rate = rate, blendSeconds = blend, carriedPhase = carriedPhase,
			direction = if state == "Backward" then -1 else 1, motionOwner = "server" }
	end

	return table.freeze({ transition = transition, step = step, state = function(): State return state end })
end

return table.freeze({ new = new })
