--!strict

local HorseCare = require("../src/server/care/HorseCare")
local HorseRegistry = require("../src/server/horses/HorseRegistry")
local Inventory = require("../src/server/inventory/Inventory")
local ItemCatalog = require("../src/shared/catalog/ItemCatalog")
local BreedCatalog = require("../src/shared/catalog/BreedCatalog")

local OWNER, OTHER = 42, 77
local HORSE, SECOND, FOREIGN = "aurora", "brisa", "estrangeira"
local BREED = "mangalarga_marchador"
local START = 10_000

local function fixture(config: HorseCare.Config?, savedHorses: HorseRegistry.Snapshot?)
	local time = { at = START, roll = 0, failRemoval = false }
	local horseIds = { HORSE, SECOND, FOREIGN }
	local horseIndex = 0
	local horses = HorseRegistry.new({
		now = function() return time.at end,
		generateId = function()
			horseIndex += 1
			return horseIds[horseIndex]
		end,
		hasBreed = function(id) return BreedCatalog.get(id) ~= nil end,
	}, savedHorses)
	if not savedHorses then
		local profile: HorseRegistry.HorseProfile = {
			name = "Égua de teste", breedId = BREED, sex = "mare", bornAt = START - 100,
			coatId = "castanha", markings = {}, heightCm = 145, weightKg = 400, temperamentId = "atenta",
			attributes = { speed = 40, endurance = 50, agility = 45 },
		}
		horses.create(OWNER, profile)
		horses.create(OWNER, profile)
		horses.create(OTHER, profile)
	end

	local nextItem = 0
	local inventory = Inventory.new({
		catalogVersion = ItemCatalog.version,
		getItem = ItemCatalog.get,
		generateId = function()
			nextItem += 1
			return "item_" .. nextItem
		end,
		getHorseBreed = function(owner, id)
			local horse = horses.get(owner, id)
			return if horse then horse.profile.breedId else nil
		end,
	})
	inventory.create(OWNER, 20)
	inventory.create(OTHER, 6)

	local function newCare()
		return HorseCare.new({
			now = function() return time.at end,
			random = function() return time.roll end,
			getHorse = horses.get,
			commitCareVitals = horses.commitCareVitals,
			has = inventory.has,
			remove = function(owner, item, quantity)
				assert(not time.failRemoval, "falha de consumo simulada")
				inventory.remove(owner, item, quantity)
			end,
			getIndividual = inventory.getIndividual,
		}, config)
	end

	return { horses = horses, inventory = inventory, care = newCare(), time = time, newCare = newCare }
end

local function expectRejection(fragment: string, call: () -> ())
	local ok, message = pcall(call)
	assert(not ok, "esperava rejeição de " .. fragment)
	assert(string.find(tostring(message), fragment, 1, true), tostring(message))
end

local passed, failed = 0, 0
local function test(name: string, call: () -> ())
	local ok, message = pcall(call)
	if ok then
		passed += 1
		print("PASS " .. name)
	else
		failed += 1
		print("FAIL " .. name .. ": " .. tostring(message))
	end
end

test("inicializa as necessidades e lê os vitais oficiais sem expor estado interno", function()
	local f = fixture()
	local initial = f.care.create(OWNER, HORSE)
	assert(initial.vitals.health == 100 and initial.vitals.energy == 100 and initial.vitals.trust == 0)
	assert(initial.state.needs.satiety == 100 and initial.state.needs.hooves == 100)
	assert(initial.state.needs.fitness == 40 and initial.state.needs.bodyCondition == 70)
	assert(initial.state.lastUpdatedAt == START and initial.state.resting)
	assert(initial.canWork and initial.movementFactor == 1)
	initial.state.needs.satiety = 0
	assert(f.care.get(OWNER, HORSE).state.needs.satiety == 100)
	expectRejection("já inicializados", function() f.care.create(OWNER, HORSE) end)
end)

