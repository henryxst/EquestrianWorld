--!strict

type Horse = {
	read profile: { read breedId: string, read attributes: { read speed: number, read endurance: number, read agility: number } },
	read state: { read experience: number, read trainingReward: number? },
}

type Readiness = {
	read health: number, read energy: number, read trust: number, read hydration: number, read satiety: number,
	read fatigue: number, read stress: number, read bodyCondition: number, read hooves: number, read fitness: number,
	read severity: number,
}
type Load = { read energy: number, read fatigue: number, read stress: number, read fitness: number, read trust: number }

export type Dependencies = {
	read now: () -> number,
	read get: (number, string) -> Horse?,
	read growth: (number, string) -> { read stage: string, read development: number, read canRide: boolean },
	read historicalOwner: ((number, string) -> boolean)?,
	read potential: (number, string) -> { [string]: number }?,
	read readiness: (number, string, number, string?) -> Readiness,
	read applyTraining: (number, string, number, string?, Load, number, number, number) -> (),
	read equipmentBonus: (number, string) -> number,
}

export type Config = {
	levelCap: number, xpScale: number, skillCap: number, dailyLimit: number, activityLimit: number,
	durationPercent: number, recoveryPercent: number, historyLimit: number, finishGrace: number,
}

type Rule = {
	duration: number, xp: number, energy: number, fatigue: number, stage: number,
	mounted: boolean, march: boolean?, skills: { string }, specialty: string?,
}

type Session = {
	read id: string, read ownerUserId: number, read horseId: string, read sequence: number,
	read activity: string, read intensity: number,
	read startedAt: number, read dueAt: number, read equipmentBonus: number,
}
type Result = {
	read session: Session, read status: "completed" | "cancelled", read at: number, read xp: number,
	read gains: { [string]: number }, read energy: number, read fatigue: number, read recoveryUntil: number,
}

type State = {
	at: number, sequence: number, rewarded: number, recoveryUntil: number, active: Session?,
	day: number, counts: { [string]: number? }, skills: { [string]: number? },
	specialties: { [string]: number? }, history: { Result },
}
type Object = { [string]: unknown }

local DAY = 86_400
local MAX_INT = 9_007_199_254_740_991
local VERSION = 1
local DEFAULTS: Config = {
	levelCap = 20, xpScale = 60, skillCap = 100, dailyLimit = 8, activityLimit = 4,
	durationPercent = 100, recoveryPercent = 100, historyLimit = 16, finishGrace = 600,
}
local STAGES: { [string]: number? } = { newborn = 1, foal = 2, young = 3, adult = 4, senior = 5 }
local SKILLS = {
	"speed", "endurance", "agility", "strength", "balance", "coordination", "obedience", "flexibility",
	"gaitControl", "transitions", "walk", "trot", "gallop", "marchaPicada", "marchaBatida",
}
local SPECIALTIES: { [string]: { string } } = {
	marcha_picada = {"marchaPicada", "balance", "gaitControl"},
	marcha_batida = {"marchaBatida", "endurance", "gaitControl"},
	enduro = {"endurance", "strength", "walk"},
	adestramento = {"obedience", "transitions", "flexibility"},
	salto = {"strength", "agility", "coordination"},
	tres_tambores = {"speed", "agility", "balance"},
	provas_funcionais = {"obedience", "coordination", "transitions"},
	exposicoes = {"balance", "obedience", "walk"},
}

