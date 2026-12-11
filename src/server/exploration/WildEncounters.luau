--!strict

type Sex = "mare" | "stallion"
type Temper = "docil" | "desconfiado" | "assustado"
type Region = {
	read id: string, read breedId: string, read capacity: number, read interval: number, read lifetime: number,
	read sensitivity: number, read gated: boolean, read weights: { number },
}
type Genetics<G> = {
	read founder: (string, number, number) -> G, read cross: (G, G, () -> number, number) -> G,
	read validate: (unknown) -> G, read phenotype: (G) -> string, read size: (G) -> (number, number),
	read same: (G, G) -> boolean,
}
type Presence = { read distance: number, read visible: boolean, read present: boolean }

export type Animal<G> = {
	read id: string, read breedId: string, read sex: Sex, read temperament: Temper, read rarity: string,
	read coatId: string, read bornAt: number, read genome: G, read height: number, read weight: number,
	read health: number, read energy: number,
}
export type Intent = {
	read owner: number, read lease: number, read sequence: number, read at: number, read trust: number,
}
export type Claim = { read owner: number, read at: number, read region: string, read horseId: string }
type Receipt = {
	read id: string, read owner: number, read at: number, read region: string, read horseId: string,
	read lease: number, read sequence: number,
}
export type View<G> = {
	id: string, region: string, createdAt: number, expiresAt: number, animal: Animal<G>,
	behavior: string, status: string, fear: number, trust: number, stress: number, curiosity: number, receptivity: number,
	reservedBy: number?, lease: number, sequence: number, tamingAt: number?,
}
type Event = { read id: string, read at: number, read outcome: string, read owner: number? }

export type Dependencies<G> = {
	read now: () -> number,
	read region: (string) -> Region?,
	read genetics: Genetics<G>,
	read allowsCoat: (string, string) -> boolean,
	read access: (number, string, boolean) -> boolean,
	read presence: (number, string, string) -> Presence?,
	read hasHalter: (number, string) -> boolean,
	read foodReceipt: (number, string) -> string?,
	read consumeFood: (number, string, string) -> (),
	read hasCapacity: (number, string) -> boolean,
	read reserveCapacity: ((number, string) -> ())?,
	read retainCapacity: ((number, string) -> ())?,
	read releaseCapacity: ((number, string) -> ())?,
	read claim: (string) -> Claim?,
	read claims: () -> { [string]: Claim },
	read acquire: (string, string, Animal<G>, Intent) -> Claim,
}

export type Config = {
	namespace: string, seed: number, globalCap: number, leaseSeconds: number, cooldown: number,
	tamingSeconds: number, dailyLimit: number, historyLimit: number, minimumAge: number,
	fearRecovery: number, trustTarget: number, familiarizations: number, maxFeeds: number, feedTrust: number,
}

type Action = "observe" | "approach" | "wait" | "retreat" | "sudden" | "calm" | "feed"
	| "start_taming" | "familiarize" | "halter"
type Lease = {
	owner: number, deadline: number, sequence: number, observations: number, approaches: number, calms: number,
	feds: number, sessions: number, tamingAt: number?, halterId: string?,
}
type Encounter<G> = {
	id: string, index: number, region: string, createdAt: number, expiresAt: number, animal: Animal<G>,
	updatedAt: number, lastAction: number?, fleeUntil: number, leaseVersion: number,
	fear: number, stress: number, curiosity: number, trust: number, reception: number,
	lease: Lease?, pending: Intent?,
}
type State<G> = {
	at: number, serial: number, active: { [string]: Encounter<G>? }, nextSpawn: { [string]: number? },
	acquired: { [string]: Receipt? }, history: { Event },
}
type Object = { [string]: unknown }

local DAY = 86400
local MAX = 9_007_199_254_740_991
local SERIAL_CAP = 999_999_999
local MOD = 2147483647
local VERSION = 1
local RARITIES = { "comum", "incomum", "raro", "epico", "lendario" }
local FOODS: { [string]: boolean? } = { feno = true, maca = true, cenoura = true }
local TEMPERAMENTS: { Temper } = { "docil", "desconfiado", "assustado" }
local COATS = { "alazao", "preto", "castanho" }
local DISTANCE: { [Action]: number } = {
	observe = 40, approach = 24, wait = 40, retreat = 40, sudden = 30, calm = 12, feed = 7,
	start_taming = 8, familiarize = 7, halter = 5,
}

local function number(value: unknown, lo: number, hi: number, label: string): number
	assert(type(value) == "number" and value >= lo and value <= hi, label .. " inválido")
	return value
end