test("acumula frações, aplica tempo uma vez e não altera outros cavalos", function()
	local f = fixture()
	f.care.create(OWNER, HORSE)
	f.care.create(OWNER, SECOND)
	f.time.at += 30
	local partial = f.care.advance(OWNER, HORSE, "heat")
	assert(partial.state.carrySeconds == 30 and partial.state.needs.hydration == 100)
	f.time.at += 30
	local result = f.care.advance(OWNER, HORSE, "heat")
	assert(result.state.carrySeconds == 0 and result.state.needs.hydration == 97)
	assert(result.state.needs.satiety == 99 and result.state.needs.hygiene == 98)
	assert(result.state.needs.hooves == 99)
	assert(f.care.advance(OWNER, HORSE, "heat").state.needs.hydration == 97)
	assert(f.care.get(OWNER, SECOND).state.needs.hydration == 100)
end)

test("limita tempo offline, atualiza o marco e aceita configuração controlada", function()
	local f = fixture({ tickSeconds = 60, offlineCapSeconds = 120, needMax = 80, historyLimit = 4 })
	f.care.create(OWNER, HORSE)
	f.time.at += 86400
	local result = f.care.advance(OWNER, HORSE)
	assert(result.state.lastUpdatedAt == START + 86400 and result.state.needs.satiety == 78)
	assert(f.care.advance(OWNER, HORSE).state.needs.satiety == 78)
	f.time.at += 60
	assert(f.care.advance(OWNER, HORSE).state.needs.satiety == 77)
	expectRejection("tickSeconds", function()
		fixture({ tickSeconds = 0, offlineCapSeconds = 120, needMax = 80, historyLimit = 4 })
	end)
	expectRejection("offlineCapSeconds", function()
		fixture({ tickSeconds = 60, offlineCapSeconds = math.huge, needMax = 80, historyLimit = 4 })
	end)
end)

test("usa abrigo e preserva saúde durante um intervalo offline acima do teto", function()
	local f = fixture()
	f.care.create(OWNER, HORSE)
	f.care.act(OWNER, HORSE, { kind = "exposure", sequence = 1, conditionId = "ticks" }, "pasture")
	f.time.at += 86_400
	local result = f.care.advance(OWNER, HORSE, "heat")
	assert(result.state.needs.hydration == 40)
	assert(assert(result.state.conditions.ticks).severity == 68 and result.vitals.health == 100)
	f.time.at += 60
	assert(f.care.advance(OWNER, HORSE).vitals.health == 99)
end)

test("rejeita relógio regressivo, horários inválidos e ambiente desconhecido", function()
	local f = fixture()
	f.care.create(OWNER, HORSE)
	f.time.at -= 1
	expectRejection("regressivo", function() f.care.advance(OWNER, HORSE) end)
	expectRejection("regressivo", function() f.care.act(OWNER, HORSE, { kind = "rest", sequence = 1 }) end)
	f.time.at = -math.huge
	expectRejection("clock", function() f.care.advance(OWNER, HORSE) end)
	f.time.at = 0 / 0
	expectRejection("clock", function() f.care.advance(OWNER, HORSE) end)
	f.time.at = START
	expectRejection("ambiente inválido", function() f.care.advance(OWNER, HORSE, "untrusted") end)
	assert(f.care.get(OWNER, HORSE).state.lastUpdatedAt == START)
end)

