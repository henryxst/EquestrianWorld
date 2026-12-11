--!strict

type Sex = "mare" | "stallion"
type Origin = "simulated_founder" | "server_assigned" | "offspring"
type Profile = {
	read name: string,
	read breedId: string,
	read sex: Sex,
	read bornAt: number,
	read coatId: string,
	read markings: { string },
	read heightCm: number,
	read weightKg: number,
	read temperamentId: string,
	read attributes: { read speed: number, read endurance: number, read agility: number },
	read sireId: string?,
	read damId: string?,
}
type Horse = {
	read id: string,
	read birthId: string?,
	read profile: Profile,
	read state: { read health: number },
}

type Genetics<G> = {
	read validate: (unknown) -> G,
	read phenotype: (G) -> string,
	read founder: (string, number, number) -> G,
	read cross: (G, G, () -> number, number) -> G,
	read canInherit: (G, G, G, number) -> boolean,
	read size: (G) -> (number, number),
	read roll: (() -> number) -> number,
}

export type Dependencies<G> = {
	read now: () -> number,
	read random: () -> number,
	read generateId: () -> string,
	read get: (number, string) -> Horse?,
	read find: ((string) -> Horse?)?,
	read historical: ((number, string) -> Horse?)?,
	read historicalBirth: ((number, string) -> Horse?)?,
	read listIds: (number) -> { string },
	read getBirth: (number, string) -> Horse?,
	read createFoal: (number, string, Profile) -> Horse,
	read canReserveBirth: ((number) -> boolean)?,
	read reserveBirth: ((number, string) -> ())?,
	read retainBirth: ((number, string) -> ())?,
	read getBodyCondition: (number, string) -> number?,
	read allowsCoat: (string, string) -> boolean,
	read genetics: Genetics<G>,
}

export type Config = {
	newbornAge: number,
	foalAge: number,
	adultAge: number,
	seniorAge: number,
	cycleSeconds: number,
	receptiveSeconds: number,
	cycleVariationSeconds: number,
	gestationSeconds: number,
	recoverySeconds: number,
	attemptCooldown: number,
	relatedDepth: number,
	fertility: number,
	spread: number,
	minHealth: number,
	minBodyCondition: number,
}

type Object = { [string]: unknown }
type Parents = { sireId: string?, damId: string? }
type Graph = { [string]: Parents? }
type Distances = { [string]: number? }
type Entry<G> = { read origin: Origin, read genome: G }
type Pregnancy<G> = {
	read id: string, read sireId: string, read mareId: string, read startedAt: number, read dueAt: number,
	read sex: Sex, read genome: G,
}
type Attempt = {
	read sireId: string, read mareId: string, read at: number, read sequence: number, read pregnancyId: string?,
}
type State<G> = {
	at: number,
	founders: { [string]: Entry<G>? },
	pregnancies: { [string]: Pregnancy<G>? },
	attempts: { Attempt },
	latestMare: { [string]: Attempt? },
	latestSire: { [string]: Attempt? },
	lastPregnancy: { [string]: Pregnancy<G>? },
}

local MAX_INT = 9_007_199_254_740_991
local DAY = 86_400
local VERSION = 1
local DEFAULTS: Config = {
	newbornAge = 6 * 3600, foalAge = DAY, adultAge = 3 * DAY, seniorAge = 30 * DAY,
	cycleSeconds = 8 * 3600, receptiveSeconds = 2 * 3600, cycleVariationSeconds = 1800,
	gestationSeconds = 2 * DAY, recoverySeconds = 8 * 3600, attemptCooldown = 3600,
	relatedDepth = 2, fertility = 0.8, spread = 6, minHealth = 70, minBodyCondition = 55,
}

local function integer(value: unknown, min: number, max: number, field: string): number
	assert(type(value) == "number" and value >= min and value <= max and value % 1 == 0, field .. " inválido")
	return value
end

local function identifier(value: unknown, field: string): string
	assert(type(value) == "string" and #value <= 64 and string.match(value, "^[%w][%w_%-]*$") ~= nil,
		field .. " inválido")
	return value
end

local function object(value: unknown, field: string): Object
	assert(type(value) == "table" and getmetatable(value) == nil, field .. " deve ser uma tabela simples")
	return value :: Object
end

