--!strict

export type Readiness = {
	read health: number, read energy: number, read hydration: number, read fatigue: number,
	read stress: number, read fitness: number, read bodyCondition: number, read severity: number,
}
export type Horse = {
	read breed: string, read sex: string, read age: number, read stage: string, read maturity: number,
	read experience: number, read level: number, read rideable: boolean, read equipped: boolean, read busy: boolean,
	read readiness: Readiness, read skills: { [string]: number }, read genetics: { [string]: number },
	read specialties: { [string]: number }, read ownership: string?, read breeder: number?, read horseProperty: string?,
}
export type Mode = {
	read id: string, read label: string, read weights: { [string]: number }, read order: { string },
	read mounted: boolean, read pilot: boolean, read endurance: boolean, read skill: string?,
}
export type Category = {
	read tier: string, read breed: string?, read sex: string?, read minAge: number, read maxAge: number?,
	read specialization: string?, read minLevel: number, read maxLevel: number?,
}
export type Performance = {
	read precision: number, read pace: number, read transitions: number, read faults: number,
	read simulatedMs: number?, read abandoned: boolean, read courseViolation: boolean?,
}
export type Score = {
	read total: number, read raw: number, read penalty: number, read criteria: { [string]: number },
	read reason: string?, read simulatedMs: number?,
}

local modes: { [string]: Mode } = {}
local function add(
	id: string, label: string, mounted: boolean, pilot: boolean, endurance: boolean, skill: string?,
	weights: { [string]: number }, order: { string }
)
	local total = 0
	for _, weight in pairs(weights) do total += weight end
	assert(total == 100)
	modes[id] = table.freeze({ id = id, label = label, mounted = mounted, pilot = pilot,
		endurance = endurance, skill = skill, weights = table.freeze(weights), order = table.freeze(order) })
end

add("marcha_picada", "Marcha picada", true, true, false, "marchaPicada",
	{ regularity = 16, cadence = 8, rhythm = 8, balance = 8, coordination = 8, comfort = 12, control = 7,
		transitions = 7, fitness = 7, naturalness = 5, training = 14 }, { "regularity", "comfort", "training" })
add("marcha_batida", "Marcha batida", true, true, false, "marchaBatida",
	{ regularity = 12, cadence = 10, rhythm = 10, balance = 7, coordination = 11, comfort = 7, control = 6,
		transitions = 6, fitness = 10, naturalness = 5, training = 16 }, { "coordination", "regularity", "training" })
add("morfologia", "Exposição morfológica", false, true, false, nil,
	{ conformation = 20, structure = 14, development = 18, body = 22, breed = 16, presentation = 10 },
	{ "body", "development" })
add("enduro", "Enduro", true, true, true, nil,
	{ endurance = 21, fitness = 20, energy = 14, hydration = 15, health = 10, rhythm = 10, recovery = 10 },
	{ "recovery", "hydration" })
add("tres_tambores", "Três tambores", true, true, false, nil,
	{ speed = 19, agility = 21, acceleration = 12, control = 18, precision = 16, course = 14 }, { "course", "precision" })
add("funcional", "Prova funcional", true, false, false, nil,
	{ obedience = 20, balance = 18, control = 22, transitions = 20, precision = 20 }, { "control" })
add("salto", "Salto", true, false, false, nil,
	{ coordination = 22, balance = 17, strength = 23, precision = 20, control = 18 }, { "precision" })
add("adestramento", "Adestramento", true, false, false, nil,
	{ coordination = 14, balance = 17, obedience = 20, precision = 18, control = 14, transitions = 17 }, { "precision" })
add("corrida", "Corrida", true, false, false, nil,
	{ speed = 32, acceleration = 20, endurance = 23, control = 10, rhythm = 15 }, { "speed" })
add("especial", "Evento especial", false, false, false, nil,
	{ precision = 25, presentation = 25, obedience = 25, transitions = 25 }, { "presentation" })

local function validateNumber(value: unknown, least: number, most: number, label: string): number
	assert(type(value) == "number" and value >= least and value <= most, label .. " inválido")
	return value
end

local function integer(value: unknown, least: number, most: number, label: string): number
	local number = validateNumber(value, least, most, label)
	assert(number % 1 == 0, label .. " inválido")
	return number
end

local function performance(raw: Performance): Performance
	assert(type(raw.abandoned) == "boolean", "abandono inválido")
	assert(raw.courseViolation == nil or type(raw.courseViolation) == "boolean", "falta de percurso inválida")
	return table.freeze({
		precision = validateNumber(raw.precision, 0, 100, "precisão"), pace = validateNumber(raw.pace, 0, 100, "ritmo"),
		transitions = validateNumber(raw.transitions, 0, 100, "transições"),
		faults = integer(raw.faults, 0, 10, "faltas"),
		simulatedMs = if raw.simulatedMs == nil then nil else integer(raw.simulatedMs, 10000, 120000, "tempo simulado"),
		abandoned = raw.abandoned, courseViolation = raw.courseViolation,
	})