local function integer(value: unknown, lo: number, hi: number, label: string): number
	local n = number(value, lo, hi, label)
	assert(n % 1 == 0, label .. " deve ser inteiro")
	return n
end

local function object(value: unknown, label: string): Object
	assert(type(value) == "table" and getmetatable(value) == nil, label .. " deve ser uma tabela simples")
	return value :: Object
end

local function identifier(value: unknown, label: string, max: number?): string
	assert(type(value) == "string" and #value <= (max or 64) and string.match(value, "^[%w][%w_%-]*$") ~= nil,
		label .. " inválido")
	return value
end

local function owner(value: unknown): number
	return integer(value, 1, MAX, "ownerUserId")
end

local function decodeAction(value: unknown): Action
	assert(value == "observe" or value == "approach" or value == "wait" or value == "retreat" or value == "sudden"
		or value == "calm" or value == "feed" or value == "start_taming" or value == "familiarize" or value == "halter",
		"ação inválida")
	return value
end

local function weighted(weights: { number }, roll: number): number
	number(roll, 0, 1, "sorteio")
	assert(roll < 1, "sorteio fora de [0,1)")
	local sum = 0
	for _, weight in ipairs(weights) do sum += integer(weight, 0, 10000, "peso") end
	assert(sum > 0, "distribuição vazia")
	local remaining = roll * sum
	for i, weight in ipairs(weights) do
		if remaining < weight then return i end
		remaining -= weight
	end
	error("sorteio fora da distribuição")
end

local function rng(seed: number, index: number): () -> number
	local current = ((seed + 104729 * index) % (MOD - 1)) + 1
	-- Mistura a semente e a sequência antes da primeira amostra.
	for _ = 1, 3 do current = (48271 * current) % MOD end
	return function()
		current = (48271 * current) % MOD
		return (current - 1) / (MOD - 1)
	end
end

local function initialFear(temperament: Temper): number
	return if temperament == "docil" then 18 elseif temperament == "desconfiado" then 38 else 55
end

local function empty<G>(): State<G>
	return { at = 0, serial = 0, active = {}, nextSpawn = {}, acquired = {}, history = {} }
end