local function array(value: unknown): { unknown }
	assert(type(value) == "table" and getmetatable(value) == nil, "histórico inválido")
	local count, last = 0, 0
	for index in pairs(value :: { [unknown]: unknown }) do
		last = math.max(last, integer(index, 1, MAX_INT, "índice"))
		count += 1
	end
	assert(last == count, "histórico descontínuo")
	return value :: { unknown }
end

local function empty<G>(): State<G>
	return { at = 0, founders = {}, pregnancies = {}, attempts = {}, latestMare = {}, latestSire = {}, lastPregnancy = {} }
end

local function checkGraph(graph: Graph)
	local marks: { [string]: number? } = {}
	for id in pairs(graph) do
		local stack = { { id = id, leaving = false } }
		while #stack > 0 do
			local step = assert(table.remove(stack))
			local parents = graph[step.id]
			if step.leaving then
				marks[step.id] = 2
			elseif parents and marks[step.id] ~= 2 then
				assert(marks[step.id] ~= 1, "ciclo inválido na linhagem")
				marks[step.id] = 1
				table.insert(stack, { id = step.id, leaving = true })
				if parents.sireId then table.insert(stack, { id = parents.sireId, leaving = false }) end
				if parents.damId then table.insert(stack, { id = parents.damId, leaving = false }) end
			end
		end
	end
end

local function ancestors(graph: Graph, id: string): Distances
	local result: Distances = {}
	local queue = { { id = id, depth = 0 } }
	local index = 1
	while index <= #queue do
		local step = queue[index]
		local parents = graph[step.id]
		if parents then
			for _, parent in ipairs({ parents.sireId or "", parents.damId or "" }) do
				if parent ~= "" and result[parent] == nil then
					result[parent] = step.depth + 1
					table.insert(queue, { id = parent, depth = step.depth + 1 })
				end
			end
		end
		index += 1
	end
	return result
end

local function related(graph: Graph, sireId: string, mareId: string, depth: number): boolean
	local sire, mare = ancestors(graph, sireId), ancestors(graph, mareId)
	if sire[mareId] or mare[sireId] then
		return true
	end
	for id, generation in pairs(sire) do
		local maternal = mare[id]
		if generation and maternal and generation <= depth and maternal <= depth then
			return true
		end
	end
	return false
end

local function limits(options: Config?): Config
	local cfg = table.clone(options or DEFAULTS)
	integer(cfg.newbornAge, 1, DAY * 30, "newbornAge")
	integer(cfg.foalAge, cfg.newbornAge + 1, DAY * 90, "foalAge")
	integer(cfg.adultAge, cfg.foalAge + 1, DAY * 365, "adultAge")
	integer(cfg.seniorAge, cfg.adultAge + 1, DAY * 3650, "seniorAge")
	integer(cfg.cycleSeconds, 2, DAY * 365, "cycleSeconds")
	integer(cfg.receptiveSeconds, 1, cfg.cycleSeconds - 1, "receptiveSeconds")
	integer(cfg.cycleVariationSeconds, 0, DAY, "cycleVariationSeconds")
	integer(cfg.gestationSeconds, 1, DAY * 365, "gestationSeconds")
	integer(cfg.recoverySeconds, 1, DAY * 365, "recoverySeconds")
	integer(cfg.attemptCooldown, 1, DAY * 365, "attemptCooldown")
	integer(cfg.relatedDepth, 1, 8, "relatedDepth")
	integer(cfg.spread, 0, 20, "spread")
	integer(cfg.minHealth, 1, 100, "minHealth")
	integer(cfg.minBodyCondition, 1, 100, "minBodyCondition")
	assert(cfg.fertility >= 0 and cfg.fertility <= 1, "fertility inválida")
	return cfg
end

local function newbornSize<G>(genetics: Genetics<G>, genome: G): (number, number)
	local height, weight = genetics.size(genome)
	return math.round(height * 0.60), math.round(weight * 0.11)
end

local function record<G>(state: State<G>, attempt: Attempt, pregnancy: Pregnancy<G>?)
	table.insert(state.attempts, attempt)
	state.latestMare[attempt.mareId] = attempt
	state.latestSire[attempt.sireId] = attempt
	if pregnancy then
		state.pregnancies[pregnancy.id] = pregnancy
		state.lastPregnancy[attempt.mareId] = pregnancy
	end
end