local RULES: { [string]: Rule? } = {
	doma_racional = { duration = 60, xp = 24, energy = 0, fatigue = 0, stage = 1, mounted = false,
		skills = {"obedience"}, specialty = "provas_funcionais" },
	trabalho_chao = { duration = 120, xp = 38, energy = 4, fatigue = 4, stage = 2, mounted = false,
		skills = {"obedience", "coordination"}, specialty = "provas_funcionais" },
	caminhada = { duration = 120, xp = 36, energy = 4, fatigue = 4, stage = 2, mounted = false,
		skills = {"walk", "endurance"}, specialty = "exposicoes" },
	circulo = { duration = 160, xp = 46, energy = 6, fatigue = 7, stage = 3, mounted = false,
		skills = {"balance", "flexibility"}, specialty = "adestramento" },
	resistencia = { duration = 240, xp = 65, energy = 10, fatigue = 11, stage = 4, mounted = true,
		skills = {"endurance", "strength"}, specialty = "enduro" },
	velocidade = { duration = 180, xp = 61, energy = 12, fatigue = 14, stage = 4, mounted = true,
		skills = {"speed", "strength"}, specialty = "tres_tambores" },
	agilidade = { duration = 160, xp = 54, energy = 8, fatigue = 9, stage = 3, mounted = false,
		skills = {"agility", "coordination"}, specialty = "tres_tambores" },
	obediencia = { duration = 120, xp = 39, energy = 3, fatigue = 3, stage = 2, mounted = false,
		skills = {"obedience"}, specialty = "provas_funcionais" },
	equilibrio = { duration = 150, xp = 45, energy = 5, fatigue = 6, stage = 3, mounted = false,
		skills = {"balance", "coordination"}, specialty = "exposicoes" },
	transicoes = { duration = 180, xp = 55, energy = 8, fatigue = 8, stage = 4, mounted = true,
		skills = {"transitions", "gaitControl"}, specialty = "adestramento" },
	marcha_picada = { duration = 200, xp = 60, energy = 8, fatigue = 9, stage = 4, mounted = true, march = true,
		skills = {"marchaPicada", "gaitControl", "balance"}, specialty = "marcha_picada" },
	marcha_batida = { duration = 200, xp = 60, energy = 9, fatigue = 10, stage = 4, mounted = true, march = true,
		skills = {"marchaBatida", "gaitControl", "endurance"}, specialty = "marcha_batida" },
	trote = { duration = 150, xp = 50, energy = 8, fatigue = 9, stage = 4, mounted = true,
		skills = {"trot", "coordination"}, specialty = "adestramento" },
	galope = { duration = 180, xp = 58, energy = 12, fatigue = 14, stage = 4, mounted = true,
		skills = {"gallop", "speed"}, specialty = "tres_tambores" },
	saltos = { duration = 200, xp = 62, energy = 11, fatigue = 13, stage = 4, mounted = true,
		skills = {"strength", "agility"}, specialty = "salto" },
	adestramento = { duration = 200, xp = 57, energy = 8, fatigue = 9, stage = 4, mounted = true,
		skills = {"obedience", "transitions", "flexibility"}, specialty = "adestramento" },
}

local function integer(value: unknown, min: number, max: number, label: string): number
	assert(type(value) == "number" and value >= min and value <= max and value % 1 == 0, label .. " inválido")
	return value
end

local function object(value: unknown, label: string): Object
	assert(type(value) == "table" and getmetatable(value) == nil, label .. " deve ser uma tabela simples")
	return value :: Object
end

local function identifier(value: unknown, label: string): string
	assert(type(value) == "string" and #value <= 64 and string.match(value, "^[%w][%w_%-]*$") ~= nil,
		label .. " inválido")
	return value
end

local function policy(options: Config?): Config
	local cfg = table.clone(options or DEFAULTS)
	integer(cfg.levelCap, 2, 100, "levelCap")
	integer(cfg.xpScale, 10, 1000, "xpScale")
	integer(cfg.skillCap, 20, 100, "skillCap")
	integer(cfg.dailyLimit, 1, 30, "dailyLimit")
	integer(cfg.activityLimit, 1, 4, "activityLimit")
	integer(cfg.durationPercent, 10, 300, "durationPercent")
	integer(cfg.recoveryPercent, 10, 300, "recoveryPercent")
	integer(cfg.historyLimit, 1, 100, "historyLimit")
	integer(cfg.finishGrace, 0, DAY, "finishGrace")
	return cfg
end

local function permitsMarch(breed: string): boolean
	return breed == "mangalarga_marchador"
end

local function sessionId(horseId: string, sequence: number): string
	return horseId .. ":" .. string.format("%.0f", sequence)
end

local function durationSeconds(rule: Rule, intensity: number, cfg: Config): number
	return math.ceil(rule.duration * (0.75 + 0.25 * intensity) * cfg.durationPercent / 100)
end

local function levelInfo(xp: number, cfg: Config)
	local level = math.min(cfg.levelCap, math.floor(math.sqrt(xp / cfg.xpScale)) + 1)
	local milestones: { number } = {}
	for _, milestone in ipairs({ 5, 10, 15, 20 }) do
		if level >= milestone then table.insert(milestones, milestone) end
	end
	return { experience = xp, level = level, milestones = milestones,
		nextLevelXp = if level < cfg.levelCap then cfg.xpScale * level ^ 2 else nil }
