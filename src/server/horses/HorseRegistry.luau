--!strict

export type Attributes = {
	read speed: number,
	read endurance: number,
	read agility: number,
}

export type HorseProfile = {
	read name: string,
	read breedId: string,
	read sex: "mare" | "stallion",
	read bornAt: number,
	read coatId: string,
	read markings: { string },
	read heightCm: number,
	read weightKg: number,
	read temperamentId: string,
	read attributes: Attributes,
	read sireId: string?,
	read damId: string?,
}

export type CareVitals = {
	read health: number,
	read energy: number,
	read trust: number,
}

export type HorseState = {
	read health: number,
	read energy: number,
	read experience: number,
	read trainingReward: number?,
	read trust: number,
}

export type CaptureOrigin = {
	read id: string,
	read region: string,
	read acquiredAt: number,
	read originalOwner: number,
}

export type Horse = {
	read id: string,
	read ownerUserId: number,
	read createdAt: number,
	read birthId: string?,
	read captureOrigin: CaptureOrigin?,
	read pastOwners: { number }?,
	read lastTrade: string?,
	read profile: HorseProfile,
	read state: HorseState,
}

export type Snapshot = {
	schemaVersion: number,
	horses: { Horse },
}

type Capacity = {
	read available: (number, number, string?, string?) -> boolean,
	read reserve: (number, number, string, string) -> (),
	read retain: (number, string, string) -> (),
	read release: (number, string, string) -> (),
}

export type Dependencies = {
	capacity: Capacity?,
	generateId: () -> string,
	now: () -> number,
	hasBreed: (string) -> boolean,
}

export type Registry = {
	read restore: (unknown) -> (),
	read create: (ownerUserId: number, profile: HorseProfile) -> Horse,
	read canAcquire: (number, string?, string?) -> boolean,
	read reserveCapacity: (number, string, string) -> (),
	read retainCapacity: (number, string, string) -> (),
	read releaseCapacity: (number, string, string) -> (),
	read createFoal: (number, string, HorseProfile) -> Horse,
	read getBirth: (number, string) -> Horse?,
	read getCapture: (string) -> Horse?,
	read createCaptured: (number, CaptureOrigin, HorseProfile, CareVitals) -> Horse,
	read get: (ownerUserId: number, horseId: string) -> Horse?,
	read list: (ownerUserId: number) -> { Horse },
	read find: (string) -> Horse?,
	read historical: (number, string) -> Horse?,
	read historicalBirth: (number, string) -> Horse?,
	read prepareTransfer: (number, number, string, string) -> (() -> ()),
	read snapshot: () -> Snapshot,
	read commitCareVitals: (number, string, CareVitals, CareVitals, (() -> ())?) -> (),
	read commitTraining: (number, string, CareVitals, CareVitals, number, number, number) -> (),
}

type Object = { [string]: unknown }

local SCHEMA_VERSION = 1
local MAX_SAFE_INTEGER = 9_007_199_254_740_991
local MAX_MARKINGS = 16

local function object(value: unknown, field: string): Object
	assert(type(value) == "table" and getmetatable(value) == nil, field .. " deve ser uma tabela simples")
	return value :: Object
end

local function array(value: unknown, field: string): { unknown }
	assert(type(value) == "table" and getmetatable(value) == nil, field .. " deve ser uma lista simples")
	local count, largestIndex = 0, 0
	for index in pairs(value :: { [unknown]: unknown }) do
		assert(type(index) == "number" and index >= 1 and index % 1 == 0, field .. " contém uma chave inválida")
		count += 1
		largestIndex = math.max(largestIndex, index)
	end
	assert(count == largestIndex, field .. " deve ser uma lista contínua")
	return value :: { unknown }
end

local function integer(value: unknown, min: number, max: number, field: string): number
	assert(
		type(value) == "number" and value >= min and value <= max and value % 1 == 0,
		field .. " fora dos limites ou não é inteiro"
	)
	return value
end

local function identifier(value: unknown, field: string): string
	assert(
		type(value) == "string" and #value <= 64 and string.match(value, "^[%w][%w_%-]*$") ~= nil,
		field .. " inválido"
	)
	return value
end

local function optionalIdentifier(value: unknown, field: string): string?
	if value == nil then
		return nil
	end
	return identifier(value, field)
