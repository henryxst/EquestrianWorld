--!strict

local BreedCatalog = require("../src/shared/catalog/BreedCatalog")
local HorseRegistry = require("../src/server/horses/HorseRegistry")

local BREED = "mangalarga_marchador"
local NOW = 1_800_000_000
local OWNER = 42
local OTHER_OWNER = 77

local function dependencies(ids: { string }): HorseRegistry.Dependencies
	local index = 0
	return {
		generateId = function(): string
			index += 1
			return assert(ids[index], "faltou um identificador de teste")
		end,
		now = function(): number
			return NOW
		end,
		hasBreed = function(breedId: string): boolean
			return BreedCatalog.get(breedId) ~= nil
		end,
	}
end

local function profile()
	return {
		name = "Auróra",
		breedId = BREED,
		sex = "mare" :: "mare" | "stallion",
		bornAt = NOW - 1_000,
		heightCm = 150,
		weightKg = 440,
		coatId = "castanha",
		markings = { "estrela" },
		temperamentId = "atenta",
		attributes = { speed = 44, endurance = 63, agility = 57 },
		sireId = "sire",
		damId = "dam",
	}
end

local function withState(horse: HorseRegistry.Horse, state: HorseRegistry.HorseState): HorseRegistry.Horse
	return {
		id = horse.id,
		ownerUserId = horse.ownerUserId,
		createdAt = horse.createdAt,
		profile = horse.profile,
		state = state,
	}
end

local function expectRejection(fragment: string, action: () -> ())
	local ok, message = pcall(action)
	assert(not ok, "esperava rejeição de " .. fragment)
	assert(string.find(tostring(message), fragment, 1, true), tostring(message))
end

local passed, failed = 0, 0
local function test(name: string, action: () -> ())
	local ok, message = pcall(action)
	if ok then
		passed += 1
		print("PASS " .. name)
	else
		failed += 1
		print("FAIL " .. name .. ": " .. tostring(message))
	end
end

test("catálogo retorna apenas a raça cadastrada", function()
	local breed = assert(BreedCatalog.get(BREED))
	assert(breed.id == BREED and breed.name == "Mangalarga Marchador")
	assert(BreedCatalog.get("outra_raca") == nil)
	assert(table.isfrozen(breed))
end)

test("cria e consulta um cavalo com estado inicial do servidor", function()
	local registry = HorseRegistry.new(dependencies({ "horse_1" }))
	local horse = registry.create(OWNER, profile())
	assert(horse.id == "horse_1" and horse.ownerUserId == OWNER and horse.createdAt == NOW)
	assert(horse.profile.name == "Auróra" and horse.profile.attributes.endurance == 63)
	assert(horse.profile.sireId == "sire" and horse.profile.damId == "dam")
	assert(horse.state.health == 100 and horse.state.energy == 100)
	assert(horse.state.trust == 0 and horse.state.experience == 0)
	assert(registry.get(OWNER, horse.id) == horse)
end)

