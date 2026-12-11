--!strict

export type Vitals = { read health: number, read energy: number, read trust: number }
type MutableVitals = { health: number, energy: number, trust: number }
type HorseView = { read state: Vitals }
type ToolView = { read itemId: string, read durability: number? }
type Consume = () -> ()
export type Stock = { read has: (number, string, number) -> boolean, read remove: (number, string, number) -> () }

export type TrainingLoad = { read energy: number, read fatigue: number, read stress: number,
	read fitness: number, read trust: number }

export type Dependencies = {
	read now: () -> number,
	read random: () -> number,
	read getHorse: (number, string) -> HorseView?,
	read commitCareVitals: (number, string, Vitals, Vitals, Consume?) -> (),
	read commitTraining: ((number, string, Vitals, Vitals, number, number, number) -> ())?,
	read remove: (number, string, number) -> (),
	read has: (number, string, number) -> boolean,
	read getIndividual: (number, string) -> ToolView?,
}

export type Config = {
	tickSeconds: number,
	offlineCapSeconds: number,
	needMax: number,
	historyLimit: number,
}

type Action = "feed" | "water" | "rest" | "activity" | "groom" | "treat" | "exposure"
type Environment = "shelter" | "pasture" | "heat"

export type Needs = {
	satiety: number,
	hydration: number,
	hygiene: number,
	fitness: number,
	stress: number,
	fatigue: number,
	hooves: number,
	bodyCondition: number,
}

export type Condition = {
	severity: number,
	startedAt: number,
	recovering: boolean,
}

export type Event = { sequence: number, at: number, action: Action, detail: string? }

export type State = {
	lastUpdatedAt: number,
	carrySeconds: number,
	needs: Needs,
	resting: boolean,
	conditions: { [string]: Condition? },
	actionSequence: number,
	lastActions: { [Action]: number? },
	history: { Event },
}

export type Assessment = {
	state: State,
	vitals: Vitals,
	movementFactor: number,
	canWork: boolean,
}

export type Snapshot = { schemaVersion: number, ownerUserId: number, horseId: string, state: State, competitionEfforts: { [string]: string }? }

type Object = { [string]: unknown }
type Food = { satiety: number, energy: number, maxPortions: number, minFitness: number }
type ConditionRule = { symptoms: string, treatment: string, exposureChance: number? }

local MAX_INTEGER = 9_007_199_254_740_991
local VITAL_MAX = 100
local HEALTH_FLOOR = 1
local SCHEMA_VERSION = 1

local DEFAULTS: Config = { tickSeconds = 60, offlineCapSeconds = 3600, needMax = 100, historyLimit = 16 }
local COOLDOWN: { [Action]: number } = {
	feed = 120, water = 60, rest = 60, activity = 60, groom = 90, treat = 180, exposure = 120,
}

local FOODS: { [string]: Food? } = {
	feno = { satiety = 12, energy = 2, maxPortions = 3, minFitness = 0 },
	capim = { satiety = 8, energy = 1, maxPortions = 3, minFitness = 0 },
	racao = { satiety = 15, energy = 4, maxPortions = 2, minFitness = 0 },
	aveia = { satiety = 10, energy = 5, maxPortions = 2, minFitness = 0 },
	cenoura = { satiety = 5, energy = 1, maxPortions = 2, minFitness = 0 },
	maca = { satiety = 6, energy = 1, maxPortions = 2, minFitness = 0 },
	suplemento = { satiety = 4, energy = 4, maxPortions = 1, minFitness = 45 },
}

local WATER: { [string]: { hydration: number, itemId: string? } } = {
	trough = { hydration = 25, itemId = nil :: string? },
	river = { hydration = 20, itemId = nil :: string? },
	container = { hydration = 15, itemId = "porcao_agua" :: string? },
}

local WORK: { [string]: { energy: number, fatigue: number, hydration: number } } = {
	walk = { energy = 4, fatigue = 6, hydration = 3 },
	marcha = { energy = 8, fatigue = 10, hydration = 5 },
	trot = { energy = 11, fatigue = 14, hydration = 7 },
	gallop = { energy = 17, fatigue = 22, hydration = 11 },
}