end

local function parseProfile(value: unknown, createdAt: number, id: string, hasBreed: (string) -> boolean): HorseProfile
	local input = object(value, "profile")
	local name = input.name
	assert(
		type(name) == "string"
			and #name <= 96
			and utf8.len(name) ~= nil
			and string.find(name, "%c") == nil
			and string.find(name, "%S") ~= nil,
		"name inválido"
	)
	local breedId = identifier(input.breedId, "breedId")
	assert(hasBreed(breedId), "breedId desconhecido")
	local sex = input.sex
	assert(sex == "mare" or sex == "stallion", "sex inválido")

	local rawMarkings = array(input.markings, "markings")
	assert(#rawMarkings <= MAX_MARKINGS, "markings excede o limite")
	local markings: { string } = {}
	local seen: { [string]: boolean } = {}
	for _, rawMarking in ipairs(rawMarkings) do
		local marking = identifier(rawMarking, "marking")
		assert(not seen[marking], "marking duplicada")
		seen[marking] = true
		table.insert(markings, marking)
	end

	local sireId = optionalIdentifier(input.sireId, "sireId")
	local damId = optionalIdentifier(input.damId, "damId")
	assert(sireId ~= id and damId ~= id, "linhagem contém o próprio cavalo")
	assert(sireId == nil or sireId ~= damId, "linhagem contém o mesmo progenitor duas vezes")

	local attributes = object(input.attributes, "attributes")
	return table.freeze({
		name = name,
		breedId = breedId,
		sex = sex,
		bornAt = integer(input.bornAt, 0, createdAt, "bornAt"),
		coatId = identifier(input.coatId, "coatId"),
		markings = table.freeze(markings),
		heightCm = integer(input.heightCm, 30, 300, "heightCm"),
		weightKg = integer(input.weightKg, 10, 2000, "weightKg"),
		temperamentId = identifier(input.temperamentId, "temperamentId"),
		attributes = table.freeze({
			speed = integer(attributes.speed, 0, 100, "speed"),
			endurance = integer(attributes.endurance, 0, 100, "endurance"),
			agility = integer(attributes.agility, 0, 100, "agility"),
		}),
		sireId = sireId,
		damId = damId,
	})
end

local function makeState(vitals: Object, experience: number, trainingReward: number?): HorseState
	return table.freeze({
		health = integer(vitals.health, 0, 100, "health"),
		energy = integer(vitals.energy, 0, 100, "energy"),
		experience = experience,
		trainingReward = trainingReward,
		trust = integer(vitals.trust, 0, 100, "trust"),
	})
end

local function parseCapture(value: unknown, createdAt: number): CaptureOrigin?
	if value == nil then return nil end
	local raw = object(value, "captureOrigin")
	return table.freeze({
		id = identifier(raw.id, "captureId"),
		region = identifier(raw.region, "captureRegion"),
		acquiredAt = integer(raw.acquiredAt, 0, createdAt, "acquiredAt"),
		originalOwner = integer(raw.originalOwner, 1, MAX_SAFE_INTEGER, "originalOwner"),
	})
end

local function parseHorse(value: unknown, hasBreed: (string) -> boolean): Horse
	local input = object(value, "horse")
	local id = identifier(input.id, "id")
	local createdAt = integer(input.createdAt, 0, MAX_SAFE_INTEGER, "createdAt")
	local state = object(input.state, "state")
	local owner = integer(input.ownerUserId, 1, MAX_SAFE_INTEGER, "ownerUserId")
	local pastOwners: { number }? = nil
	if input.pastOwners ~= nil then
		local history: { number } = {}
		local seen: { [number]: boolean } = {}
		for _, value in ipairs(array(input.pastOwners, "pastOwners")) do
			local previous = integer(value, 1, MAX_SAFE_INTEGER, "pastOwner")
			assert(not seen[previous], "proprietário anterior duplicado")
			seen[previous] = true
			table.insert(history, previous)
		end
		assert(#history > 0, "histórico de transferência vazio")
		pastOwners = table.freeze(history)
	end
	local capture = parseCapture(input.captureOrigin, createdAt)
	local birthId = optionalIdentifier(input.birthId, "birthId")
	assert(not capture or (not birthId and (capture.originalOwner == owner
		or (pastOwners ~= nil and table.find(pastOwners, capture.originalOwner) ~= nil))),
		"proveniência da captura inconsistente")
	local lastTrade = optionalIdentifier(input.lastTrade, "lastTrade")
	assert((pastOwners ~= nil) == (lastTrade ~= nil), "proveniência de transferência inconsistente")
	return table.freeze({
		id = id,
		ownerUserId = owner,
		createdAt = createdAt,
		birthId = birthId,
		captureOrigin = capture,
		pastOwners = pastOwners,
		lastTrade = lastTrade,
		profile = parseProfile(input.profile, createdAt, id, hasBreed),
		state = makeState(state, integer(state.experience, 0, MAX_SAFE_INTEGER, "experience"),
			if state.trainingReward == nil then nil else integer(state.trainingReward, 1, MAX_SAFE_INTEGER, "trainingReward")),
	})
end

local function sortById(horses: { Horse }): { Horse }
	table.sort(horses, function(left: Horse, right: Horse)
		return left.id < right.id
	end)
	return horses
end

local function new(dependencies: Dependencies, initialSnapshot: unknown?): Registry
	local generateId = dependencies.generateId
	local now = dependencies.now
	local hasBreed = dependencies.hasBreed
	local byId: { [string]: Horse? } = {}
	local byBirthId: { [string]: string? } = {}
	local byCaptureId: { [string]: string? } = {}

	local function insert(horse: Horse)
		assert(byId[horse.id] == nil, "id de cavalo duplicado")
		local birthId = horse.birthId
		if birthId then
			assert(byBirthId[birthId] == nil, "birthId de cavalo duplicado")
			assert(horse.profile.sireId and horse.profile.damId, "nascimento sem progenitores")
			byBirthId[birthId] = horse.id
		end
		local capture = horse.captureOrigin
		if capture then
			assert(byCaptureId[capture.id] == nil, "captureId duplicado")
			byCaptureId[capture.id] = horse.id
		end
		byId[horse.id] = horse
	end

	if initialSnapshot ~= nil then
		local snapshot = object(initialSnapshot, "snapshot")
		assert(snapshot.schemaVersion == SCHEMA_VERSION, "schemaVersion não suportada")
		for _, value in ipairs(array(snapshot.horses, "horses")) do
			insert(parseHorse(value, hasBreed))
		end
	end

	local function register(
		ownerUserId: number, profile: HorseProfile, birthId: string?, capture: CaptureOrigin?, vitals: CareVitals?
	): Horse
		local horse = parseHorse({
			id = generateId(),
			ownerUserId = ownerUserId,
			createdAt = now(),
			birthId = birthId,
			captureOrigin = capture,
			profile = profile,
			state = { health = if vitals then vitals.health else 100, energy = if vitals then vitals.energy else 100,
				experience = 0, trust = if vitals then vitals.trust else 0 },
		}, hasBreed)
		if birthId then
			local pending: { string } = {
				assert(horse.profile.sireId, "nascimento sem pai"), assert(horse.profile.damId, "nascimento sem mãe"),
			}
			local seen: { [string]: boolean } = {}
			while #pending > 0 do
				local parentId = assert(table.remove(pending))
				assert(parentId ~= horse.id, "ciclo de linhagem no nascimento")
				if not seen[parentId] then
					seen[parentId] = true
					local parent = byId[parentId]
					if parent then
						if parent.profile.sireId then table.insert(pending, parent.profile.sireId) end
						if parent.profile.damId then table.insert(pending, parent.profile.damId) end
					end
				end
			end
		end
		insert(horse)
		return horse
	end

	local function get(ownerUserId: number, horseId: string): Horse?
		integer(ownerUserId, 1, MAX_SAFE_INTEGER, "ownerUserId")
		local horse = byId[identifier(horseId, "horseId")]
		if horse and horse.ownerUserId == ownerUserId then
			return horse
		end
		return nil
	end

	local function countOwned(owner: number): number
		integer(owner, 1, MAX_SAFE_INTEGER, "ownerUserId")
		local count = 0
		for _, horse in pairs(byId) do
			if horse and horse.ownerUserId == owner then count += 1 end
		end
		return count
	end

	local function canAcquire(owner: number, kind: string?, reference: string?): boolean
		local count = countOwned(owner)
		local capacity = dependencies.capacity
		return if capacity then capacity.available(owner, count, kind, reference) else true
	end

	local function reserveCapacity(owner: number, kind: string, reference: string)
		local capacity = dependencies.capacity
		if capacity then capacity.reserve(owner, countOwned(owner), kind, reference) end
	end

	local function retainCapacity(owner: number, kind: string, reference: string)
		local capacity = dependencies.capacity
		if capacity then capacity.retain(owner, kind, reference) end
	end

	local function releaseCapacity(owner: number, kind: string, reference: string)
		local capacity = dependencies.capacity
		if capacity then capacity.release(owner, kind, reference) end
	end

	local function create(ownerUserId: number, profile: HorseProfile): Horse
		assert(canAcquire(ownerUserId), "plantel sem capacidade")
		return register(ownerUserId, profile, nil, nil, nil)
	end

	local function getBirth(ownerUserId: number, birthId: string): Horse?
		integer(ownerUserId, 1, MAX_SAFE_INTEGER, "ownerUserId")
		local id = byBirthId[identifier(birthId, "birthId")]
		return if id then get(ownerUserId, id) else nil
	end

	local function createFoal(ownerUserId: number, birthId: string, profile: HorseProfile): Horse
		local existing = getBirth(ownerUserId, birthId)
		if existing then
			assert(existing.profile.sireId == profile.sireId and existing.profile.damId == profile.damId
				and existing.profile.sex == profile.sex and existing.profile.coatId == profile.coatId
				and existing.profile.breedId == profile.breedId, "birthId pertence a outro nascimento")
			releaseCapacity(ownerUserId, "birth", birthId)
			return existing
		end
		assert(byBirthId[birthId] == nil, "birthId de cavalo duplicado")
		local sire = assert(get(ownerUserId, assert(profile.sireId, "nascimento sem pai")), "pai fora do plantel")
		local dam = assert(get(ownerUserId, assert(profile.damId, "nascimento sem mãe")), "mãe fora do plantel")
		assert(sire.profile.sex == "stallion" and dam.profile.sex == "mare", "sexos dos progenitores incompatíveis")
		assert(profile.bornAt > sire.profile.bornAt and profile.bornAt > dam.profile.bornAt, "idade do potro incompatível")
		local child = register(ownerUserId, profile, birthId, nil, nil)
		releaseCapacity(ownerUserId, "birth", birthId)
		return child
	end

	local function getCapture(id: string): Horse?
		local horseId = byCaptureId[identifier(id, "captureId")]
		return if horseId then byId[horseId] else nil
	end

	local function createCaptured(owner: number, origin: CaptureOrigin, profile: HorseProfile, vitals: CareVitals): Horse
		integer(owner, 1, MAX_SAFE_INTEGER, "ownerUserId")
		assert(origin.originalOwner == owner, "proprietário da captura incompatível")
		local previous = getCapture(origin.id)
		if previous then
			local saved = assert(previous.captureOrigin)
			assert(saved.originalOwner == owner and saved.region == origin.region and saved.acquiredAt == origin.acquiredAt,
				"captureId pertence a outra aquisição")
			return previous
		end
		assert(profile.sireId == nil and profile.damId == nil, "captura sem pedigree registrado")
		assert(canAcquire(owner, "capture", origin.id), "plantel sem capacidade")
		local horse = register(owner, profile, nil, origin, vitals)
		releaseCapacity(owner, "capture", origin.id)
		return horse
	end

	local function replaceState(horse: Horse, nextState: HorseState): Horse
		return table.freeze({
			id = horse.id,
			ownerUserId = horse.ownerUserId,
			createdAt = horse.createdAt,
			birthId = horse.birthId,
			captureOrigin = horse.captureOrigin,
			pastOwners = horse.pastOwners,
			lastTrade = horse.lastTrade,
			profile = horse.profile,
			state = nextState,
		})
	end

	local function current(ownerUserId: number, horseId: string, expected: CareVitals): Horse
		local horse = assert(get(ownerUserId, horseId), "cavalo inexistente ou de outro proprietário")
		assert(rawequal(horse.state, expected), "estado do cavalo mudou")
		return horse
	end

	local function commitCareVitals(
		ownerUserId: number, horseId: string, expected: CareVitals, vitals: CareVitals, consume: (() -> ())?
	)
		local horse = current(ownerUserId, horseId, expected)
		local updated = replaceState(horse, makeState(object(vitals, "vitals"), horse.state.experience,
			horse.state.trainingReward))
		if consume then
			consume()
		end
		byId[horseId] = updated
	end

	local function commitTraining(
		ownerUserId: number, horseId: string, expected: CareVitals, vitals: CareVitals,
		previousReward: number, sequence: number, gain: number
	)
		local horse = current(ownerUserId, horseId, expected)
		assert((horse.state.trainingReward or 0) == previousReward, "recompensa de treino fora de sequência")
		integer(sequence, previousReward + 1, MAX_SAFE_INTEGER, "sequence")
		integer(gain, 0, MAX_SAFE_INTEGER - horse.state.experience, "experiência de treino")
		byId[horseId] = replaceState(horse, makeState(object(vitals, "vitals"), horse.state.experience + gain, sequence))
	end

	local function find(horseId: string): Horse?
		return byId[identifier(horseId, "horseId")]
	end

	local function historical(ownerUserId: number, horseId: string): Horse?
		integer(ownerUserId, 1, MAX_SAFE_INTEGER, "ownerUserId")
		local horse = find(horseId)
		if horse and (horse.ownerUserId == ownerUserId or (horse.pastOwners and table.find(horse.pastOwners, ownerUserId))) then
			return horse
		end
		return nil
	end

	local function historicalBirth(ownerUserId: number, birthId: string): Horse?
		local horseId = byBirthId[identifier(birthId, "birthId")]
		return if horseId then historical(ownerUserId, horseId) else nil
	end

	local function prepareTransfer(from: number, to: number, id: string, tradeId: string): () -> ()
		integer(to, 1, MAX_SAFE_INTEGER, "comprador")
		assert(from ~= to, "mesmo proprietário")
		identifier(tradeId, "tradeId")
		assert(canAcquire(to, "purchase", tradeId), "plantel sem capacidade")
		local horse = assert(get(from, id), "cavalo fora do plantel")
		local history = table.clone(horse.pastOwners or {})
		if not table.find(history, from) then
			table.insert(history, from)
		end
		local replacement: Horse = table.freeze({
			id = id, ownerUserId = to, createdAt = horse.createdAt, birthId = horse.birthId,
			captureOrigin = horse.captureOrigin,
			profile = horse.profile, state = horse.state, pastOwners = table.freeze(history), lastTrade = tradeId,
		})
		return function()
			assert(byId[id] == horse, "registro de cavalo mudou")
			reserveCapacity(to, "purchase", tradeId)
			byId[id] = replacement
			releaseCapacity(to, "purchase", tradeId)
		end
	end

	local function list(ownerUserId: number): { Horse }
		integer(ownerUserId, 1, MAX_SAFE_INTEGER, "ownerUserId")
		local horses: { Horse } = {}
		for _, horse in pairs(byId) do
			if horse and horse.ownerUserId == ownerUserId then
				table.insert(horses, horse)
			end
		end
		return sortById(horses)
	end

	local function snapshot(): Snapshot
		local horses: { Horse } = {}
		for _, horse in pairs(byId) do
			if horse then
				table.insert(horses, horse)
			end
		end
		return { schemaVersion = SCHEMA_VERSION, horses = sortById(horses) }
	end

	local function restore(value: unknown)
		assert(next(byId) == nil and value ~= nil, "registro de cavalos já inicializado ou ausente")
		local staged = new(dependencies, value).snapshot()
		for _, horse in ipairs(staged.horses) do insert(horse) end
	end

	return table.freeze({
		create = create, createFoal = createFoal, getBirth = getBirth, get = get,
		createCaptured = createCaptured, getCapture = getCapture, canAcquire = canAcquire,
		reserveCapacity = reserveCapacity, retainCapacity = retainCapacity, releaseCapacity = releaseCapacity,
		list = list, find = find, historical = historical, historicalBirth = historicalBirth, prepareTransfer = prepareTransfer,
		snapshot = snapshot, restore = restore, commitCareVitals = commitCareVitals, commitTraining = commitTraining,
	})
end

return table.freeze({ new = new })