end

local function eligibility(mode: Mode, category: Category, h: Horse): string?
	if (category.breed and category.breed ~= h.breed) or (category.sex and category.sex ~= h.sex)
		or (mode.skill and h.breed ~= "mangalarga_marchador") then return "raca_ou_sexo" end
	if h.age < category.minAge or (category.maxAge and h.age > category.maxAge)
		or h.stage == "foal" or h.stage == "newborn" or (mode.mounted and h.maturity < 0.9) then return "maturidade" end
	if h.level < category.minLevel or (category.maxLevel and h.level > category.maxLevel)
		or (category.tier == "iniciante" and (h.level > 3 or h.experience > 300))
		or (category.tier == "aberta" and h.level < 4)
		or (category.specialization and (h.specialties[category.specialization] or 0) < 20) then return "treinamento" end
	if h.busy then return "ocupado" end
	if mode.mounted and not h.equipped then return "equipamento" end
	local r = h.readiness
	if (mode.mounted and not h.rideable) or r.health < (if mode.endurance then 85 else 70) or r.energy < (if mode.endurance then 65 else 30)
		or r.hydration < (if mode.endurance then 70 else 45) or r.fatigue > (if mode.endurance then 35 else 55)
		or r.stress > 65 or r.bodyCondition < 50 or r.severity > 30
		or (mode.endurance and r.fitness < 45) then return "condicao" end
	return nil
end

local function marker(reason: string): Score
	local criteria: { [string]: number } = {}
	return table.freeze({ total = 0, raw = 0, penalty = 0, criteria = table.freeze(criteria), reason = reason, simulatedMs = nil })
end

local function evaluate(mode: Mode, h: Horse, supplied: Performance): Score
	local riding = performance(supplied)
	if riding.abandoned then return marker("abandono") end
	if riding.faults >= 5 then return marker("faltas") end
	if mode.id == "tres_tambores" and (not riding.simulatedMs or riding.courseViolation) then return marker("percurso_incompleto") end
	local r, skills, genes = h.readiness, h.skills, h.genetics
	local function skill(key: string): number return skills[key] or 0 end
	local gait, coordination, balance = skill("gaitControl"), skill("coordination"), skill("balance")
	local training = if mode.skill then skill(mode.skill) else 0
	local scores: { [string]: number } = {
		training = training, regularity = (gait + balance + coordination) / 3,
		cadence = (coordination + skill("transitions") + riding.pace) / 3,
		rhythm = (gait + riding.pace + r.fitness) / 3,
		balance = balance, coordination = coordination, comfort = (balance + gait + training) / 3,
		control = (gait + skill("obedience") + riding.precision) / 3,
		transitions = (skill("transitions") * 2 + riding.transitions) / 3,
		fitness = r.fitness, naturalness = if mode.skill then genes[mode.skill] or 50 else 50,
		conformation = genes.conformation or 50, structure = genes.bone or 50,
		development = h.maturity * 100, body = math.max(0, 100 - math.abs(70 - r.bodyCondition) * 2),
		breed = if h.breed == "mangalarga_marchador" then 100 else 70,
		presentation = (riding.precision + skill("obedience") + (100 - r.stress)) / 3,
		endurance = skill("endurance"), energy = r.energy, hydration = r.hydration, health = r.health,
		recovery = (r.fitness + (100 - r.fatigue)) / 2, speed = skill("speed"), agility = skill("agility"),
		acceleration = (skill("speed") + skill("strength")) / 2, precision = riding.precision,
		course = if riding.simulatedMs then math.clamp((35000 - riding.simulatedMs) / 200, 0, 100) else 0,
		obedience = skill("obedience"), strength = skill("strength"),
	}
	local criteria: { [string]: number } = {}
	local sum = 0
	for name, weight in pairs(mode.weights) do
		local points = math.round(validateNumber(scores[name], 0, 100, "critério") * 100)
		criteria[name] = points
		sum += points * weight
	end
	local raw = math.round(sum / 100)
	local penalty = riding.faults * (if mode.id == "tres_tambores" then 500 else 200)
	return table.freeze({ total = math.max(0, raw - penalty), raw = raw, penalty = penalty,
		criteria = table.freeze(criteria), reason = nil, simulatedMs = if mode.id == "tres_tambores" then riding.simulatedMs else nil })
end

return table.freeze({ modes = table.freeze(modes), eligibility = eligibility, evaluate = evaluate, marker = marker,
	performance = performance, integer = integer, number = validateNumber })