local CONDITIONS: { [string]: ConditionRule? } = {
	ticks = { symptoms = "Coceira simulada", treatment = "kit_veterinario", exposureChance = 0.30 },
	worms = { symptoms = "Desconforto simulado", treatment = "kit_veterinario", exposureChance = 0.20 },
	injury = { symptoms = "Sensibilidade após esforço", treatment = "kit_veterinario", exposureChance = 0.25 },
	dehydration = { symptoms = "Sede e queda de desempenho", treatment = "water" },
	exhaustion = { symptoms = "Fadiga e esforço limitado", treatment = "rest" },
	hoof = { symptoms = "Desconforto e movimento reduzido", treatment = "hoof_cleaning" },
}

local function integer(value: unknown, min: number, max: number, field: string): number
	assert(type(value) == "number" and value >= min and value <= max and value % 1 == 0, field .. " inválido")
	return value
end

local function object(value: unknown, field: string): Object
	assert(type(value) == "table" and getmetatable(value) == nil, field .. " deve ser uma tabela simples")
	return value :: Object
end

local function historyArray(value: unknown, limit: number): { unknown }
	assert(type(value) == "table" and getmetatable(value) == nil, "history deve ser uma lista simples")
	local count, last = 0, 0
	for key in pairs(value :: { [unknown]: unknown }) do
		last = math.max(last, integer(key, 1, limit, "índice de history"))
		count += 1
	end
	assert(last == count, "history deve ser uma lista contínua")
	return value :: { unknown }
end

local function identifier(value: unknown, field: string): string
	assert(
		type(value) == "string" and #value <= 64 and string.match(value, "^[%w][%w_%-]*$") ~= nil,
		field .. " inválido"
	)
	return value
end

local function action(value: unknown): Action
	assert(
		value == "feed" or value == "water" or value == "rest" or value == "activity"
			or value == "groom" or value == "treat" or value == "exposure",
		"ação inválida"
	)
	return value
end

local function environment(value: unknown): Environment
	if value == nil then
		return "shelter"
	end
	assert(value == "shelter" or value == "pasture" or value == "heat", "ambiente inválido")
	return value
end

local function copyState(state: State): State
	local copy = table.clone(state)
	copy.needs = table.clone(state.needs)
	copy.conditions = {}
	for id, condition in pairs(state.conditions) do
		if condition then
			copy.conditions[id] = table.clone(condition)
		end
	end
	copy.history = {}
	for _, event in ipairs(state.history) do
		table.insert(copy.history, table.clone(event))
	end
	copy.lastActions = table.clone(state.lastActions)
	return copy
end

local function initialState(now: number, max: number): State
	return {
		lastUpdatedAt = now, carrySeconds = 0, resting = true, actionSequence = 0,
		needs = {
			satiety = max, hydration = max, hygiene = max, fitness = math.floor(max * 0.4),
			stress = 0, fatigue = 0, hooves = max, bodyCondition = math.floor(max * 0.7),
		},
		conditions = {}, history = {}, lastActions = {},
	}
end

local function peakSeverity(state: State): number
	local peak = 0
	for _, condition in pairs(state.conditions) do
		if condition then
			peak = math.max(peak, condition.severity)
		end
	end
	return peak
end

local function canWork(state: State, vitals: Vitals, max: number): boolean
	return vitals.health > 20 and vitals.energy > 0 and state.needs.hydration >= max * 0.2
		and state.needs.fatigue < max * 0.85 and peakSeverity(state) < 80
end

local function conditionStep(
	state: State, id: string, at: number, triggered: boolean, readyToRecover: boolean, ramp: number
)
	local condition = state.conditions[id]
	if triggered then
		state.conditions[id] = {
			severity = math.min(100, (if condition then condition.severity else 0) + ramp),
			startedAt = if condition then condition.startedAt else at,
			recovering = false,
		}
	elseif condition and readyToRecover then
		condition.severity -= 4
		condition.recovering = true
		if condition.severity <= 0 then
			state.conditions[id] = nil
		end
	end
end