test("aceita cadastro sem linhagem conhecida nem marcações", function()
	local registry = HorseRegistry.new(dependencies({ "horse_1" }))
	local draft: HorseRegistry.HorseProfile = {
		name = "Aurora",
		breedId = BREED,
		sex = "mare",
		bornAt = NOW,
		heightCm = 120,
		weightKg = 250,
		coatId = "castanha",
		markings = {},
		temperamentId = "atenta",
		attributes = { speed = 44, endurance = 63, agility = 57 },
	}
	local horse = registry.create(OWNER, draft)
	assert(horse.profile.sireId == nil and horse.profile.damId == nil and #horse.profile.markings == 0)
end)

test("isola consultas por proprietário e ordena a lista por ID", function()
	local registry = HorseRegistry.new(dependencies({ "z", "a", "b" }))
	local first = registry.create(OWNER, profile())
	local second = registry.create(OWNER, profile())
	local third = registry.create(OTHER_OWNER, profile())
	assert(registry.get(OWNER, third.id) == nil)
	assert(registry.get(OTHER_OWNER, first.id) == nil)
	assert(registry.get(OWNER, "missing") == nil)
	local owned = registry.list(OWNER)
	assert(#owned == 2 and owned[1] == second and owned[2] == first)
	assert(#registry.list(OTHER_OWNER) == 1)
	assert(#registry.list(100) == 0)
end)

test("não compartilha o perfil de entrada nem permite mutar registros retornados", function()
	local registry = HorseRegistry.new(dependencies({ "horse_1" }))
	local draft = profile()
	local horse = registry.create(OWNER, draft)
	draft.markings[1] = "lista"
	draft.attributes.speed = 10
	draft.name = "Outra"
	assert(horse.profile.markings[1] == "estrela" and horse.profile.attributes.speed == 44)
	assert(horse.profile.name == "Auróra")
	assert(table.isfrozen(horse) and table.isfrozen(horse.profile) and table.isfrozen(horse.state))
	assert(table.isfrozen(horse.profile.markings) and table.isfrozen(horse.profile.attributes))
	table.clear(registry.list(OWNER))
	table.clear(registry.snapshot().horses)
	assert(registry.get(OWNER, horse.id) == horse)
end)

test("rejeita colisão de ID sem sobrescrever o primeiro registro", function()
	local registry = HorseRegistry.new(dependencies({ "same", "same" }))
	local original = registry.create(OWNER, profile())
	expectRejection("id de cavalo duplicado", function()
		registry.create(OTHER_OWNER, profile())
	end)
	assert(registry.get(OWNER, original.id) == original)
	assert(#registry.list(OTHER_OWNER) == 0)
end)

test("rejeita proprietário fora do intervalo de inteiros seguros", function()
	for _, value in ipairs({ 0, -1, 0.5, math.huge, 0 / 0, 2 ^ 53 }) do
		local registry = HorseRegistry.new(dependencies({ "horse_1" }))
		expectRejection("ownerUserId", function()
			registry.create(value, profile())
		end)
		expectRejection("ownerUserId", function()
			registry.get(value, "horse_1")
		end)
		expectRejection("ownerUserId", function()
			registry.list(value)
		end)
		assert(#registry.snapshot().horses == 0)
	end
end)

test("rejeita identificadores inválidos na criação e consulta", function()
	local registry = HorseRegistry.new(dependencies({ "id com espaço" }))
	expectRejection("id inválido", function()
		registry.create(OWNER, profile())
	end)
	expectRejection("horseId inválido", function()
		registry.get(OWNER, "")
	end)
end)

test("rejeita nome vazio, UTF-8 inválido e caracteres de controle", function()
	for _, value in ipairs({ "  ", "\255", "nome\n", string.rep("a", 97) }) do
		local registry = HorseRegistry.new(dependencies({ "horse_1" }))
		local draft = profile()
		draft.name = value
		expectRejection("name inválido", function()
			registry.create(OWNER, draft)
		end)
	end
end)

test("rejeita raça desconhecida e categoria sexual inválida", function()
	local registry = HorseRegistry.new(dependencies({ "a", "b" }))
	local draft = profile()
	draft.breedId = "desconhecida"
	expectRejection("breedId desconhecido", function()
		registry.create(OWNER, draft)
	end)
	draft.breedId = BREED
	local malformed: any = draft
	malformed.sex = "invalid"
	expectRejection("sex inválido", function()
		registry.create(OWNER, draft)
	end)
end)

test("rejeita atributos fora da faixa, fracionários e não finitos", function()
	for _, value in ipairs({ -1, 101, 0.5, math.huge, 0 / 0 }) do
		local registry = HorseRegistry.new(dependencies({ "horse_1" }))
		local draft = profile()
		draft.attributes.speed = value
		expectRejection("speed", function()
			registry.create(OWNER, draft)
		end)
	end
end)

test("aceita os limites inclusivos de dimensões e atributos", function()
	local registry = HorseRegistry.new(dependencies({ "small", "large" }))
	local draft = profile()
	draft.heightCm, draft.weightKg = 30, 10
	draft.attributes.agility, draft.attributes.speed = 0, 100
	assert(registry.create(OWNER, draft).profile.weightKg == 10)
	draft.heightCm, draft.weightKg = 300, 2000
	assert(registry.create(OWNER, draft).profile.heightCm == 300)
end)

test("rejeita idade futura, altura e peso fora dos limites", function()
	local registry = HorseRegistry.new(dependencies({ "a", "b", "c" }))
	local draft = profile()
	draft.bornAt = NOW + 1
	expectRejection("bornAt", function()
		registry.create(OWNER, draft)
	end)
	draft.bornAt, draft.heightCm = NOW, 29
	expectRejection("heightCm", function()
		registry.create(OWNER, draft)
	end)
	draft.heightCm, draft.weightKg = 150, 2001
	expectRejection("weightKg", function()
		registry.create(OWNER, draft)
	end)
end)

test("rejeita marcações duplicadas, esparsas ou acima do limite", function()
	local registry = HorseRegistry.new(dependencies({ "a", "b", "c" }))
	local draft = profile()
	draft.markings = { "estrela", "estrela" }
	expectRejection("marking duplicada", function()
		registry.create(OWNER, draft)
	end)
	draft.markings = { [2] = "estrela" }
	expectRejection("lista contínua", function()
		registry.create(OWNER, draft)
	end)
	draft.markings = {}
	for index = 1, 17 do
		draft.markings[index] = "mark_" .. index
	end
	expectRejection("excede o limite", function()
		registry.create(OWNER, draft)
	end)
end)

test("rejeita autorreferência e progenitor repetido na linhagem", function()
	local registry = HorseRegistry.new(dependencies({ "a", "b" }))
	local draft = profile()
	draft.sireId = "a"
	expectRejection("próprio cavalo", function()
		registry.create(OWNER, draft)
	end)
	draft.sireId = draft.damId
	expectRejection("mesmo progenitor", function()
		registry.create(OWNER, draft)
	end)
end)

test("serializa e restaura registros com ordenação estável e estado salvo", function()
	local original = HorseRegistry.new(dependencies({ "z", "a" }))
	original.create(OWNER, profile())
	original.create(OTHER_OWNER, profile())
	local snapshot = original.snapshot()
	assert(snapshot.schemaVersion == 1 and #snapshot.horses == 2)
	assert(snapshot.horses[1].id == "a" and snapshot.horses[2].id == "z")

	local state = { health = 95, energy = 12, experience = 73, trust = 6, trainingReward = nil :: number? }
	snapshot.horses[1] = withState(snapshot.horses[1], state)

	local restored = HorseRegistry.new(dependencies({}), snapshot)
	local horse = assert(restored.get(OTHER_OWNER, "a"))
	assert(horse.profile.name == "Auróra" and horse.profile.markings[1] == "estrela")
	assert(horse.profile.attributes.speed == 44 and horse.profile.damId == "dam")
	assert(horse.state.energy == 12 and horse.state.experience == 73)
	assert(restored.get(OWNER, "a") == nil and #restored.list(OWNER) == 1)
	state.energy = 0
	table.clear(snapshot.horses)
	assert(horse.state.energy == 12 and #restored.snapshot().horses == 2)
end)

test("restaura snapshot vazio e rejeita versões desconhecidas", function()
	local deps = dependencies({})
	local empty = HorseRegistry.new(deps)
	assert(#HorseRegistry.new(deps, empty.snapshot()).snapshot().horses == 0)
	for _, version in ipairs({ 0, 2, "1" }) do
		expectRejection("schemaVersion", function()
			HorseRegistry.new(deps, { schemaVersion = version, horses = {} })
		end)
	end
end)

test("rejeita snapshots com registros repetidos ou listas inválidas", function()
	local deps = dependencies({ "dup" })
	local original = HorseRegistry.new(deps)
	local horse = original.create(OWNER, profile())
	expectRejection("id de cavalo duplicado", function()
		HorseRegistry.new(deps, { schemaVersion = 1, horses = { horse, horse } })
	end)
	expectRejection("chave inválida", function()
		HorseRegistry.new(deps, { schemaVersion = 1, horses = { label = horse } })
	end)
	expectRejection("lista contínua", function()
		HorseRegistry.new(deps, { schemaVersion = 1, horses = { [2] = horse } })
	end)
end)

test("rejeita snapshots com dados de domínio corrompidos", function()
	local deps = dependencies({ "a" })
	local original = HorseRegistry.new(deps)
	local horse = original.create(OWNER, profile())
	local record = withState(horse, { health = 100, energy = -1, experience = 0, trust = 0 })
	expectRejection("energy", function()
		HorseRegistry.new(deps, { schemaVersion = 1, horses = { record } })
	end)
end)

test("rejeita tabelas cuja metatable pode fabricar campos", function()
	local registry = HorseRegistry.new(dependencies({ "a" }))
	local payload = setmetatable({}, { __index = profile() })
	expectRejection("tabela simples", function()
		registry.create(OWNER, payload :: any)
	end)
end)

print(string.format("%d aprovados, %d reprovados", passed, failed))
assert(failed == 0, "a suíte contém falhas")