local function new<G>(deps: Dependencies<G>, config: Config)
	local cfg = table.clone(config)
	identifier(cfg.namespace, "namespace", 12)
	integer(cfg.seed, 1, MOD - 1, "seed")
	integer(cfg.globalCap, 1, 100, "globalCap")
	integer(cfg.leaseSeconds, 20, 300, "leaseSeconds")
	integer(cfg.cooldown, 1, cfg.leaseSeconds - 1, "cooldown")
	integer(cfg.tamingSeconds, cfg.cooldown, 600, "tamingSeconds")
	integer(cfg.dailyLimit, 1, 10, "dailyLimit")
	integer(cfg.historyLimit, 1, 100, "historyLimit")
	integer(cfg.minimumAge, 0, 18 * DAY, "minimumAge")
	number(cfg.fearRecovery, 0.01, 1, "recuperação do medo")
	integer(cfg.trustTarget, 58, 100, "confiança exigida")
	integer(cfg.familiarizations, 2, 8, "familiarizações exigidas")
	integer(cfg.maxFeeds, 0, 4, "limite de alimento")
	integer(cfg.feedTrust, 1, 20, "confiança do alimento")
	local prefix = "w_" .. cfg.namespace .. "_"
	local state: State<G> = empty()
	local busy = false

	local function exclusive<T>(call: () -> T): T
		assert(not busy, "operação de encontro em andamento")
		busy = true
		local ok, result = pcall(call)
		busy = false
		if not ok then error(result, 0) end
		return result
	end

	local function makeId(index: number): string
		return prefix .. tostring(index)
	end

	local function serial(id: string, max: number): number
		identifier(id, "encounterId")
		assert(string.sub(id, 1, #prefix) == prefix, "encontro de outro mundo")
		local index = integer(tonumber(string.sub(id, #prefix + 1)), 1, max, "sequência do encontro")
		assert(id == makeId(index), "ID de encontro inválido")
		return index
	end

	local function regionFor(id: string): Region
		local region = assert(deps.region(identifier(id, "regionId")), "região inexistente")
		integer(region.capacity, 1, 100, "capacidade regional")
		integer(region.interval, 1, DAY, "intervalo regional")
		integer(region.lifetime, 1, DAY, "validade regional")
		integer(region.sensitivity, 0, 25, "sensibilidade regional")
		assert(region.id == id and #region.weights == #RARITIES, "configuração regional inválida")
		return region
	end

	local function now(): number
		return integer(deps.now(), state.at, MAX - 2 * DAY, "relógio regressivo ou inválido")
	end

	local function generate(region: Region, index: number, created: number): Animal<G>
		local random = rng(cfg.seed, index)
		local rarity = RARITIES[weighted(region.weights, random())]
		local function pick(limit: number): number return math.floor(random() * limit) + 1 end
		local function founder(): G
			return deps.genetics.founder(COATS[pick(#COATS)], 137 + pick(22), 340 + pick(160))
		end
		local genome = deps.genetics.cross(founder(), founder(), random, 6)
		local coat = deps.genetics.phenotype(genome)
		assert(deps.allowsCoat(region.breedId, coat), "pelagem fora do catálogo racial")
		local height, weight = deps.genetics.size(genome)
		return table.freeze({
			id = "a_" .. makeId(index), breedId = region.breedId, rarity = rarity, genome = genome, coatId = coat,
			sex = (if random() < 0.5 then "mare" else "stallion") :: Sex,
			temperament = TEMPERAMENTS[pick(#TEMPERAMENTS)],
			bornAt = math.max(0, created - (3 + pick(15)) * DAY),
			height = height, weight = weight, health = 83 + pick(17), energy = 64 + pick(31),
		})
	end

	local function label(record: Encounter<G>, at: number): string
		if at < record.fleeUntil then return "fleeing" end
		if record.fear >= 65 then return "scared" end
		local lease = record.lease
		if lease and lease.tamingAt then return "taming" end
		if record.fear >= 42 then return "wary" end
		if record.trust >= 38 then return "receptive" end
		if record.curiosity >= 15 then return "curious" end
		return if lease then "alert" else "free"
	end

	local function clearLease(record: Encounter<G>)
		record.lease, record.pending = nil, nil
		record.trust, record.curiosity, record.reception = 0, 0, 0
	end

	local function projection(record: Encounter<G>, at: number): Encounter<G>
		local result = table.clone(record)
		if record.pending then return result end
		local elapsed = at - record.updatedAt
		result.updatedAt = at
		result.fear = math.max(0, record.fear - elapsed * cfg.fearRecovery)
		result.stress = math.max(0, record.stress - elapsed * 0.20)
		result.reception = math.max(0, record.reception - elapsed * 0.05)
		local lease = record.lease
		if lease and lease.deadline <= at then clearLease(result) end
		return result
	end

	local function addEvent(id: string, at: number, outcome: string, actor: number?)
		table.insert(state.history, table.freeze({ id = id, at = at, outcome = outcome, owner = actor }))
		if #state.history > cfg.historyLimit then table.remove(state.history, 1) end
	end

	local function sweep(at: number)
		local release = deps.releaseCapacity
		for id, record in pairs(state.active) do
			if record then
				local committed = record.pending ~= nil and deps.claim(id) ~= nil
				if record.expiresAt <= at and not committed then
					if record.pending and release then release(record.pending.owner, id) end
					state.active[id] = nil
					addEvent(id, at, "expired", if record.lease then record.lease.owner else nil)
				elseif record.lease and record.lease.deadline <= at and not committed then
					if record.pending and release then release(record.pending.owner, id) end
					local updated = table.clone(record)
					updated.pending = nil
					local projected = projection(updated, at)
					state.active[id] = projected
					addEvent(id, at, "reservation_expired", record.lease.owner)
				end
			end
		end
		state.at = at
	end

	local function counts(region: string): (number, number)
		local regional, total = 0, 0
		for _, record in pairs(state.active) do
			if record then
				total += 1
				if record.region == region then regional += 1 end
			end
		end
		return regional, total
	end

	local function view(record: Encounter<G>, at: number): View<G>
		local p = projection(record, at)
		local lease = p.lease
		return {
			id = p.id, region = p.region, createdAt = p.createdAt, expiresAt = p.expiresAt, animal = p.animal,
			behavior = label(p, at), status = if p.pending then "acquiring" else "available",
			fear = p.fear, trust = p.trust, stress = p.stress, curiosity = p.curiosity, receptivity = p.reception,
			reservedBy = if lease then lease.owner else nil, lease = p.leaseVersion,
			sequence = if lease then lease.sequence else 0,
			tamingAt = if lease then lease.tamingAt else nil,
		}
	end

	local function spawn(regionId: string)
		return exclusive(function()
			local region = regionFor(regionId)
			local at = now()
			sweep(at)
			assert(at >= (state.nextSpawn[regionId] or 0), "renovação regional em espera")
			local regional, total = counts(regionId)
			assert(regional < region.capacity and total < cfg.globalCap, "capacidade de encontros atingida")
			local index = integer(state.serial + 1, 1, SERIAL_CAP, "sequência do encontro")
			local id = makeId(index)
			assert(not deps.claim(id), "registro de captura adiantado")
			local animal = generate(region, index, at)
			local record: Encounter<G> = {
				id = id, index = index, region = regionId, createdAt = at, expiresAt = at + region.lifetime, animal = animal,
				updatedAt = at, lastAction = nil, fleeUntil = 0, leaseVersion = 0,
				fear = initialFear(animal.temperament) + region.sensitivity, stress = 0,
				curiosity = 0, trust = 0, reception = 0, lease = nil, pending = nil,
			}
			state.serial, state.active[id], state.nextSpawn[regionId] = index, record, at + region.interval
			return view(record, at)
		end)
	end

	local function get(id: string)
		return exclusive(function()
			local at = now()
			sweep(at)
			serial(id, state.serial)
			local record = state.active[id]
			return if record then view(record, at) else nil
		end)
	end

	local function list(regionId: string)
		return exclusive(function()
			regionFor(regionId)
			local at = now()
			sweep(at)
			local result: { View<G> } = {}
			for _, record in pairs(state.active) do
				if record and record.region == regionId then table.insert(result, view(record, at)) end
			end
			table.sort(result, function(a: View<G>, b: View<G>) return a.id < b.id end)
			return result
		end)
	end

	local function acquisition(actor: number, id: string): { receipt: Receipt, behavior: string, status: string }?
		owner(actor)
		serial(id, state.serial)
		local receipt = state.acquired[id]
		if receipt and receipt.owner == actor then
			return { receipt = receipt, behavior = "tamed", status = "acquired" }
		end
		return nil
	end

	local function checkPresence(actor: number, record: Encounter<G>, maxDistance: number)
		local region = regionFor(record.region)
		assert(deps.access(actor, region.id, region.gated), "acesso regional negado")
		local context = assert(deps.presence(actor, region.id, record.animal.id), "presença não verificada")
		assert(context.present == true and context.visible == true, "presença ou linha de visão inválida")
		number(context.distance, 0, maxDistance, "distância")
	end

	local function begin(actor: number, id: string)
		return exclusive(function()
			owner(actor)
			local at = now()
			sweep(at)
			serial(id, state.serial)
			local record = assert(state.active[id], "encontro indisponível")
			assert(record.lease == nil, "animal reservado")
			for _, other in pairs(state.active) do
				assert(not other or not other.lease or other.lease.owner ~= actor, "jogador já possui uma reserva")
			end
			checkPresence(actor, record, DISTANCE.observe)
			local next = projection(record, at)
			next.leaseVersion = integer(record.leaseVersion + 1, 1, SERIAL_CAP, "versão da reserva")
			next.lease = {
				owner = actor, deadline = math.min(record.expiresAt, at + cfg.leaseSeconds), sequence = 0,
				observations = 0, approaches = 0, calms = 0, feds = 0, sessions = 0, tamingAt = nil, halterId = nil,
			}
			state.active[id] = next
			return view(next, at)
		end)
	end

	local function current(actor: number, id: string, version: number): (Encounter<G>, Lease)
		owner(actor)
		serial(id, state.serial)
		local record = assert(state.active[id], "encontro indisponível")
		local lease = assert(record.lease, "reserva inexistente ou expirada")
		assert(lease.owner == actor and record.leaseVersion == integer(version, 1, SERIAL_CAP, "reserva"),
			"reserva de outro jogador ou versão inválida")
		return record, lease
	end

	local function feedKey(id: string, version: number, sequence: number): string
		return id .. "-" .. tostring(version) .. "-" .. tostring(sequence)
	end

	local function action(actor: number, id: string, version: number, sequence: number, raw: unknown)
		return exclusive(function()
			local at = now()
			sweep(at)
			local original, reservation = current(actor, id, version)
			assert(not original.pending, "aquisição em confirmação")
			assert(integer(sequence, 1, SERIAL_CAP, "sequência") == reservation.sequence + 1, "sequência repetida ou inválida")
			assert(not original.lastAction or at - original.lastAction >= cfg.cooldown, "intervalo entre ações")
			local input = object(raw, "ação")
			local kind = decodeAction(input.kind)
			checkPresence(actor, original, DISTANCE[kind])
			local next = projection(original, at)
			local lease = table.clone(reservation)
			assert(next.fleeUntil <= at or kind == "wait" or kind == "retreat", "cavalo em fuga")
			local receipt = feedKey(id, version, sequence)
			local spent = deps.foodReceipt(actor, receipt)
			assert(not spent or (kind == "feed" and spent == input.itemId), "replay incompatível com alimento")
			local food: string? = nil
			local failed = false
			local adjustment = if next.animal.temperament == "docil" then 1 elseif next.animal.temperament == "assustado" then -1 else 0

			if kind == "observe" then
				if lease.observations == 0 then
					lease.observations = 1
					next.curiosity += 8
					next.trust += 2
				end
			elseif kind == "approach" then
				assert(lease.observations > 0 and next.fear < 65, "observe e respeite o medo antes de aproximar")
				lease.approaches += 1
				next.fear += 2
				next.curiosity += 8
				next.trust += 4 + adjustment
			elseif kind == "wait" or kind == "retreat" then
				next.fear -= if kind == "wait" then 7 else 12
				next.stress -= 6
			elseif kind == "sudden" then
				next.fear += 36 + regionFor(original.region).sensitivity
				next.stress += 25
				next.trust -= 20
				if next.fear >= 78 then
					next.fleeUntil = at + 20
					failed = lease.tamingAt ~= nil
					lease.tamingAt, lease.halterId, lease.sessions = nil, nil, 0
				end
			elseif kind == "calm" then
				assert(lease.approaches > 0 and next.fear < 68, "cavalo ainda indisposto à interação")
				lease.calms += 1
				next.fear -= 10
				next.stress -= 5
				next.trust += 7 + adjustment
				next.reception += 8
			elseif kind == "feed" then
				food = identifier(input.itemId, "itemId")
				assert(FOODS[food], "alimento incompatível")
				assert(lease.approaches > 0 and lease.feds < cfg.maxFeeds and next.fear <= 48, "oferta de alimento indisponível")
				lease.feds += 1
				next.fear -= 5
				next.trust += cfg.feedTrust
				next.reception += 12
			elseif kind == "start_taming" then
				assert(not lease.tamingAt and lease.approaches >= 2 and lease.calms >= 2 and next.trust >= 36
					and next.fear <= 38 and at - next.animal.bornAt >= cfg.minimumAge, "domesticação ainda indisponível")
				lease.tamingAt = at
			elseif kind == "familiarize" then
				assert(lease.tamingAt and next.fear <= 36, "familiarização indisponível")
				lease.sessions += 1
				next.fear -= 4
				next.trust += 8 + adjustment
				next.reception += 6
			else
				local instance = identifier(input.instanceId, "instanceId")
				assert(lease.tamingAt and lease.sessions >= cfg.familiarizations and next.trust >= 58 and next.fear <= 32
					and deps.hasHalter(actor, instance), "cabresto indisponível ou animal não preparado")
				lease.halterId = instance
			end
			next.fear, next.stress = math.clamp(next.fear, 0, 100), math.clamp(next.stress, 0, 100)
			next.curiosity, next.trust = math.clamp(next.curiosity, 0, 100), math.clamp(next.trust, 0, 100)
			next.reception = math.clamp(next.reception, 0, 100)
			lease.deadline, lease.sequence = math.min(next.expiresAt, at + cfg.leaseSeconds), sequence
			next.lease, next.lastAction = lease, at
			if food then deps.consumeFood(actor, food, receipt) end
			state.active[id] = next
			if failed then addEvent(id, at, "taming_failed", actor) end
			return view(next, at)
		end)
	end

	local function matches(claim: Claim, record: Encounter<G>, intent: Intent): boolean
		return claim.owner == intent.owner and claim.region == record.region and claim.at == intent.at
	end

	local function totalFor(actor: number, day: number): number
		local total = 0
		for _, receipt in pairs(state.acquired) do
			if receipt and receipt.owner == actor and math.floor(receipt.at / DAY) == day then total += 1 end
		end
		for _, record in pairs(state.active) do
			local pending = if record then record.pending else nil
			if pending and pending.owner == actor and math.floor(pending.at / DAY) == day then total += 1 end
		end
		return total
	end

	local function allowedFinish(actor: number, record: Encounter<G>, lease: Lease, at: number)
		checkPresence(actor, record, 5)
		assert(lease.tamingAt and at - lease.tamingAt >= cfg.tamingSeconds and lease.sessions >= cfg.familiarizations
			and record.trust >= cfg.trustTarget and record.fear <= 32 and record.reception >= 20, "domesticação incompleta")
		assert(lease.halterId and deps.hasHalter(actor, lease.halterId), "cabresto indisponível")
		assert(deps.hasCapacity(actor, record.id), "plantel sem capacidade")
	end

	local function finish(actor: number, id: string, version: number, sequence: number): Receipt
		return exclusive(function()
			owner(actor)
			serial(id, state.serial)
			local at = now()
			sweep(at)
			local previous = state.acquired[id]
			if previous then
				assert(previous.owner == actor and previous.lease == version and previous.sequence == sequence,
					"animal já adquirido")
				return previous
			end
			local record, lease = current(actor, id, version)
			assert(integer(sequence, 1, SERIAL_CAP, "sequência") == lease.sequence + 1, "sequência repetida ou inválida")
			local intent = record.pending
			if intent then
				assert(intent.owner == actor and intent.lease == version and intent.sequence == sequence, "aquisição em confirmação")
				local claim = deps.claim(id)
				if claim then
					assert(matches(claim, record, intent), "registro da aquisição incompatível")
				else
					allowedFinish(actor, projection(record, at), lease, at)
				end
			else
				assert(not record.lastAction or at - record.lastAction >= cfg.cooldown, "intervalo entre ações")
				assert(totalFor(actor, math.floor(at / DAY)) < cfg.dailyLimit, "limite diário de aquisição")
				assert(not deps.foodReceipt(actor, feedKey(id, version, sequence)), "replay incompatível com alimento")
				local staged = projection(record, at)
				allowedFinish(actor, staged, lease, at)
				intent = table.freeze({ owner = actor, at = at, lease = version, sequence = sequence,
					trust = math.floor(staged.trust * 0.4) })
				if deps.reserveCapacity then deps.reserveCapacity(actor, id) end
				staged.pending = intent
				state.active[id], record = staged, staged
			end
			local committedIntent = assert(intent)
			local obtained = deps.acquire(id, record.region, record.animal, committedIntent)
			assert(matches(obtained, record, committedIntent), "registro da aquisição incompatível")
			identifier(obtained.horseId, "horseId")
			local receipt: Receipt = table.freeze({
				id = id, owner = actor, at = committedIntent.at, region = record.region, horseId = obtained.horseId,
				lease = version, sequence = sequence,
			})
			state.acquired[id], state.active[id] = receipt, nil
			addEvent(id, at, "acquired", actor)
			return receipt
		end)
	end

	local function releaseAt(record: Encounter<G>, actor: number, at: number, reason: string)
		assert(not record.pending or not deps.claim(record.id), "aquisição registrada requer reconciliação")
		if record.pending and deps.releaseCapacity then deps.releaseCapacity(actor, record.id) end
		local next = table.clone(record)
		next.pending = nil
		next = projection(next, at)
		clearLease(next)
		state.active[record.id] = next
		addEvent(record.id, at, reason, actor)
	end

	local function cancel(actor: number, id: string, version: number)
		exclusive(function()
			local at = now()
			sweep(at)
			local record = current(actor, id, version)
			releaseAt(record, actor, at, "cancelled")
			return true
		end)
	end

	local function disconnect(actor: number)
		exclusive(function()
			owner(actor)
			local at = now()
			sweep(at)
			for _, record in pairs(state.active) do
				if record and record.lease and record.lease.owner == actor and (not record.pending or not deps.claim(record.id)) then
					releaseAt(record, actor, at, "disconnected")
				end
			end
			return true
		end)
	end

	local function snapshot()
		local records: { [string]: Encounter<G>? } = {}
		for id, record in pairs(state.active) do
			if record then
				local copy = table.clone(record)
				if record.lease then copy.lease = table.clone(record.lease) end
				records[id] = copy
			end
		end
		return {
			schemaVersion = VERSION, namespace = cfg.namespace, seed = cfg.seed, observedAt = now(), serial = state.serial,
			active = records, nextSpawn = table.clone(state.nextSpawn), acquired = table.clone(state.acquired),
			history = table.clone(state.history),
		}
	end

	local function parseLease(raw: unknown, record: Encounter<G>): Lease
		local row = object(raw, "reserva")
		local sequence = integer(row.sequence, 0, SERIAL_CAP, "sequência")
		local lease: Lease = {
			owner = owner(row.owner), sequence = sequence,
			deadline = integer(row.deadline, record.createdAt, record.expiresAt, "prazo da reserva"),
			observations = integer(row.observations, 0, 1, "observações"),
			approaches = integer(row.approaches, 0, sequence, "aproximações"),
			calms = integer(row.calms, 0, sequence, "interações calmas"),
			feds = integer(row.feds, 0, cfg.maxFeeds, "alimentações"), sessions = integer(row.sessions, 0, sequence, "familiarizações"),
			tamingAt = if row.tamingAt == nil then nil else integer(row.tamingAt, record.createdAt, record.updatedAt, "início"),
			halterId = if row.halterId == nil then nil else identifier(row.halterId, "cabresto"),
		}
		assert(lease.observations + lease.approaches + lease.calms + lease.feds + lease.sessions <= sequence,
			"progresso da reserva inconsistente")
		assert(not lease.tamingAt or (lease.approaches >= 2 and lease.calms >= 2), "domesticação inconsistente")
		assert(lease.tamingAt or (lease.sessions == 0 and not lease.halterId), "familiarização fora da tentativa")
		assert(not lease.halterId or lease.sessions >= cfg.familiarizations, "cabresto fora da tentativa")
		return lease
	end

	local function parseRecord(index: number, value: unknown, observed: number): Encounter<G>
		local raw = object(value, "encontro")
		local id = makeId(index)
		assert(raw.id == id and raw.index == index, "identidade do encontro inconsistente")
		local region = regionFor(identifier(raw.region, "região"))
		local created = integer(raw.createdAt, 0, observed, "criação")
		local animal = generate(region, index, created)
		local saved = object(raw.animal, "animal")
		assert(saved.id == animal.id and saved.breedId == animal.breedId and saved.coatId == animal.coatId
			and saved.bornAt == animal.bornAt and saved.rarity == animal.rarity and saved.temperament == animal.temperament
			and saved.sex == animal.sex and saved.height == animal.height and saved.weight == animal.weight
			and saved.health == animal.health and saved.energy == animal.energy
			and deps.genetics.same(animal.genome, deps.genetics.validate(saved.genome)), "animal persistido inconsistente")
		local expiry = created + region.lifetime
		local updated = integer(raw.updatedAt, created, math.min(observed, expiry), "atualização")
		local record: Encounter<G> = {
			id = id, index = index, region = region.id, createdAt = created, animal = animal,
			expiresAt = integer(raw.expiresAt, expiry, expiry, "validade"), updatedAt = updated,
			fleeUntil = integer(raw.fleeUntil, 0, updated + 20, "fim de fuga"),
			lastAction = if raw.lastAction == nil then nil else integer(raw.lastAction, created, updated, "última ação"),
			leaseVersion = integer(raw.leaseVersion, 0, SERIAL_CAP, "versão da reserva"),
			fear = number(raw.fear, 0, 100, "medo"), stress = number(raw.stress, 0, 100, "estresse"),
			curiosity = number(raw.curiosity, 0, 100, "curiosidade"), trust = number(raw.trust, 0, 100, "confiança"),
			reception = number(raw.reception, 0, 100, "receptividade"), lease = nil, pending = nil,
		}
		if raw.lease ~= nil then
			assert(record.leaseVersion > 0, "reserva sem versão")
			record.lease = parseLease(raw.lease, record)
		else
			assert(record.trust == 0 and record.reception == 0 and record.curiosity == 0, "progresso sem reserva")
		end
		if raw.pending ~= nil then
			local lease = assert(record.lease, "aquisição sem reserva")
			local row = object(raw.pending, "aquisição")
			assert(row.owner == lease.owner and row.lease == record.leaseVersion and row.sequence == lease.sequence + 1,
				"intenção de aquisição incompatível")
			local at = integer(row.at, updated, updated, "momento da aquisição")
			assert(lease.tamingAt and at - lease.tamingAt >= cfg.tamingSeconds and lease.halterId
				and lease.sessions >= cfg.familiarizations and record.trust >= cfg.trustTarget and record.fear <= 32 and record.reception >= 20,
				"intenção sem progresso")
			local trust = math.floor(record.trust * 0.4)
			assert(row.trust == trust, "confiança permanente incompatível")
			record.pending = table.freeze({ owner = lease.owner, lease = record.leaseVersion, sequence = lease.sequence + 1,
				at = at, trust = trust })
		end
		return record
	end

	local function restore(raw: unknown)
		exclusive(function()
			assert(state.serial == 0, "encontros já inicializados")
			local saved = object(raw, "snapshot")
			assert(saved.schemaVersion == VERSION and saved.namespace == cfg.namespace and saved.seed == cfg.seed,
				"versão ou política de geração incompatível")
			local at = now()
			local observed = integer(saved.observedAt, 0, at, "observedAt")
			local next: State<G> = empty()
			next.at, next.serial = observed, integer(saved.serial, 0, SERIAL_CAP, "serial")
			local leases: { [number]: boolean? } = {}
			local regional: { [string]: number } = {}
			local total = 0
			for id, value in pairs(object(saved.active, "active")) do
				local record = parseRecord(serial(id, next.serial), value, observed)
				local lease = record.lease
				if lease and lease.deadline > observed then
					assert(not leases[lease.owner], "reservas simultâneas no snapshot")
					leases[lease.owner] = true
				end
				total += 1
				regional[record.region] = (regional[record.region] or 0) + 1
				assert(total <= cfg.globalCap and regional[record.region] <= regionFor(record.region).capacity,
					"população incompatível com capacidade")
				next.active[id] = record
			end
			for id, value in pairs(object(saved.nextSpawn, "nextSpawn")) do
				local region = regionFor(id)
				next.nextSpawn[id] = integer(value, 0, observed + region.interval, "renovação")
			end
			for _, record in pairs(next.active) do
				if record then
					assert((next.nextSpawn[record.region] or 0) >= record.createdAt + regionFor(record.region).interval,
						"renovação incompatível com encontro")
				end
			end
			local daily: { [string]: number } = {}
			local function recordQuota(actor: number, when: number)
				local key = string.format("%.0f:%.0f", actor, math.floor(when / DAY))
				local count = (daily[key] or 0) + 1
				assert(count <= cfg.dailyLimit, "limite diário incompatível")
				daily[key] = count
			end
			for _, record in pairs(next.active) do
				if record and record.pending then recordQuota(record.pending.owner, record.pending.at) end
			end
			for id, value in pairs(object(saved.acquired, "acquired")) do
				serial(id, next.serial)
				local row = object(value, "recibo")
				assert(row.id == id and not next.active[id], "captura duplicada no snapshot")
				local claim = assert(deps.claim(id), "registro de captura ausente")
				local region = regionFor(identifier(row.region, "região"))
				local acquiredAt = integer(row.at, 0, observed, "momento da captura")
				assert(claim.at == acquiredAt and claim.region == region.id and claim.owner == row.owner
					and claim.horseId == row.horseId, "registro de captura incompatível")
				recordQuota(claim.owner, acquiredAt)
				next.acquired[id] = table.freeze({
					id = id, owner = claim.owner, horseId = claim.horseId, region = claim.region, at = acquiredAt,
					lease = integer(row.lease, 1, SERIAL_CAP, "reserva"), sequence = integer(row.sequence, 1, SERIAL_CAP, "sequência"),
				})
			end
			for id, claim in pairs(deps.claims()) do
				if string.sub(id, 1, #prefix) == prefix and not next.acquired[id] then
					local record = assert(next.active[id], "registro de captura adiantado")
					assert(record.pending and matches(claim, record, record.pending), "registro de captura adiantado")
				end
			end
			local history = object(saved.history, "history")
			local count, largest = 0, 0
			for index in pairs(history) do
				count += 1
				largest = math.max(largest, integer(index, 1, cfg.historyLimit, "índice do histórico"))
			end
			assert(count == largest, "histórico descontínuo")
			local last = 0
			for _, value in ipairs((history :: unknown) :: { unknown }) do
				local row = object(value, "evento")
				local id = identifier(row.id, "encounterId")
				serial(id, next.serial)
				local stamp = integer(row.at, last, observed, "data do evento")
				local outcome = row.outcome
				assert(outcome == "expired" or outcome == "reservation_expired" or outcome == "cancelled"
					or outcome == "disconnected" or outcome == "acquired" or outcome == "taming_failed", "resultado histórico inválido")
				table.insert(next.history, table.freeze({ id = id, at = stamp, outcome = outcome,
					owner = if row.owner == nil then nil else owner(row.owner) }))
				last = stamp
			end
			local retain = deps.retainCapacity
			if retain then
				for id, record in pairs(next.active) do
					if record and record.pending and not deps.claim(id) then retain(record.pending.owner, id) end
				end
			end
			state = next
			sweep(at)
			return true
		end)
	end

	return table.freeze({
		spawn = spawn, get = get, list = list, acquisition = acquisition, begin = begin, action = action, finish = finish, cancel = cancel, disconnect = disconnect,
		snapshot = snapshot, restore = restore,
	})
end

local function defaults(namespace: string, seed: number): Config
	return {
		namespace = namespace, seed = seed, globalCap = 8, leaseSeconds = 100, cooldown = 4,
		tamingSeconds = 30, dailyLimit = 2, historyLimit = 24, minimumAge = 3 * DAY,
		fearRecovery = 0.15, trustTarget = 70, familiarizations = 2, maxFeeds = 2, feedTrust = 12,
	}
end

return table.freeze({ new = new, weighted = weighted, defaults = defaults })