local function tick(
	state: State, vitals: MutableVitals, env: Environment, at: number, max: number, offline: boolean
)
	local n = state.needs
	n.satiety = math.max(0, n.satiety - 1)
	n.hydration = math.max(0, n.hydration - (if env == "heat" then 3 else 1))
	n.hygiene = math.max(0, n.hygiene - (if env == "shelter" then 1 else 2))
	if env ~= "shelter" then
		n.hooves = math.max(0, n.hooves - 1)
	end

	if state.resting then
		vitals.energy = math.min(VITAL_MAX, vitals.energy + (if n.hydration >= max * 0.2 then 3 else 1))
		n.fatigue = math.max(0, n.fatigue - 4)
		n.stress = math.max(0, n.stress - 2)
	end
	if n.satiety < max * 0.2 then
		n.bodyCondition = math.max(0, n.bodyCondition - 1)
	elseif state.resting and n.satiety >= max * 0.7 and n.bodyCondition < math.floor(max * 0.7) then
		n.bodyCondition += 1
	end

	conditionStep(state, "dehydration", at, n.hydration < max * 0.2, n.hydration >= max * 0.4, 8)
	conditionStep(state, "exhaustion", at, n.fatigue >= max * 0.8, state.resting and n.fatigue <= max * 0.35, 6)
	conditionStep(state, "hoof", at, n.hooves < max * 0.25, n.hooves >= max * 0.55, 4)
	for id, rule in pairs(CONDITIONS) do
		local condition = state.conditions[id]
		if rule and rule.exposureChance and condition then
			conditionStep(state, id, at, not condition.recovering, state.resting, 1)
		end
	end

	local severity = peakSeverity(state)
	local impact = if severity >= 80 then 2 elseif severity >= 30 then 1 else 0
	if impact > 0 then
		if not offline then
			vitals.health = math.max(HEALTH_FLOOR, vitals.health - impact)
		end
	elseif state.resting and n.hydration >= max * 0.4 and n.satiety >= max * 0.4 then
		vitals.health = math.min(VITAL_MAX, math.max(HEALTH_FLOOR, vitals.health) + 1)
	end
end

local function simulate(state: State, vitals: MutableVitals, now: number, env: Environment, config: Config)
	assert(now >= state.lastUpdatedAt, "relógio regressivo")
	local elapsed = now - state.lastUpdatedAt
	local offline = elapsed > config.offlineCapSeconds
	local tickEnvironment = if offline then "shelter" else env
	local seconds = state.carrySeconds + math.min(config.offlineCapSeconds, elapsed)
	local steps = math.floor(seconds / config.tickSeconds)
	state.carrySeconds = seconds % config.tickSeconds
	state.lastUpdatedAt = now
	local lastTick = now - state.carrySeconds
	for index = steps - 1, 0, -1 do
		tick(state, vitals, tickEnvironment, lastTick - index * config.tickSeconds, config.needMax, offline)
	end
end