end

local function capFor(potential: number, max: number): number
	return math.floor(max * (0.45 + potential * 0.0055) + 0.0000001)
end

local POTENTIAL_KEY: { [string]: string? } = {
	strength = "bone", balance = "conformation", coordination = "aptitude", obedience = "temperament",
	flexibility = "conformation", transitions = "aptitude", gaitControl = "aptitude",
	walk = "aptitude", trot = "agility", gallop = "speed",
}
local function potentialFor(potential: { [string]: number }?, key: string): number
	return if potential then potential[POTENTIAL_KEY[key] or key] or 50 else 50
end

local function checkAge(stage: number, development: number, canRide: boolean, rule: Rule, intensity: number)
	assert(stage >= rule.stage and (not rule.mounted or (stage == 4 and canRide)), "idade ou maturidade incompatível")
	assert(stage == 4 or intensity <= (if stage == 3 then 2 else 1),
		"intensidade incompatível com idade")
	assert(not rule.mounted or development >= 0.90, "desenvolvimento incompatível com montaria")
end

local function effort(rule: Rule, intensity: number, bonus: number): (number, number)
	return math.max(0, rule.energy * intensity - bonus), rule.fatigue * intensity
end

local function checkHealth(ready: Readiness, energy: number, fatigue: number, intensity: number)
	local demanding = intensity > 1
	assert(ready.health >= (if demanding then 75 else 55)
		and ready.energy >= energy + 12 and ready.satiety >= 30 and ready.hydration >= 35
		and ready.bodyCondition >= 45 and ready.hooves >= (if demanding then 55 else 35)
		and ready.stress <= (if demanding then 45 else 65) and ready.severity < (if demanding then 30 else 60)
		and ready.fatigue + fatigue <= 75, "saúde ou carga incompatível com treino")
end

local function empty(day: number): State
	return {
		at = 0, sequence = 0, rewarded = 0, recoveryUntil = 0, active = nil, day = day,
		counts = {}, skills = {}, specialties = {}, history = {},
	}
end

local function countsFor(state: State, day: number): { [string]: number? }
	return if state.day == day then state.counts else {}
end

local function quota(counts: { [string]: number? }, kind: string, cfg: Config): number
	local activityCount = counts[kind] or 0
	local total = 0
	for _, count in pairs(counts) do total += count or 0 end
	assert(total < cfg.dailyLimit, "limite diário de sessões")
	assert(activityCount < cfg.activityLimit, "limite diário da atividade")
	return activityCount
end

local function closed(state: State, outcome: Result, limit: number): State
	local nextState = table.clone(state)
	nextState.active = nil
	nextState.at = outcome.at
	nextState.history = table.clone(state.history)
	table.insert(nextState.history, outcome)
	if #nextState.history > limit then table.remove(nextState.history, 1) end
	return nextState
end