test("consome a quantidade definida dos sete alimentos do inventário", function()
	for _, item in ipairs({ "feno", "capim", "racao", "aveia", "cenoura", "maca", "suplemento" }) do
		local f = fixture()
		f.care.create(OWNER, HORSE)
		f.inventory.add(OWNER, item, 2)
		local nextAction = 1
		if item == "suplemento" then
			for sequence = 1, 5 do
				f.care.act(OWNER, HORSE, { kind = "activity", sequence = sequence, activity = "walk" })
				f.time.at += 60
			end
			nextAction = 6
		end
		f.time.at += 1200
		local result = f.care.act(OWNER, HORSE, { kind = "feed", sequence = nextAction, itemId = item, amount = 1 })
		assert(result.state.needs.satiety > 75 and result.state.needs.satiety <= 100)
		assert(f.inventory.quantity(OWNER, item) == 1)
		assert(result.state.history[#result.state.history].detail == item)
	end
	local f = fixture()
	f.care.create(OWNER, HORSE)
	f.inventory.add(OWNER, "feno", 4)
	f.time.at += 1800
	local result = f.care.act(OWNER, HORSE, { kind = "feed", sequence = 1, itemId = "feno", amount = 2 })
	assert(result.state.needs.satiety == 94 and f.inventory.quantity(OWNER, "feno") == 2)
end)

test("recusa alimentar por saciedade, item errado, porção inválida ou falta de estoque", function()
	local f = fixture()
	f.care.create(OWNER, HORSE)
	f.inventory.add(OWNER, "feno", 1)
	f.inventory.add(OWNER, "madeira", 2)
	local request = { kind = "feed", sequence = 1, itemId = "feno", amount = 1 }
	expectRejection("saciedade completa", function() f.care.act(OWNER, HORSE, request) end)
	f.time.at += 600
	for _, amount in ipairs({ 0, -1, 1.5, 4, math.huge, 0 / 0 }) do
		request.amount = amount
		expectRejection("amount", function() f.care.act(OWNER, HORSE, request) end)
	end
	request.amount = 2
	expectRejection("item indisponível", function() f.care.act(OWNER, HORSE, request) end)
	request.itemId = "madeira"
	expectRejection("alimento incompatível", function() f.care.act(OWNER, HORSE, request) end)
	assert(f.inventory.quantity(OWNER, "madeira") == 2 and f.inventory.quantity(OWNER, "feno") == 1)
	assert(f.care.get(OWNER, HORSE).state.lastUpdatedAt == START)
end)

test("deteriora e recupera a condição corporal de acordo com alimentação e descanso", function()
	local f = fixture()
	f.care.create(OWNER, HORSE)
	for _ = 1, 2 do
		f.time.at += 3600
		f.care.advance(OWNER, HORSE)
	end
	local weakened = f.care.get(OWNER, HORSE)
	assert(weakened.state.needs.satiety == 0 and weakened.state.needs.bodyCondition < 70)
	f.inventory.add(OWNER, "racao", 6)
	for sequence = 1, 3 do
		if sequence > 1 then
			f.time.at += 120
		end
		f.care.act(OWNER, HORSE, { kind = "feed", sequence = sequence, itemId = "racao", amount = 2 })
	end
	f.time.at += 60
	assert(f.care.advance(OWNER, HORSE).state.needs.bodyCondition > weakened.state.needs.bodyCondition)
end)

test("valida restrições do alimento antes do consumo", function()
	local f = fixture()
	f.care.create(OWNER, HORSE)
	f.inventory.add(OWNER, "suplemento", 1)
	f.time.at += 120
	expectRejection("restrito", function()
		f.care.act(OWNER, HORSE, { kind = "feed", sequence = 1, itemId = "suplemento", amount = 1 })
	end)
	assert(f.inventory.quantity(OWNER, "suplemento") == 1)
end)

test("rejeita replay, avanço de sequência e repetição dentro do cooldown", function()
	local f = fixture()
	f.care.create(OWNER, HORSE)
	f.inventory.add(OWNER, "feno", 3)
	f.time.at += 1200
	local request = { kind = "feed", sequence = 1, itemId = "feno", amount = 1 }
	f.care.act(OWNER, HORSE, request)
	expectRejection("sequência", function() f.care.act(OWNER, HORSE, request) end)
	request.sequence = 3
	expectRejection("sequência", function() f.care.act(OWNER, HORSE, request) end)
	request.sequence = 2
	expectRejection("intervalo de espera", function() f.care.act(OWNER, HORSE, request) end)
	assert(f.inventory.quantity(OWNER, "feno") == 2)
	f.time.at += 120
	f.care.act(OWNER, HORSE, request)
	assert(f.inventory.quantity(OWNER, "feno") == 1)
end)

test("preserva inventário, vitais e marco temporal quando consumir falha", function()
	local f = fixture()
	f.care.create(OWNER, HORSE)
	local original = assert(f.horses.get(OWNER, HORSE))
	f.inventory.add(OWNER, "feno", 1)
	f.time.at += 600
	f.time.failRemoval = true
	local request = { kind = "feed", sequence = 1, itemId = "feno", amount = 1 }
	expectRejection("consumo simulada", function() f.care.act(OWNER, HORSE, request) end)
	assert(f.horses.get(OWNER, HORSE) == original)
	assert(f.care.get(OWNER, HORSE).state.lastUpdatedAt == START)
	assert(f.inventory.quantity(OWNER, "feno") == 1)
	f.time.failRemoval = false
	f.care.act(OWNER, HORSE, request)
	assert(f.inventory.quantity(OWNER, "feno") == 0)
end)

test("o registro publica vitais autorizados sem alterar referências nem experiência", function()
	local f = fixture()
	local original = assert(f.horses.get(OWNER, HORSE))
	local nextVitals = { health = 95, energy = 75, trust = 4 }
	local consumed = false
	local function consume() consumed = true end
	expectRejection("outro proprietário", function()
		f.horses.commitCareVitals(OTHER, HORSE, original.state, nextVitals, consume)
	end)
	expectRejection("health", function()
		f.horses.commitCareVitals(OWNER, HORSE, original.state, { health = -1, energy = 90, trust = 4 }, consume)
	end)
	assert(not consumed and f.horses.get(OWNER, HORSE) == original)
	f.horses.commitCareVitals(OWNER, HORSE, original.state, nextVitals, consume)
	local updated = assert(f.horses.get(OWNER, HORSE))
	assert(consumed and updated ~= original and table.isfrozen(updated.state) and table.isfrozen(updated))
	assert(updated.state.health == 95 and updated.state.experience == original.state.experience)
	assert(updated.profile == original.profile and original.state.health == 100)
	consumed = false
	expectRejection("estado do cavalo mudou", function()
		f.horses.commitCareVitals(OWNER, HORSE, original.state, nextVitals, consume)
	end)
	assert(not consumed)
end)

test("hidrata em bebedouro, rio e recipiente, com consumo só do recipiente", function()
	local f = fixture()
	f.care.create(OWNER, HORSE)
	local action = { kind = "water", sequence = 1, source = "container" }
	expectRejection("hidratação completa", function() f.care.act(OWNER, HORSE, action) end)
	f.time.at += 1800
	expectRejection("item indisponível", function() f.care.act(OWNER, HORSE, action) end)
	f.inventory.add(OWNER, "porcao_agua", 1)
	assert(f.care.act(OWNER, HORSE, action).state.needs.hydration == 85)
	assert(f.inventory.quantity(OWNER, "porcao_agua") == 0)
	f.time.at += 60
	action.sequence, action.source = 2, "river"
	assert(f.care.act(OWNER, HORSE, action).state.needs.hydration == 100)
	f.time.at += 60
	action.sequence, action.source = 3, "trough"
	assert(f.care.act(OWNER, HORSE, action).state.needs.hydration == 100)
end)

test("agrava desidratação progressivamente e recupera sem morte permanente", function()
	local f = fixture()
	f.care.create(OWNER, HORSE)
	f.time.at += 1800
	local onset = f.care.advance(OWNER, HORSE, "heat")
	local first = assert(onset.state.conditions.dehydration)
	assert(first.severity > 0 and onset.state.needs.hydration == 10 and not onset.canWork)
	f.time.at += 3600
	local worse = f.care.advance(OWNER, HORSE, "heat")
	assert(assert(worse.state.conditions.dehydration).severity > first.severity)
	assert(worse.vitals.health < 100 and worse.movementFactor < 1)
	f.time.at += 3600
	assert(f.care.advance(OWNER, HORSE, "heat").vitals.health == 1)
	for sequence = 1, 4 do
		f.time.at += 60
		f.care.act(OWNER, HORSE, { kind = "water", sequence = sequence, source = "trough" })
	end
	f.time.at += 1800
	local recovered = f.care.advance(OWNER, HORSE)
	assert(recovered.state.conditions.dehydration == nil and recovered.state.needs.hydration >= 40)
	assert(recovered.vitals.health >= 1)
end)

test("atividade reduz energia oficial, acumula fadiga e permite recuperação", function()
	local f = fixture()
	f.care.create(OWNER, HORSE)
	local result: HorseCare.Assessment? = nil
	for sequence = 1, 4 do
		result = f.care.act(OWNER, HORSE, { kind = "activity", sequence = sequence, activity = "gallop" })
		f.time.at += 60
	end
	local fatigued = assert(result)
	assert(fatigued.vitals.energy == 32 and assert(f.horses.get(OWNER, HORSE)).state.energy == 32)
	assert(fatigued.state.needs.fatigue == 88 and not fatigued.canWork)
	expectRejection("sem condição", function()
		f.care.act(OWNER, HORSE, { kind = "activity", sequence = 5, activity = "walk" })
	end)
	local rest = f.care.act(OWNER, HORSE, { kind = "rest", sequence = 5 })
	assert(rest.state.conditions.exhaustion and rest.state.resting)
	f.time.at += 1200
	local recovered = f.care.advance(OWNER, HORSE)
	assert(recovered.vitals.energy == 92 and recovered.state.needs.fatigue == 8 and recovered.canWork)
end)

test("higiene usa escova e limpador reutilizáveis e consome água e pano", function()
	local f = fixture()
	f.care.create(OWNER, HORSE)
	local brush = f.inventory.add(OWNER, "escova_macia", 1)[1]
	f.inventory.add(OWNER, "limpador_casco", 1)
	f.inventory.add(OWNER, "porcao_agua", 1)
	f.inventory.add(OWNER, "pano_limpeza", 1)
	f.time.at += 3000
	local dirty = f.care.advance(OWNER, HORSE, "pasture")
	assert(dirty.state.needs.hygiene == 0)
	expectRejection("método de higiene", function()
		f.care.act(OWNER, HORSE, { kind = "groom", sequence = 1, method = "invalid" })
	end)
	expectRejection("escova indisponível", function()
		f.care.act(OWNER, HORSE, { kind = "groom", sequence = 1, method = "brush", instanceId = "desconhecida" })
	end)
	local groomed = f.care.act(OWNER, HORSE, { kind = "groom", sequence = 1, method = "brush", instanceId = brush })
	assert(groomed.state.needs.hygiene == 20 and groomed.vitals.trust == 1)
	assert(assert(f.inventory.getIndividual(OWNER, brush)).durability == 50)
	f.time.at += 90
	local cleaned = f.care.act(OWNER, HORSE, { kind = "groom", sequence = 2, method = "hoof_cleaning" })
	assert(cleaned.state.needs.hooves == 75 and f.inventory.quantity(OWNER, "limpador_casco") == 1)
	f.time.at += 90
	f.care.act(OWNER, HORSE, { kind = "groom", sequence = 3, method = "bath" })
	f.time.at += 90
	local wiped = f.care.act(OWNER, HORSE, { kind = "groom", sequence = 4, method = "wipe" })
	assert(wiped.state.needs.hygiene > 20 and wiped.vitals.trust == 4)
	assert(f.inventory.quantity(OWNER, "porcao_agua") == 0 and f.inventory.quantity(OWNER, "pano_limpeza") == 0)
end)

test("condição de casco surge por descuido e volta a melhorar com limpeza", function()
	local f = fixture()
	f.care.create(OWNER, HORSE)
	f.time.at += 3600
	f.care.advance(OWNER, HORSE, "pasture")
	f.time.at += 1200
	local sore = f.care.advance(OWNER, HORSE, "pasture")
	assert(sore.state.conditions.hoof and sore.state.needs.hooves == 20)
	f.inventory.add(OWNER, "limpador_casco", 1)
	for sequence = 1, 2 do
		f.time.at += 120
		f.care.act(OWNER, HORSE, { kind = "groom", sequence = sequence, method = "hoof_cleaning" })
	end
	f.time.at += 600
	assert(f.care.advance(OWNER, HORSE).state.conditions.hoof == nil)
end)

test("exposição tem aleatoriedade controlada, prevenção em abrigo e recuperação simulada", function()
	local f = fixture()
	f.care.create(OWNER, HORSE)
	f.inventory.add(OWNER, "kit_veterinario", 2)
	f.time.roll = 0.15
	local exposed = { kind = "exposure", sequence = 1, conditionId = "ticks" }
	assert(f.care.act(OWNER, HORSE, exposed, "shelter").state.conditions.ticks == nil)
	f.time.at += 120
	exposed.sequence = 2
	local active = f.care.act(OWNER, HORSE, exposed, "pasture")
	assert(assert(active.state.conditions.ticks).severity == 8 and active.movementFactor < 1)
	assert(HorseCare.describeCondition("ticks") and HorseCare.describeCondition("worms"))
	assert(HorseCare.describeCondition("injury") and not HorseCare.describeCondition("unknown"))
	f.time.at += 120
	exposed.sequence = 3
	expectRejection("já ativa", function() f.care.act(OWNER, HORSE, exposed, "pasture") end)
	local treated = f.care.act(OWNER, HORSE, { kind = "treat", sequence = 3, conditionId = "ticks" })
	assert(assert(treated.state.conditions.ticks).recovering and f.inventory.quantity(OWNER, "kit_veterinario") == 1)
	f.time.at += 180
	assert(f.care.advance(OWNER, HORSE).state.conditions.ticks == nil)
	expectRejection("inativa", function()
		f.care.act(OWNER, HORSE, { kind = "treat", sequence = 4, conditionId = "ticks" })
	end)
	assert(f.inventory.quantity(OWNER, "kit_veterinario") == 1)
end)

test("rejeita exposições inválidas e observa os outros riscos piloto", function()
	local f = fixture()
	f.care.create(OWNER, HORSE)
	f.time.roll = math.huge
	local risk = { kind = "exposure", sequence = 1, conditionId = "injury" }
	expectRejection("aleatoriedade", function() f.care.act(OWNER, HORSE, risk, "pasture") end)
	f.time.roll = 0
	risk.conditionId = "exhaustion"
	expectRejection("depende das necessidades", function() f.care.act(OWNER, HORSE, risk, "pasture") end)
	risk.conditionId = "injury"
	assert(f.care.act(OWNER, HORSE, risk, "pasture").state.conditions.injury)
	risk.sequence, risk.conditionId = 2, "worms"
	f.time.at += 120
	assert(f.care.act(OWNER, HORSE, risk, "pasture").state.conditions.worms)
end)

test("valida propriedade, IDs e ações sem alterar outros animais", function()
	local f = fixture()
	f.care.create(OWNER, HORSE)
	f.care.create(OTHER, FOREIGN)
	f.inventory.add(OTHER, "feno", 1)
	expectRejection("outro proprietário", function() f.care.get(OTHER, HORSE) end)
	expectRejection("outro proprietário", function()
		f.care.act(OTHER, HORSE, { kind = "feed", sequence = 1, itemId = "feno", amount = 1 })
	end)
	expectRejection("horseId", function() f.care.get(OWNER, "!") end)
	expectRejection("ownerUserId", function() f.care.get(0, HORSE) end)
	expectRejection("não inicializados", function() f.care.get(OWNER, SECOND) end)
	expectRejection("ação inválida", function() f.care.act(OWNER, HORSE, { kind = "bad", sequence = 1 }) end)
	expectRejection("tabela simples", function() f.care.act(OWNER, HORSE, setmetatable({}, {})) end)
	assert(f.inventory.quantity(OTHER, "feno") == 1)
	assert(f.care.get(OTHER, FOREIGN).state.actionSequence == 0)
end)

test("restaura necessidades, histórico, condições e vitais a partir dos dois snapshots", function()
	local config = { tickSeconds = 60, offlineCapSeconds = 120, needMax = 100, historyLimit = 2 }
	local src = fixture(config)
	src.care.create(OWNER, HORSE)
	src.care.act(OWNER, HORSE, { kind = "activity", sequence = 1, activity = "marcha" })
	src.care.act(OWNER, HORSE, { kind = "exposure", sequence = 2, conditionId = "injury" }, "pasture")
	src.care.act(OWNER, HORSE, { kind = "rest", sequence = 3 })
	src.time.at += 30
	src.care.advance(OWNER, HORSE)
	local snapshot = src.care.snapshot(OWNER, HORSE)
	assert(#snapshot.state.history == 2 and snapshot.state.history[1].sequence == 2)
	local dst = fixture(config, src.horses.snapshot())
	dst.time.at = src.time.at
	local legacy = dst.newCare().create(OWNER, HORSE)
	assert(legacy.vitals.energy == 92 and legacy.state.needs.satiety == 100)
	local restored = dst.care.restore(OWNER, HORSE, snapshot)
	assert(restored.vitals.energy == 92 and restored.state.carrySeconds == 30)
	assert(restored.state.conditions.injury and restored.state.actionSequence == 3)
	assert(restored.state.lastActions.activity == START)
	snapshot.state.needs.hygiene = 0
	assert(dst.care.get(OWNER, HORSE).state.needs.hygiene == 98)
	expectRejection("sequência", function() dst.care.act(OWNER, HORSE, { kind = "rest", sequence = 3 }) end)
	expectRejection("intervalo de espera", function()
		dst.care.act(OWNER, HORSE, { kind = "activity", sequence = 4, activity = "walk" })
	end)
	expectRejection("já inicializados", function() dst.care.restore(OWNER, HORSE, snapshot) end)
	dst.time.at += 30
	assert(dst.care.advance(OWNER, HORSE).vitals.energy == 95)
end)

test("rejeita snapshot incompatível, adulterado ou fora dos limites", function()
	local f = fixture()
	f.care.create(OWNER, HORSE)
	f.care.act(OWNER, HORSE, { kind = "rest", sequence = 1 })
	local function reject(fragment: string, mutate: (any) -> ())
		local saved: any = f.care.snapshot(OWNER, HORSE)
		mutate(saved)
		local dst = f.newCare()
		expectRejection(fragment, function() dst.restore(OWNER, HORSE, saved) end)
		dst.restore(OWNER, HORSE, f.care.snapshot(OWNER, HORSE))
	end
	reject("schemaVersion", function(saved) saved.schemaVersion = 2 end)
	reject("identidade", function(saved) saved.ownerUserId = OTHER end)
	reject("lastUpdatedAt", function(saved) saved.state.lastUpdatedAt = START + 1 end)
	reject("carrySeconds", function(saved) saved.state.carrySeconds = 60 end)
	reject("hydration", function(saved) saved.state.needs.hydration = 0 / 0 end)
	reject("resting", function(saved) saved.state.resting = 1 end)
	reject("desconhecida", function(saved) saved.state.conditions.fake = {} end)
	reject("severity", function(saved)
		saved.state.conditions.hoof = { severity = -1, startedAt = START, recovering = false }
	end)
	reject("histórico incompleto", function(saved) saved.state.history = {} end)
	reject("índice de history", function(saved) saved.state.history = { junk = {} } end)
	reject("contínua", function(saved) saved.state.history[2], saved.state.history[1] = saved.state.history[1], nil end)
	reject("sequência do histórico", function(saved) saved.state.history[1].sequence = 0 end)
	reject("cooldown ausente", function(saved) saved.state.lastActions.rest = nil end)
	reject("cooldown inconsistente", function(saved) saved.state.lastActions.rest = START - 1 end)
	reject("cooldown inconsistente", function(saved) saved.state.lastActions.feed = START end)
end)

print(string.format("%d aprovados, %d reprovados", passed, failed))
assert(failed == 0, "a suíte contém falhas")