local function new<G>(deps: Dependencies<G>, options: Config?)
	local cfg = limits(options)
	local genetics = deps.genetics
	local owners: { [number]: State<G>? } = {}
	local pregnancyOwners: { [string]: number? } = {}

	local function stateFor(owner: number): State<G>
		integer(owner, 1, MAX_INT, "ownerUserId")
		local state = owners[owner]
		if state then return state end
		local fresh: State<G> = empty()
		owners[owner] = fresh
		return fresh
	end

	local function clock(state: State<G>): number
		return integer(deps.now(), state.at, MAX_INT, "relógio regressivo ou inválido")
	end

	local function horseFor(owner: number, id: string): Horse
		integer(owner, 1, MAX_INT, "ownerUserId")
		return assert(deps.get(owner, identifier(id, "horseId")), "cavalo inexistente ou de outro proprietário")
	end

	local function historical(owner: number, id: string): Horse
		return if deps.historical then assert(deps.historical(owner, id), "cavalo fora do histórico do plantel")
			else horseFor(owner, id)
	end

	local function expand(graph: Graph, roots: { string }, lookup: (string) -> Horse?)
		local pending = table.clone(roots)
		local checked: { [string]: boolean } = {}
		while #pending > 0 do
			local id = assert(table.remove(pending))
			if not checked[id] then
				checked[id] = true
				local horse = lookup(id)
				if horse then
					local p = horse.profile
					graph[id] = { sireId = p.sireId, damId = p.damId }
					if p.sireId then table.insert(pending, p.sireId) end
					if p.damId then table.insert(pending, p.damId) end
				end
			end
		end
		checkGraph(graph)
	end

	local function graphFor(owner: number): Graph
		local graph: Graph = {}
		expand(graph, deps.listIds(owner), deps.find or function(id) return deps.get(owner, id) end)
		return graph
	end

	local function entry(state: State<G>, horse: Horse): Entry<G>?
		local portable = state.founders[horse.id]
		if portable then return portable end
		if horse.birthId then
			local pregnancy = assert(state.pregnancies[horse.birthId], "gestação do potro ausente")
			return table.freeze({ origin = "offspring" :: "offspring", genome = pregnancy.genome })
		end
		return nil
	end

	local function enroll(owner: number, id: string, assignment: unknown?): Entry<G>
		local horse, state = horseFor(owner, id), stateFor(owner)
		local at = clock(state)
		assert(not horse.birthId, "potro já tem genética de nascimento")
		assert(not state.founders[id], "genética já cadastrada")
		local p = horse.profile
		local genome = if assignment == nil then genetics.founder(p.coatId, p.heightCm, p.weightKg)
			else genetics.validate(assignment)
		local coat = genetics.phenotype(genome)
		assert(coat == p.coatId and deps.allowsCoat(p.breedId, coat), "pelagem incompatível com cadastro ou raça")
		local registered: Entry<G> = table.freeze({
			origin = (if assignment == nil then "simulated_founder" else "server_assigned") :: Origin,
			genome = genome,
		})
		state.founders[id] = registered
		state.at = at
		return registered
	end

	local function genomeFor(owner: number, id: string): Entry<G>?
		return entry(stateFor(owner), horseFor(owner, id))
	end

	local function growthAt(state: State<G>, horse: Horse, at: number, body: number?)
		local age = integer(at - horse.profile.bornAt, 0, MAX_INT, "idade")
		local registered = entry(state, horse)
		local adultHeight, adultWeight = horse.profile.heightCm, horse.profile.weightKg
		if registered then adultHeight, adultWeight = genetics.size(registered.genome) end
		local condition = body or 70
		local nutrition = math.min(1, 0.65 + 0.005 * condition)
		-- Past maturity a low condition can reduce mass and eligibility, but never height.
		local development = math.clamp(age / cfg.adultAge * nutrition, 0, 1)
		local skeletal = math.clamp(age / cfg.adultAge, 0, 1)
		local stage = if age < cfg.newbornAge then "newborn" elseif age < cfg.foalAge then "foal"
			elseif age < cfg.adultAge then "young" elseif age < cfg.seniorAge then "adult" else "senior"
		local fit = body ~= nil and body >= cfg.minBodyCondition and horse.state.health >= cfg.minHealth
		local mature = age >= cfg.adultAge and development >= 0.90
		return {
			ageSeconds = age, stage = stage, development = development, mature = mature,
			heightCm = math.round(adultHeight * (0.60 + 0.40 * skeletal)),
			weightKg = math.round(adultWeight * (0.11 + 0.89 * development)),
			canTrain = fit and age >= cfg.foalAge and development >= 0.40,
			canRide = fit and mature,
			canBreed = fit and mature and age < cfg.seniorAge,
		}
	end

	local function growth(owner: number, id: string)
		local horse, state = horseFor(owner, id), stateFor(owner)
		local at = clock(state)
		local result = growthAt(state, horse, at, deps.getBodyCondition(owner, id))
		state.at = at
		return result
	end

	local function registeredBirth(owner: number, pregnancy: Pregnancy<G>, at: number): Horse?
		local foal = (deps.historicalBirth or deps.getBirth)(owner, pregnancy.id)
		if foal then
			local p = foal.profile
			local mare = historical(owner, pregnancy.mareId)
			local height, weight = newbornSize(genetics, pregnancy.genome)
			assert(foal.birthId == pregnancy.id and p.sireId == pregnancy.sireId and p.damId == pregnancy.mareId
				and p.coatId == genetics.phenotype(pregnancy.genome) and p.sex == pregnancy.sex
				and p.breedId == mare.profile.breedId and p.bornAt >= pregnancy.dueAt and p.bornAt <= at
				and p.heightCm == height and p.weightKg == weight, "nascimento incompatível com gestação")
		end
		return foal
	end

	local function cycleAt(owner: number, state: State<G>, mare: Horse, at: number)
		assert(mare.profile.sex == "mare", "ciclo requer égua")
		local readyAt = integer(mare.profile.bornAt + cfg.adultAge, 0, MAX_INT, "época de maturidade")
		local latest = state.lastPregnancy[mare.id]
		if latest then
			local foal = registeredBirth(owner, latest, at)
			if not foal then
				return { phase = if at >= latest.dueAt then "due" else "pregnant", nextReceptiveAt = nil :: number? }
			end
			readyAt = integer(foal.profile.bornAt + cfg.recoverySeconds, 0, MAX_INT, "fim do repouso")
		end
		if at < readyAt then
			return { phase = if latest then "recovery" else "immature", nextReceptiveAt = readyAt }
		end
		local variation = 0
		for i = 1, #mare.id do
			variation = (variation * 31 + string.byte(mare.id, i)) % (cfg.cycleVariationSeconds + 1)
		end
		local length = cfg.cycleSeconds + variation
		local phase = (at - readyAt) % length
		local receptive = phase < cfg.receptiveSeconds
		return { phase = if receptive then "receptive" else "between_cycles",
			nextReceptiveAt = if receptive then at else integer(at + length - phase, at, MAX_INT, "próximo ciclo") }
	end

	local function cycle(owner: number, mareId: string)
		local state, mare = stateFor(owner), horseFor(owner, mareId)
		local at = clock(state)
		local result = cycleAt(owner, state, mare, at)
		state.at = at
		return result
	end

	local function parents(owner: number, sireId: string, mareId: string, archive: boolean?): (Horse, Horse)
		local lookup = if archive then historical else horseFor
		local sire, mare = lookup(owner, sireId), lookup(owner, mareId)
		assert(sire.profile.sex == "stallion" and mare.profile.sex == "mare", "sexos incompatíveis")
		assert(sire.profile.breedId == mare.profile.breedId, "cruzamento entre raças fora do piloto")
		return sire, mare
	end

	local function requireAttempt(state: State<G>, sireId: string, mareId: string, seq: number, at: number)
		local previous = state.latestMare[mareId]
		local sirePrevious = state.latestSire[sireId]
		assert(seq == (if previous then previous.sequence + 1 else 1), "sequência repetida ou fora de ordem")
		assert((not previous or at - previous.at >= cfg.attemptCooldown)
			and (not sirePrevious or at - sirePrevious.at >= cfg.attemptCooldown), "intervalo de cobertura")
	end

	local function eligibilityAt(owner: number, state: State<G>, sire: Horse, mare: Horse, at: number)
		local sireBody = deps.getBodyCondition(owner, sire.id)
		local mareBody = deps.getBodyCondition(owner, mare.id)
		assert(growthAt(state, sire, at, sireBody).canBreed and growthAt(state, mare, at, mareBody).canBreed,
			"maturidade, idade, saúde ou condição corporal incompatível")
		assert(cycleAt(owner, state, mare, at).phase == "receptive", "égua fora da janela receptiva")
		assert(not related(graphFor(owner), sire.id, mare.id, cfg.relatedDepth), "parentesco proibido")
		assert(entry(state, sire) and entry(state, mare), "genética dos progenitores ausente")
		local body = math.min(sireBody or 0, mareBody or 0)
		return cfg.fertility * (0.5 + body / 200)
	end

	local function eligibility(owner: number, sireId: string, mareId: string)
		local state = stateFor(owner)
		local sire, mare = parents(owner, sireId, mareId)
		local at = clock(state)
		local previous = state.latestMare[mareId]
		requireAttempt(state, sireId, mareId, if previous then previous.sequence + 1 else 1, at)
		local chance = eligibilityAt(owner, state, sire, mare, at)
		state.at = at
		return { fertility = chance, receptive = true }
	end

	local function attempt(owner: number, sireId: string, mareId: string, sequence: number): Attempt
		local state = stateFor(owner)
		local sire, mare = parents(owner, sireId, mareId)
		local at = clock(state)
		integer(sequence, 1, MAX_INT, "sequence")
		requireAttempt(state, sireId, mareId, sequence, at)
		local chance = eligibilityAt(owner, state, sire, mare, at)
		if deps.canReserveBirth then assert(deps.canReserveBirth(owner), "plantel sem capacidade para parto") end
		local pregnancy: Pregnancy<G>? = nil
		if genetics.roll(deps.random) < chance then
			local id = identifier(deps.generateId(), "pregnancyId")
			assert(not pregnancyOwners[id] and not deps.getBirth(owner, id), "gestação duplicada")
			local genome = genetics.cross(assert(entry(state, sire)).genome, assert(entry(state, mare)).genome,
				deps.random, cfg.spread)
			assert(deps.allowsCoat(mare.profile.breedId, genetics.phenotype(genome)), "pelagem fora da configuração racial")
			local sex: Sex = if genetics.roll(deps.random) < 0.5 then "mare" else "stallion"
			pregnancy = table.freeze({
				id = id, sireId = sireId, mareId = mareId, startedAt = at,
				dueAt = integer(at + cfg.gestationSeconds, at, MAX_INT, "dueAt"), sex = sex, genome = genome,
			})
		end
		local result: Attempt = table.freeze({
			sireId = sireId, mareId = mareId, at = at, sequence = sequence,
			pregnancyId = if pregnancy then pregnancy.id else nil,
		})
		if pregnancy and deps.reserveBirth then deps.reserveBirth(owner, pregnancy.id) end
		record(state, result, pregnancy)
		if pregnancy then pregnancyOwners[pregnancy.id] = owner end
		state.at = at
		return result
	end

	local function pregnancyFor(owner: number, id: string): (State<G>, Pregnancy<G>, number)
		local state = stateFor(owner)
		local archive = assert(pregnancyOwners[identifier(id, "pregnancyId")], "gestação inexistente")
		local record = assert(stateFor(archive).pregnancies[id])
		assert(deps.get(owner, record.mareId), "gestação inexistente")
		return state, record, archive
	end

	local function getPregnancy(owner: number, id: string)
		local state, pregnancy, archive = pregnancyFor(owner, id)
		local at = clock(state)
		local foal = registeredBirth(archive, pregnancy, at)
		state.at = at
		return {
			pregnancy = pregnancy, progress = math.clamp((at - pregnancy.startedAt) / cfg.gestationSeconds, 0, 1),
			status = if foal then "born" elseif at >= pregnancy.dueAt then "due" else "gestating",
			foalId = if foal then foal.id else nil,
			care = "Acompanhar saúde e condição corporal da égua.",
		}
	end

	local function birth(owner: number, id: string): Horse
		local state, pregnancy, archive = pregnancyFor(owner, id)
		local at = clock(state)
		local existing = registeredBirth(archive, pregnancy, at)
		if existing then
			state.at = at
			return existing
		end
		assert(at >= pregnancy.dueAt, "gestação ainda em andamento")
		local mare = horseFor(owner, pregnancy.mareId)
		local height, weight = newbornSize(genetics, pregnancy.genome)
		local foal = deps.createFoal(owner, id, {
			name = if pregnancy.sex == "mare" then "Potra" else "Potro",
			breedId = mare.profile.breedId, sex = pregnancy.sex, bornAt = at,
			coatId = genetics.phenotype(pregnancy.genome), markings = {}, heightCm = height, weightKg = weight,
			temperamentId = "indefinido", attributes = { speed = 0, endurance = 0, agility = 0 },
			sireId = pregnancy.sireId, damId = pregnancy.mareId,
		})
		state.at = at
		return foal
	end

	local function pedigree(owner: number, id: string)
		local horse = horseFor(owner, id)
		local graph = graphFor(owner)
		local upstream = ancestors(graph, id)
		local downstream: Distances = {}
		for _, candidate in ipairs(deps.listIds(owner)) do
			local depth = ancestors(graph, candidate)[id]
			if depth then downstream[candidate] = depth end
		end
		return { sireId = horse.profile.sireId, damId = horse.profile.damId, ancestors = upstream, descendants = downstream }
	end

	local function history(owner: number, mareId: string): { Attempt }
		assert(horseFor(owner, mareId).profile.sex == "mare", "histórico requer égua")
		local result: { Attempt } = {}
		for _, archive in pairs(owners) do
			if archive then
				for _, item in ipairs(archive.attempts) do
					if item.mareId == mareId then table.insert(result, item) end
				end
			end
		end
		table.sort(result, function(left: Attempt, right: Attempt) return left.at < right.at end)
		return result
	end

	local function assertTransferable(from: number, id: string)
		horseFor(from, id)
		local seller = stateFor(from)
		local at = clock(seller)
		for _, pregnancy in pairs(seller.pregnancies) do
			if pregnancy and (pregnancy.sireId == id or pregnancy.mareId == id) then
				local foal = registeredBirth(from, pregnancy, at)
				assert(foal, "gestação ativa impede a venda")
				if pregnancy.mareId == id then
					assert(at - foal.profile.bornAt >= cfg.recoverySeconds, "recuperação reprodutiva impede a venda")
				end
			end
		end
		local last = seller.latestMare[id] or seller.latestSire[id]
		assert(not last or at - last.at >= cfg.attemptCooldown, "intervalo reprodutivo impede a venda")
	end

	local function prepareTransfer(from: number, to: number, id: string): () -> ()
		assertTransferable(from, id)
		local horse = horseFor(from, id)
		local seller, buyer = stateFor(from), stateFor(to)
		local at = clock(seller)
		assert(at >= buyer.at, "relógio de transferência incompatível")
		local portable = entry(seller, horse)
		return function()
			if portable then buyer.founders[id] = portable end
			seller.at, buyer.at = at, at
		end
	end

	local function snapshot(owner: number)
		local state = stateFor(owner)
		local at = clock(state)
		state.at = at
		return {
			schemaVersion = VERSION, ownerUserId = owner, observedAt = at, attempts = table.clone(state.attempts),
			founders = table.clone(state.founders), pregnancies = table.clone(state.pregnancies),
		}
	end

	local function restore(owner: number, raw: unknown)
		integer(owner, 1, MAX_INT, "ownerUserId")
		local current = owners[owner]
		assert(current == nil or (next(current.founders) == nil and #current.attempts == 0), "reprodução já inicializada")
		local saved = object(raw, "snapshot")
		assert(saved.schemaVersion == VERSION and saved.ownerUserId == owner, "versão ou proprietário do snapshot inválido")
		local now = clock(current or empty())
		local state: State<G> = empty()
		state.at = integer(saved.observedAt, 0, now, "observedAt")
		local graph = graphFor(owner)

		for id, value in pairs(object(saved.founders, "founders")) do
			local horse = historical(owner, id)
			local item = object(value, "founder")
			local origin = item.origin
			assert(if horse.birthId then origin == "offspring" else origin == "simulated_founder" or origin == "server_assigned",
				"origem genética inválida")
			local genome = genetics.validate(item.genome)
			local coat = genetics.phenotype(genome)
			assert(coat == horse.profile.coatId and deps.allowsCoat(horse.profile.breedId, coat), "pelagem incompatível")
			state.founders[id] = table.freeze({ origin = origin :: Origin, genome = genome })
		end

		for key, value in pairs(object(saved.pregnancies, "pregnancies")) do
			local item = object(value, "pregnancy")
			local id = identifier(key, "pregnancyId")
			assert(item.id == id and not pregnancyOwners[id], "gestação duplicada ou inválida")
			local sireId, mareId = identifier(item.sireId, "sireId"), identifier(item.mareId, "mareId")
			local sire, mare = parents(owner, sireId, mareId, true)
			local minimum = math.max(sire.profile.bornAt, mare.profile.bornAt) + cfg.adultAge
			local at = integer(item.startedAt, minimum, state.at, "startedAt")
			assert(at < math.min(sire.profile.bornAt, mare.profile.bornAt) + cfg.seniorAge, "idade reprodutiva inválida")
			local due = integer(item.dueAt, at + cfg.gestationSeconds, at + cfg.gestationSeconds, "dueAt")
			local sex = item.sex
			assert(sex == "mare" or sex == "stallion", "sexo do potro inválido")
			local genome = genetics.validate(item.genome)
			assert(deps.allowsCoat(mare.profile.breedId, genetics.phenotype(genome)), "pelagem incompatível")
			state.pregnancies[id] = table.freeze({
				id = id, sireId = sireId, mareId = mareId, startedAt = at, dueAt = due, genome = genome, sex = sex,
			})
		end

		local last = 0
		local seen: { [string]: boolean? } = {}
		for _, value in ipairs(array(saved.attempts)) do
			local item = object(value, "attempt")
			local sireId, mareId = identifier(item.sireId, "sireId"), identifier(item.mareId, "mareId")
			local sire, mare = parents(owner, sireId, mareId, true)
			local at = integer(item.at, math.max(last, sire.profile.bornAt + cfg.adultAge), state.at, "attempt.at")
			assert(at < math.min(sire.profile.bornAt, mare.profile.bornAt) + cfg.seniorAge, "idade reprodutiva inválida")
			local sequence = integer(item.sequence, 1, MAX_INT, "sequence")
			requireAttempt(state, sireId, mareId, sequence, at)
			assert(cycleAt(owner, state, mare, at).phase == "receptive", "histórico fora do ciclo")
			if not graph[sireId] or not graph[mareId] then
				expand(graph, { sireId, mareId }, deps.find or function(id) return historical(owner, id) end)
			end
			assert(not related(graph, sireId, mareId, cfg.relatedDepth), "parentesco proibido")
			local sireGenome, mareGenome = assert(entry(state, sire), "genética do pai ausente").genome,
				assert(entry(state, mare), "genética da mãe ausente").genome

			local id: string? = nil
			local pregnancy: Pregnancy<G>? = nil
			if item.pregnancyId ~= nil then
				id = identifier(item.pregnancyId, "pregnancyId")
				pregnancy = assert(state.pregnancies[id], "gestação ausente")
				assert(not seen[id] and pregnancy.sireId == sireId and pregnancy.mareId == mareId
					and pregnancy.startedAt == at, "histórico de gestação inconsistente")
				assert(genetics.canInherit(pregnancy.genome, sireGenome, mareGenome, cfg.spread), "herança impossível")
				registeredBirth(owner, pregnancy, now)
				seen[id] = true
			end
			record(state, table.freeze({
				sireId = sireId, mareId = mareId, at = at, sequence = sequence, pregnancyId = id,
			}), pregnancy)
			last = at
		end
		for id in pairs(state.pregnancies) do
			assert(seen[id], "gestação sem tentativa")
		end
		for _, id in ipairs(deps.listIds(owner)) do
			local horse = horseFor(owner, id)
			if horse.birthId then
				assert(state.pregnancies[horse.birthId] or state.founders[id], "gestação de potro registrado ausente")
			end
		end
		local retain = deps.retainBirth
		for id, pregnancy in pairs(state.pregnancies) do
			if retain and pregnancy and not (deps.historicalBirth or deps.getBirth)(owner, id) then retain(owner, id) end
			pregnancyOwners[id] = owner
		end
		state.at = now
		owners[owner] = state
	end

	return table.freeze({
		enroll = enroll, getGenetics = genomeFor, growth = growth, cycle = cycle, eligibility = eligibility,
		attempt = attempt, getPregnancy = getPregnancy, birth = birth, pedigree = pedigree, history = history,
		snapshot = snapshot, restore = restore, prepareTransfer = prepareTransfer, assertTransferable = assertTransferable,
	})
end

return table.freeze({ new = new })