local function new(deps: Dependencies, options: Config?)
	local cfg = policy(options)
	local states: { [string]: State? } = {}

	local function open(owner: number, id: string): (Horse, State, number)
		integer(owner, 1, MAX_INT, "ownerUserId")
		local horse = assert(deps.get(owner, identifier(id, "horseId")), "cavalo inexistente ou de outro proprietário")
		local at = integer(deps.now(), 0, MAX_INT, "relógio")
		local state = states[id] or empty(math.floor(at / DAY))
		assert(at >= state.at, "relógio regressivo")
		assert(state.rewarded == (horse.state.trainingReward or 0), "revisão de recompensa incompatível")
		return horse, state, at
	end

	local function check(
		owner: number, id: string, horse: Horse, at: number, rule: Rule, intensity: number, bonus: number, setting: string?
	): (Readiness, number, number)
		assert(not rule.march or permitsMarch(horse.profile.breedId), "andamento fora do catálogo racial")
		local growth = deps.growth(owner, id)
		checkAge(assert(STAGES[growth.stage], "estágio inválido"), growth.development, growth.canRide, rule, intensity)
		local energy, fatigue = effort(rule, intensity, bonus)
		local ready = deps.readiness(owner, id, at, setting)
		checkHealth(ready, energy, fatigue, intensity)
		return ready, energy, fatigue
	end

	local function start(
		owner: number, id: string, activity: string, intensity: number, sequence: number, setting: string?
	): Session
		local horse, state, at = open(owner, id)
		assert(state.active == nil, "sessão já ativa")
		integer(sequence, 1, MAX_INT, "sequence")
		assert(sequence == state.sequence + 1, "sequência repetida ou fora de ordem")
		assert(at >= state.recoveryUntil, "cavalo em recuperação")
		local rule = assert(RULES[identifier(activity, "atividade")], "atividade desconhecida")
		integer(intensity, 1, 3, "intensidade")
		quota(countsFor(state, math.floor(at / DAY)), activity, cfg)
		local bonus = if rule.mounted then integer(deps.equipmentBonus(owner, id), 0, 3, "equipamento") else 0
		check(owner, id, horse, at, rule, intensity, bonus, setting)
		local session: Session = table.freeze({
			id = sessionId(id, sequence), ownerUserId = owner, horseId = id, sequence = sequence,
			activity = activity, intensity = intensity, startedAt = at,
			dueAt = integer(at + durationSeconds(rule, intensity, cfg), at, MAX_INT, "dueAt"), equipmentBonus = bonus,
		})
		local nextState = table.clone(state)
		nextState.at, nextState.sequence, nextState.active = at, sequence, session
		states[id] = nextState
		return session
	end

	local function activeSession(state: State, key: string): Session
		local s = assert(state.active, "sessão ausente ou já processada")
		assert(key == s.id, "identidade de sessão inválida")
		return s
	end

	local function cancel(owner: number, id: string, key: string): Result
		local _, state, at = open(owner, id)
		local session = activeSession(state, key)
		local outcome: Result = table.freeze({
			session = session, status = "cancelled" :: "cancelled", at = at, xp = 0, gains = table.freeze({} :: { [string]: number }),
			energy = 0, fatigue = 0, recoveryUntil = state.recoveryUntil,
		})
		states[id] = closed(state, outcome, cfg.historyLimit)
		return outcome
	end

	local function finish(owner: number, id: string, key: string, setting: string?): Result
		local horse, state, at = open(owner, id)
		local s = activeSession(state, key)
		assert(at >= s.dueAt, "sessão ainda em andamento")
		assert(at - s.dueAt <= cfg.finishGrace, "sessão expirada")
		local rule = assert(RULES[s.activity])
		local day = math.floor(at / DAY)
		local counts = countsFor(state, day)
		local previousCount = quota(counts, s.activity, cfg)
		local bonus = if rule.mounted then math.min(s.equipmentBonus,
			integer(deps.equipmentBonus(owner, id), 0, 3, "equipamento")) else 0
		local ready, energy, fatigue = check(owner, id, horse, at, rule, s.intensity, bonus, setting)
		local diminishing = ({ 1, 0.65, 0.35, 0.20 })[previousCount + 1]
		local maxXp = cfg.xpScale * (cfg.levelCap - 1) ^ 2
		local xp = math.min(math.max(0, maxXp - horse.state.experience),
			math.floor(rule.xp * (0.8 + 0.2 * s.intensity) * diminishing))
		local potential = deps.potential(owner, id)
		local skills = table.clone(state.skills)
		local gains: { [string]: number } = {}
		for _, skill in ipairs(rule.skills) do
			local learned = skills[skill] or 0
			local genetic = potentialFor(potential, skill)
			local gain = math.floor((2 + s.intensity) * (0.50 + genetic / 125) * diminishing + 0.5)
			gain = math.max(0, math.min(gain, capFor(genetic, cfg.skillCap) - learned))
			if gain > 0 then
				skills[skill] = learned + gain
				gains[skill] = gain
			end
		end

		local specialties = table.clone(state.specialties)
		if rule.specialty then
			specialties[rule.specialty] = math.min(100,
				(specialties[rule.specialty] or 0) + math.max(1, math.floor((3 + s.intensity) * diminishing)))
		end
		local recover = integer(at + math.ceil((60 + fatigue * 8) * cfg.recoveryPercent / 100),
			at, MAX_INT, "recuperação")
		local outcome: Result = table.freeze({
			session = s, status = "completed" :: "completed", at = at, xp = xp, gains = table.freeze(gains),
			energy = energy, fatigue = fatigue, recoveryUntil = recover,
		})
		local nextState = closed(state, outcome, cfg.historyLimit)
		nextState.skills, nextState.specialties = skills, specialties
		nextState.day, nextState.counts = day, table.clone(counts)
		nextState.counts[s.activity] = previousCount + 1
		nextState.rewarded, nextState.recoveryUntil = s.sequence, recover
		deps.applyTraining(owner, id, at, setting, {
			energy = energy, fatigue = fatigue,
			stress = if s.intensity == 1 then 0 else s.intensity * 3 + math.floor(ready.fatigue / 15),
			fitness = if energy == 0 then 0 else math.floor(s.intensity * diminishing + 0.5),
			trust = if s.intensity == 1 and ready.stress <= 45 and previousCount <= 1 then 1 else 0,
		}, state.rewarded, s.sequence, xp)
		states[id] = nextState
		return outcome
	end

	local function projection(owner: number, id: string, setting: string?)
		local horse, state, at = open(owner, id)
		local ready = deps.readiness(owner, id, at, setting)
		local potential = deps.potential(owner, id)
		local progress = levelInfo(horse.state.experience, cfg)
		local attained: { [string]: number } = {}
		local base = horse.profile.attributes
		for _, key in ipairs(SKILLS) do
			local acquired = state.skills[key] or 0
			local initial = if key == "speed" then base.speed elseif key == "endurance" then base.endurance
				elseif key == "agility" then base.agility else 0
			attained[key] = math.min(100, initial + acquired)
		end
		local healthFactor = math.clamp(0.25 + 0.75 * math.min(ready.health, ready.hydration) / 100
			- ready.fatigue / 300 - ready.severity / 300, 0.20, 1)
		local regularity = (attained.gaitControl + attained.balance + attained.coordination) / 3
		local cadence = (attained.transitions + attained.coordination) / 2
		local gait: { [string]: number } = {}
		for _, key in ipairs({ "walk", "trot", "gallop", "marchaPicada", "marchaBatida", "transitions" }) do
			if (key ~= "marchaPicada" and key ~= "marchaBatida") or permitsMarch(horse.profile.breedId) then
				gait[key] = math.round((0.20 * potentialFor(potential, key) + 0.34 * attained[key]
					+ 0.14 * regularity + 0.10 * cadence + 0.10 * attained.endurance + 0.12 * ready.fitness) * healthFactor)
			end
		end
		local specialty: { [string]: number } = {}
		for name, keys in pairs(SPECIALTIES) do
			if (name ~= "marcha_picada" and name ~= "marcha_batida") or permitsMarch(horse.profile.breedId) then
				local total = 0
				for _, key in ipairs(keys) do total += attained[key] end
				specialty[name] = math.round((0.5 * total / #keys + 0.5 * (state.specialties[name] or 0)) * healthFactor)
			end
		end
		local effective: { [string]: number } = {}
		for _, key in ipairs(SKILLS) do effective[key] = math.round(attained[key] * healthFactor) end
		return {
			progress = progress, acquired = table.clone(state.skills), attributes = attained, effective = effective,
			trust = ready.trust, fitness = ready.fitness, gait = gait, specialties = specialty,
			specialtyPractice = table.clone(state.specialties), regularity = regularity, cadence = cadence,
			active = state.active, nextSequence = state.sequence + 1, recoveryUntil = state.recoveryUntil,
			history = table.clone(state.history),
		}
	end

	local function isActive(owner: number, id: string): boolean
		local _, state = open(owner, id)
		return state.active ~= nil
	end

	local function snapshot(owner: number, id: string)
		local horse, state, at = open(owner, id)
		local saved = table.clone(state)
		saved.at, saved.skills, saved.specialties = at, table.clone(state.skills), table.clone(state.specialties)
		saved.counts, saved.history = table.clone(state.counts), table.clone(state.history)
		return { schemaVersion = VERSION, ownerUserId = owner, horseId = id,
			experience = horse.state.experience, state = saved }
	end

	local function parseSession(owner: number, id: string, value: unknown, at: number, breed: string, archived: boolean?): Session
		local s = object(value, "session")
		local sequence = integer(s.sequence, 1, MAX_INT, "sequence")
		local sessionOwner = integer(s.ownerUserId, 1, MAX_INT, "proprietário da sessão")
		local ownerMatches = sessionOwner == owner or (archived and deps.historicalOwner and deps.historicalOwner(sessionOwner, id))
		assert(s.id == sessionId(id, sequence) and ownerMatches and s.horseId == id, "ID de sessão inválido")
		local activity = identifier(s.activity, "atividade")
		local rule = assert(RULES[activity], "atividade desconhecida")
		assert(not rule.march or permitsMarch(breed), "andamento fora do catálogo racial")
		local intensity = integer(s.intensity, 1, 3, "intensidade")
		local startAt = integer(s.startedAt, 0, at, "startedAt")
		local due = startAt + durationSeconds(rule, intensity, cfg)
		return table.freeze({
			id = sessionId(id, sequence), ownerUserId = sessionOwner, horseId = id, sequence = sequence,
			activity = activity, intensity = intensity,
			startedAt = startAt, dueAt = integer(s.dueAt, due, math.min(due, MAX_INT), "dueAt"),
			equipmentBonus = integer(s.equipmentBonus, 0, if rule.mounted then 3 else 0, "equipamento"),
		})
	end

	local function restore(owner: number, id: string, value: unknown)
		integer(owner, 1, MAX_INT, "ownerUserId")
		local horse = assert(deps.get(owner, identifier(id, "horseId")), "cavalo inexistente ou de outro proprietário")
		assert(states[id] == nil, "treino já inicializado")
		local saved = object(value, "snapshot")
		assert(saved.schemaVersion == VERSION and saved.ownerUserId == owner and saved.horseId == id, "identidade do snapshot")
		assert(saved.experience == horse.state.experience, "XP do snapshot incompatível")
		local raw = object(saved.state, "state")
		local at = integer(raw.at, 0, integer(deps.now(), 0, MAX_INT, "relógio"), "instante do snapshot")
		local state = empty(integer(raw.day, 0, math.floor(at / DAY), "dia"))
		state.at = at
		state.sequence = integer(raw.sequence, 0, MAX_INT, "sequence")
		state.rewarded = integer(raw.rewarded, 0, state.sequence, "rewarded")
		assert(state.rewarded == (horse.state.trainingReward or 0), "revisão de recompensa incompatível")
		state.recoveryUntil = integer(raw.recoveryUntil, 0, MAX_INT, "recoveryUntil")

		local total = 0
		for key, value in pairs(object(raw.counts, "counts")) do
			assert(RULES[key], "atividade desconhecida")
			local count = integer(value, 1, cfg.activityLimit, "contagem")
			state.counts[key] = count
			total += count
		end
		assert(total <= cfg.dailyLimit and total <= state.rewarded, "contagem diária inconsistente")
		for key, value in pairs(object(raw.skills, "skills")) do
			assert(table.find(SKILLS, key), "habilidade desconhecida")
			state.skills[key] = integer(value, 1, cfg.skillCap, "habilidade")
		end
		for key, value in pairs(object(raw.specialties, "specialties")) do
			assert(SPECIALTIES[key], "especialização desconhecida")
			assert(permitsMarch(horse.profile.breedId) or (key ~= "marcha_picada" and key ~= "marcha_batida"),
				"especialização racial incompatível")
			state.specialties[key] = integer(value, 1, 100, "especialização")
		end

		if state.rewarded == 0 then
			assert(next(state.skills) == nil and next(state.specialties) == nil and state.recoveryUntil == 0,
				"progresso sem recompensa")
		end
		local history = object(raw.history, "history")
		local last, count = 0, 0
		for key in pairs(history) do
			last = math.max(last, integer(key, 1, cfg.historyLimit, "índice do histórico"))
			count += 1
		end
		assert(last == count, "histórico descontínuo")
		local entries = (history :: unknown) :: { unknown }
		local resolved = state.sequence - (if raw.active ~= nil then 1 else 0)
		assert(count == math.min(resolved, cfg.historyLimit), "histórico incompleto")
		local lastReward, previousEnd, previousRest = nil :: number?, 0, nil :: number?
		local retainedXp = 0
		local retainedSkills: { [string]: number } = {}
		local retainedCounts: { [string]: number } = {}
		for index, value in ipairs(entries) do
			local item = object(value, "resultado")
			local session = parseSession(owner, id, item.session, at, horse.profile.breedId, true)
			assert(session.sequence == resolved - count + index and session.startedAt >= previousEnd
				and (not previousRest or session.startedAt >= previousRest), "histórico incompatível")
			local status = item.status
			assert(status == "completed" or status == "cancelled", "estado de sessão inválido")
			local rule = assert(RULES[session.activity])
			local xp = integer(item.xp, 0,
				if status == "completed" then math.floor(rule.xp * (0.8 + 0.2 * session.intensity)) else 0, "xp")
			retainedXp += xp
			local gains: { [string]: number } = {}
			for key, value in pairs(object(item.gains, "gains")) do
				assert(status == "completed" and table.find(rule.skills, key), "ganho incompatível")
				gains[key] = integer(value, 1, state.skills[key] or 0, "ganho")
				local sum = (retainedSkills[key] or 0) + gains[key]
				assert(sum <= (state.skills[key] or 0), "ganho acumulado incompatível")
				retainedSkills[key] = sum
			end
			local ended = integer(item.at, session.startedAt, at, "fim da sessão")
			local energy = integer(item.energy, 0, if status == "completed" then rule.energy * session.intensity else 0, "energia")
			local fatigue = integer(item.fatigue, 0, if status == "completed" then rule.fatigue * session.intensity else 0, "fadiga")
			local rest = integer(item.recoveryUntil, 0, state.recoveryUntil, "recuperação")
			if status == "completed" then
				assert(ended >= session.dueAt and ended - session.dueAt <= cfg.finishGrace, "conclusão incompatível")
				assert(fatigue == rule.fatigue * session.intensity and energy >= math.max(0, rule.energy * session.intensity
					- session.equipmentBonus) and rest == ended + math.ceil((60 + fatigue * 8) * cfg.recoveryPercent / 100),
					"esforço incompatível")
				local day = math.floor(ended / DAY)
				assert(day <= state.day, "dia da recompensa incompatível")
				if day == state.day then
					local used = (retainedCounts[session.activity] or 0) + 1
					assert(used <= (state.counts[session.activity] or 0), "cota registrada incompatível")
					retainedCounts[session.activity] = used
				end
				lastReward = session.sequence
			elseif previousRest then
				assert(rest == previousRest, "cancelamento alterou recuperação")
			end
			previousEnd, previousRest = ended, rest
			table.insert(state.history, table.freeze({
				session = session, status = status, at = ended, xp = xp, gains = table.freeze(gains),
				energy = energy, fatigue = fatigue, recoveryUntil = rest,
			}))
		end
		assert(retainedXp <= horse.state.experience, "XP do histórico incompatível")
		if count == resolved then
			for key, amount in pairs(state.skills) do
				assert(retainedSkills[key] == amount, "habilidade sem histórico")
			end
			for key, amount in pairs(state.counts) do
				assert(retainedCounts[key] == amount, "cota sem histórico")
			end
		end
		if lastReward then
			assert(lastReward == state.rewarded, "histórico de recompensa incompatível")
		else
			assert(state.rewarded <= resolved - count, "recompensa sem conclusão")
		end
		if previousRest then assert(previousRest == state.recoveryUntil, "recuperação incompatível") end
		if raw.active ~= nil then
			local active = parseSession(owner, id, raw.active, at, horse.profile.breedId)
			assert(active.sequence == state.sequence and active.sequence > state.rewarded
				and active.startedAt >= previousEnd and active.startedAt >= state.recoveryUntil, "sessão ativa incompatível")
			state.active = active
		end
		states[id] = state
	end

	return table.freeze({ start = start, cancel = cancel, finish = finish, projection = projection,
		activities = function()
			local activities: { { id: string, seconds: number, mounted: boolean, march: boolean } } = {}
			for id, rule in pairs(RULES) do
				if rule then table.insert(activities, { id = id, seconds = rule.duration,
					mounted = rule.mounted, march = rule.march == true }) end
			end
			table.sort(activities, function(a: { id: string }, b: { id: string }) return a.id < b.id end)
			return activities
		end,
		snapshot = snapshot, restore = restore, isActive = isActive })
end

return table.freeze({ new = new })