local function parseState(value: unknown, now: number, cfg: Config): State
	local saved = object(value, "state")
	local updated = integer(saved.lastUpdatedAt, 0, now, "lastUpdatedAt")
	local carry = integer(saved.carrySeconds, 0, math.min(cfg.tickSeconds - 1, updated), "carrySeconds")
	local sequence = integer(saved.actionSequence, 0, MAX_INTEGER, "actionSequence")
	local resting = saved.resting
	assert(type(resting) == "boolean", "resting inválido")
	local needs = object(saved.needs, "needs")
	local max = cfg.needMax

	local state: State = {
		lastUpdatedAt = updated, carrySeconds = carry, resting = resting, actionSequence = sequence,
		needs = {
			satiety = integer(needs.satiety, 0, max, "satiety"),
			hydration = integer(needs.hydration, 0, max, "hydration"),
			hygiene = integer(needs.hygiene, 0, max, "hygiene"),
			fitness = integer(needs.fitness, 0, max, "fitness"),
			stress = integer(needs.stress, 0, max, "stress"),
			fatigue = integer(needs.fatigue, 0, max, "fatigue"),
			hooves = integer(needs.hooves, 0, max, "hooves"),
			bodyCondition = integer(needs.bodyCondition, 0, max, "bodyCondition"),
		},
		conditions = {}, history = {}, lastActions = {},
	}

	for id, value in pairs(object(saved.conditions, "conditions")) do
		assert(type(id) == "string" and CONDITIONS[id], "condição desconhecida")
		local raw = object(value, "condition")
		local recovering = raw.recovering
		assert(type(recovering) == "boolean", "recovering inválido")
		state.conditions[id] = {
			severity = integer(raw.severity, 1, VITAL_MAX, "severity"),
			startedAt = integer(raw.startedAt, 0, updated, "startedAt"),
			recovering = recovering,
		}
	end

	for id, date in pairs(object(saved.lastActions, "lastActions")) do
		state.lastActions[action(id)] = integer(date, 0, updated, "lastActionAt")
	end
	local history = historyArray(saved.history, cfg.historyLimit)
	assert(#history == math.min(sequence, cfg.historyLimit), "histórico incompleto")
	local lastDate = 0
	local mostRecent: { [Action]: number? } = {}
	for index, value in ipairs(history) do
		local raw = object(value, "event")
		local eventSequence = sequence - #history + index
		assert(raw.sequence == eventSequence, "sequência do histórico inválida")
		local at = integer(raw.at, lastDate, updated, "event.at")
		local kind = action(raw.action)
		local previous = mostRecent[kind]
		assert(previous == nil or at - previous >= COOLDOWN[kind], "intervalo do histórico inválido")
		mostRecent[kind] = at
		local detail = if raw.detail == nil then nil else identifier(raw.detail, "detail")
		table.insert(state.history, { sequence = eventSequence, at = at, action = kind, detail = detail })
		lastDate = at
	end
	for kind, last in pairs(state.lastActions) do
		local previous = mostRecent[kind]
		assert(if previous then last == previous else last ~= nil and sequence > #history and last <= state.history[1].at,
			"cooldown inconsistente")
	end
	for kind, last in pairs(mostRecent) do
		assert(state.lastActions[kind] == last, "cooldown ausente")
	end
	return state
end

local function description(id: string): { symptoms: string, treatment: string }?
	local rule = CONDITIONS[id]
	return if rule then { symptoms = rule.symptoms, treatment = rule.treatment } else nil
end

local function new(deps: Dependencies, options: Config?)
	local cfg: Config = table.clone(options or DEFAULTS)
	integer(cfg.tickSeconds, 10, 300, "tickSeconds")
	integer(cfg.offlineCapSeconds, cfg.tickSeconds, 21600, "offlineCapSeconds")
	integer(cfg.needMax, 50, 100, "needMax")
	integer(cfg.historyLimit, 1, 100, "historyLimit")
	local competitionEfforts: { [string]: { [string]: string }? } = {}
	local care: { [string]: State? } = {}

	local function now(): number
		return integer(deps.now(), 0, MAX_INTEGER, "clock")
	end

	local function ownedHorse(owner: number, id: string): HorseView
		integer(owner, 1, MAX_INTEGER, "ownerUserId")
		return assert(deps.getHorse(owner, identifier(id, "horseId")), "cavalo inexistente ou de outro proprietário")
	end

	local function stateFor(id: string): State
		return assert(care[id], "cuidados não inicializados")
	end

	local function assess(state: State, vitals: Vitals): Assessment
		return {
			state = copyState(state),
			vitals = { health = vitals.health, energy = vitals.energy, trust = vitals.trust },
			movementFactor = math.max(0.25, 1 - peakSeverity(state) / 200 - state.needs.fatigue / cfg.needMax * 0.25),
			canWork = canWork(state, vitals, cfg.needMax),
		}
	end

	local function create(owner: number, horseId: string): Assessment
		local horse = ownedHorse(owner, horseId)
		assert(care[horseId] == nil, "cuidados já inicializados")
		local state = initialState(now(), cfg.needMax)
		care[horseId] = state
		return assess(state, horse.state)
	end

	local function getBodyCondition(owner: number, horseId: string): number?
		ownedHorse(owner, horseId)
		local state = care[horseId]
		return if state then state.needs.bodyCondition / cfg.needMax * 100 else nil
	end

	local function get(owner: number, horseId: string): Assessment
		local horse = ownedHorse(owner, horseId)
		return assess(stateFor(horseId), horse.state)
	end

	local function commit(
		owner: number, id: string, horse: HorseView, state: State, vitals: MutableVitals, consume: Consume?
	): Assessment
		local assessment = assess(state, vitals)
		deps.commitCareVitals(owner, id, horse.state, vitals, consume)
		care[id] = state
		return assessment
	end

	local function advance(owner: number, horseId: string, setting: string?): Assessment
		local horse = ownedHorse(owner, horseId)
		local original = stateFor(horseId)
		local at, env = now(), environment(setting)
		if at == original.lastUpdatedAt then
			return assess(original, horse.state)
		end
		local state = copyState(original)
		local vitals = { health = horse.state.health, energy = horse.state.energy, trust = horse.state.trust }
		simulate(state, vitals, at, env, cfg)
		return commit(owner, horseId, horse, state, vitals, nil)
	end

	local function previewTraining(owner: number, id: string, at: number, setting: string?)
		local horse = ownedHorse(owner, id)
		local state = copyState(stateFor(id))
		integer(at, state.lastUpdatedAt, now(), "instante de treino")
		local vitals = { health = horse.state.health, energy = horse.state.energy, trust = horse.state.trust }
		simulate(state, vitals, at, environment(setting), cfg)
		local needs, scale = state.needs, 100 / cfg.needMax
		return {
			health = vitals.health, energy = vitals.energy, trust = vitals.trust,
			hydration = needs.hydration * scale, satiety = needs.satiety * scale, fatigue = needs.fatigue * scale,
			stress = needs.stress * scale, bodyCondition = needs.bodyCondition * scale, hooves = needs.hooves * scale,
			fitness = needs.fitness * scale, severity = peakSeverity(state),
		}
	end

	local function applyTraining(
		owner: number, id: string, at: number, setting: string?, load: TrainingLoad,
		previousReward: number, sequence: number, gain: number
	)
		local publish = assert(deps.commitTraining, "registro de treino indisponível")
		local horse = ownedHorse(owner, id)
		local state = copyState(stateFor(id))
		integer(at, state.lastUpdatedAt, now(), "instante de treino")
		local vitals = { health = horse.state.health, energy = horse.state.energy, trust = horse.state.trust }
		simulate(state, vitals, at, environment(setting), cfg)
		local energy = integer(load.energy, 0, vitals.energy, "energia de treino")
		local n, max = state.needs, cfg.needMax
		local function scaled(value: number, label: string): number
			return math.floor(integer(value, 0, 100, label) * max / 100)
		end
		n.fatigue = math.min(max, n.fatigue + scaled(load.fatigue, "fadiga de treino"))
		n.stress = math.min(max, n.stress + scaled(load.stress, "estresse de treino"))
		n.fitness = math.min(max, n.fitness + scaled(load.fitness, "condicionamento de treino"))
		vitals.energy -= energy
		vitals.trust = math.min(VITAL_MAX, vitals.trust + integer(load.trust, 0, 100, "confiança de treino"))
		if energy > 0 then
			state.resting = false
		end
		publish(owner, id, horse.state, vitals, previousReward, sequence, gain)
		care[id] = state
	end

	local function consumption(owner: number, itemId: string, amount: number, stock: Stock?): Consume
		local source = stock or deps
		assert(source.has(owner, itemId, amount), "item indisponível")
		return function()
			source.remove(owner, itemId, amount)
		end
	end

	local function groom(owner: number, request: Object, needs: Needs): (string, Consume?)
		local max = cfg.needMax
		local method = request.method
		if method == "brush" then
			local tool = deps.getIndividual(owner, identifier(request.instanceId, "instanceId"))
			assert(tool and tool.itemId == "escova_macia" and (tool.durability or 0) > 0, "escova indisponível")
			needs.hygiene = math.min(max, needs.hygiene + 20)
			needs.stress = math.max(0, needs.stress - 5)
			return method, nil
		elseif method == "hoof_cleaning" then
			assert(deps.has(owner, "limpador_casco", 1), "limpador de casco indisponível")
			needs.hooves = math.min(max, needs.hooves + 25)
			return method, nil
		elseif method == "bath" or method == "wipe" then
			local consume = consumption(owner, if method == "bath" then "porcao_agua" else "pano_limpeza", 1)
			needs.hygiene = math.min(max, needs.hygiene + (if method == "bath" then 30 else 12))
			return method, consume
		end
		error("método de higiene inválido")
	end

	local function applyAction(
		owner: number, kind: Action, request: Object, state: State, vitals: MutableVitals, at: number, env: Environment, stock: Stock?
	): (string?, Consume?)
		local n, max = state.needs, cfg.needMax
		if kind == "feed" then
			local id = identifier(request.itemId, "itemId")
			local food = assert(FOODS[id], "alimento incompatível")
			local amount = integer(request.amount, 1, food.maxPortions, "amount")
			assert(n.fitness >= max * food.minFitness / 100, "alimento restrito pelo condicionamento")
			assert(n.satiety < max, "saciedade completa")
			local consume = consumption(owner, id, amount, stock)
			n.satiety = math.min(max, n.satiety + food.satiety * amount)
			vitals.energy = math.min(VITAL_MAX, vitals.energy + food.energy * amount)
			return id, consume
		elseif kind == "water" then
			local source = request.source
			assert(source == "trough" or source == "river" or source == "container", "fonte de água inválida")
			assert(n.hydration < max, "hidratação completa")
			local water = WATER[source]
			local consume = if water.itemId then consumption(owner, water.itemId, 1, stock) else nil
			n.hydration = math.min(max, n.hydration + water.hydration)
			return source, consume
		elseif kind == "rest" then
			state.resting = true
			return nil, nil
		elseif kind == "activity" then
			local activity = request.activity
			assert(activity == "walk" or activity == "marcha" or activity == "trot" or activity == "gallop",
				"atividade inválida")
			local work = WORK[activity]
			assert(canWork(state, vitals, max) and vitals.energy >= work.energy, "cavalo sem condição para atividade")
			state.resting = false
			vitals.energy -= work.energy
			n.fatigue = math.min(max, n.fatigue + work.fatigue)
			n.hydration = math.max(0, n.hydration - work.hydration)
			n.hygiene = math.max(0, n.hygiene - 2)
			n.hooves = math.max(0, n.hooves - 1)
			n.stress = math.min(max, n.stress + 2)
			n.fitness = math.min(max, n.fitness + 1)
			return activity, nil
		elseif kind == "groom" then
			local method, consume = groom(owner, request, n)
			vitals.trust = math.min(VITAL_MAX, vitals.trust + 1)
			return method, consume
		elseif kind == "treat" then
			local id = identifier(request.conditionId, "conditionId")
			local condition = assert(state.conditions[id], "condição inativa")
			local rule = assert(CONDITIONS[id])
			assert(rule.treatment == "kit_veterinario", "condição requer outro tipo de cuidado")
			assert(not condition.recovering, "condição já em recuperação")
			local consume = consumption(owner, rule.treatment, 1)
			condition.recovering = true
			return id, consume
		end

		local id = identifier(request.conditionId, "conditionId")
		local rule = assert(CONDITIONS[id], "condição desconhecida")
		local chance = assert(rule.exposureChance, "condição depende das necessidades")
		assert(state.conditions[id] == nil, "condição já ativa")
		local roll = deps.random()
		assert(type(roll) == "number" and roll >= 0 and roll < 1, "aleatoriedade inválida")
		local multiplier = if env == "shelter" then 0.25 else 1
		if roll < chance * multiplier then
			state.conditions[id] = { severity = 8, startedAt = at, recovering = false }
		end
		return id, nil
	end

	local function act(owner: number, horseId: string, raw: unknown, setting: string?, stock: Stock?): Assessment
		local horse = ownedHorse(owner, horseId)
		local original = stateFor(horseId)
		local request = object(raw, "request")
		local kind = action(request.kind)
		assert(not stock or kind == "feed" or kind == "water", "estoque externo apenas para alimento e água")
		local sequence = integer(request.sequence, 1, MAX_INTEGER, "sequence")
		assert(sequence == original.actionSequence + 1, "sequência repetida ou fora de ordem")
		local at, env = now(), environment(setting)
		assert(at >= original.lastUpdatedAt, "relógio regressivo")
		local previous = original.lastActions[kind]
		assert(previous == nil or at - previous >= COOLDOWN[kind], "ação em intervalo de espera")

		local state = copyState(original)
		local vitals = { health = horse.state.health, energy = horse.state.energy, trust = horse.state.trust }
		simulate(state, vitals, at, env, cfg)
		local detail, consume = applyAction(owner, kind, request, state, vitals, at, env, stock)
		state.actionSequence = sequence
		state.lastActions[kind] = at
		table.insert(state.history, { sequence = sequence, at = at, action = kind, detail = detail })
		if #state.history > cfg.historyLimit then
			table.remove(state.history, 1)
		end
		return commit(owner, horseId, horse, state, vitals, consume)
	end

	local function applyCompetition(owner: number, horseId: string, event: string, energy: number, fatigue: number)
		identifier(event, "evento")
		integer(energy, 1, 22, "energia de prova")
		integer(fatigue, 1, 18, "fadiga de prova")
		local horse = ownedHorse(owner, horseId)
		local receipts = competitionEfforts[horseId] or {}
		local fingerprint = string.format("%d_%d", energy, fatigue)
		local previous = receipts[event]
		if previous then
			assert(previous == fingerprint, "esforço divergente da competição")
			return
		end
		local state = copyState(stateFor(horseId))
		local vitals = { health = horse.state.health, energy = horse.state.energy, trust = horse.state.trust }
		simulate(state, vitals, now(), "shelter", cfg)
		vitals.energy = math.max(0, vitals.energy - energy)
		state.needs.fatigue = math.min(cfg.needMax, state.needs.fatigue + math.floor(fatigue * cfg.needMax / 100))
		state.resting = false
		commit(owner, horseId, horse, state, vitals, nil)
		receipts[event] = fingerprint
		competitionEfforts[horseId] = receipts
	end

	local function snapshot(owner: number, horseId: string): Snapshot
		ownedHorse(owner, horseId)
		local receipts = competitionEfforts[horseId]
		return { schemaVersion = SCHEMA_VERSION, ownerUserId = owner, horseId = horseId, state = copyState(stateFor(horseId)),
			competitionEfforts = if receipts then table.clone(receipts) else nil }
	end

	local function restore(owner: number, horseId: string, value: unknown): Assessment
		local horse = ownedHorse(owner, horseId)
		assert(care[horseId] == nil, "cuidados já inicializados")
		local saved = object(value, "snapshot")
		assert(saved.schemaVersion == SCHEMA_VERSION, "schemaVersion não suportada")
		assert(saved.ownerUserId == owner and saved.horseId == horseId, "identidade do snapshot inválida")
		local state = parseState(saved.state, now(), cfg)
		if saved.competitionEfforts ~= nil then
			local receipts: { [string]: string } = {}
			for id, value in pairs(object(saved.competitionEfforts, "esforços de competição")) do
				assert(type(value) == "string", "recibo de esforço inválido")
				local energy, fatigue = string.match(value, "^(%d+)_(%d+)$")
				local e = integer(tonumber(energy), 1, 22, "energia de prova")
				local f = integer(tonumber(fatigue), 1, 18, "fadiga de prova")
				assert(value == string.format("%d_%d", e, f), "recibo de esforço inválido")
				receipts[identifier(id, "evento")] = value
			end
			competitionEfforts[horseId] = receipts
		end
		care[horseId] = state
		return assess(state, horse.state)
	end

	return table.freeze({
		create = create, get = get, getBodyCondition = getBodyCondition, advance = advance, act = act, snapshot = snapshot, restore = restore, previewTraining = previewTraining, applyTraining = applyTraining,
		applyCompetition = applyCompetition,
	})
end

return table.freeze({ new = new, describeCondition = description })
