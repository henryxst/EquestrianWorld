--!strict

local Fixture = require("./WildFixture")
local Wild = require("../src/server/exploration/WildEncounters")
local Regions = require("../src/server/exploration/RegionCatalog")
local Genetics = require("../src/server/breeding/Genetics")

local function reject(fragment: string, call: () -> ())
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

test("catálogo tem nove configurações regionais e a distribuição respeita fronteiras", function()
	assert(#Regions.list() == 9 and Regions.get("ausente") == nil)
	assert(Wild.weighted({ 70, 20, 8, 1, 1 }, 0) == 1)
	assert(Wild.weighted({ 70, 20, 8, 1, 1 }, 0.70) == 2)
	assert(Wild.weighted({ 70, 20, 8, 1, 1 }, 0.985) == 4)
	assert(Wild.weighted({ 70, 20, 8, 1, 1 }, 0.995) == 5)
	reject("distribuição vazia", function() Wild.weighted({ 0 }, 0) end)
	reject("sorteio", function() Wild.weighted({ 1 }, 1) end)
end)

test("spawn produz fenótipo e genética reproduzíveis com IDs distintos", function()
	local a, b = Fixture.new(), Fixture.new()
	local first, second = a.wild.spawn("campos"), b.wild.spawn("campos")
	assert(first.id == second.id and first.animal.id ~= first.id and first.animal.id == second.animal.id)
	assert(first.animal.rarity == second.animal.rarity and Genetics.same(first.animal.genome, second.animal.genome))
	assert(Genetics.phenotype(first.animal.genome) == first.animal.coatId)
	assert(first.animal.breedId == "mangalarga_marchador" and first.animal.bornAt < first.createdAt)
	assert(#a.wild.list("campos") == 1 and #a.wild.list("vales") == 0)
end)

test("intervalo regional, população regional e limite global restringem geração", function()
	local a = Fixture.new()
	a.wild.spawn("especial")
	reject("renovação", function() a.wild.spawn("especial") end)
	a.f.clock.at += 240
	reject("capacidade", function() a.wild.spawn("especial") end)
	local config = Wild.defaults("teste", 14)
	config.globalCap = 1
	local b = Fixture.new(config)
	b.wild.spawn("campos")
	reject("capacidade", function() b.wild.spawn("vales") end)
	reject("região inexistente", function() b.wild.spawn("invalida") end)
end)

test("expira encontros, retém histórico limitado e renova com novo ID", function()
	local config = Wild.defaults("teste", 14)
	config.historyLimit = 1
	local a = Fixture.new(config)
	local first = a.wild.spawn("especial")
	a.f.clock.at = first.expiresAt
	assert(a.wild.get(first.id) == nil)
	local next = a.wild.spawn("especial")
	assert(next.id ~= first.id and #a.wild.list("especial") == 1)
	a.f.clock.at = next.expiresAt
	assert(a.wild.get(next.id) == nil)
	local saved = a.wild.snapshot()
	assert(#saved.history == 1 and saved.history[1].id == next.id and saved.history[1].outcome == "expired")
end)

test("nega acesso regional, presença falsa, visibilidade e distância inválida", function()
	local a = Fixture.new()
	local id = a.wild.spawn("especial").id
	reject("acesso regional", function() a.wild.begin(a.f.seller, id) end)
	a.input.permit = true
	a.input.visible = false
	reject("linha de visão", function() a.wild.begin(a.f.seller, id) end)
	a.input.visible, a.input.present = true, false
	reject("presença", function() a.wild.begin(a.f.seller, id) end)
	a.input.present, a.input.distance = true, 0 / 0
	reject("distância", function() a.wild.begin(a.f.seller, id) end)
	a.input.distance = 41
	reject("distância", function() a.wild.begin(a.f.seller, id) end)
	a.input.distance = 4
	assert(a.wild.begin(a.f.seller, id).reservedBy == a.f.seller)
end)

test("aproximação exige observação, intervalo e posição do servidor", function()
	local t = Fixture.new()
	local id = t.wild.spawn("campos").id
	local actor = t.f.seller
	local lease = t.wild.begin(actor, id).lease
	reject("observe", function() t.wild.action(actor, id, lease, 1, { kind = "approach" }) end)
	local first = t.wild.action(actor, id, lease, 1, { kind = "observe" })
	assert(first.trust == 2)
	reject("intervalo", function() t.wild.action(actor, id, lease, 2, { kind = "approach" }) end)
	t.f.clock.at += 4
	t.input.distance = 25
	reject("distância", function() t.wild.action(actor, id, lease, 2, { kind = "approach" }) end)
	t.input.distance = 4
	assert(t.wild.action(actor, id, lease, 2, { kind = "approach" }).curiosity >= 15)
end)

test("movimento brusco aciona medo e fuga e recuo permite recuperação", function()
	local t = Fixture.new()
	local id, actor = t.wild.spawn("campos").id, t.f.seller
	local s = t.wild.begin(actor, id)
	local first = t.wild.action(actor, id, s.lease, 1, { kind = "sudden" })
	assert(first.fear > s.fear and first.stress > 0)
	local next = first
	while next.behavior ~= "fleeing" do
		t.f.clock.at += 4
		next = t.wild.action(actor, id, s.lease, next.sequence + 1, { kind = "sudden" })
	end
	t.f.clock.at += 4
	reject("em fuga", function() t.wild.action(actor, id, s.lease, next.sequence + 1, { kind = "observe" }) end)
	local retreat = t.wild.action(actor, id, s.lease, next.sequence + 1, { kind = "retreat" })
	assert(retreat.fear < next.fear)
	t.f.clock.at += 24
	assert(assert(t.wild.get(id)).behavior ~= "fleeing")
end)

test("reserva compartilhada impede concorrência e reenvio de outra versão", function()
	local t = Fixture.new()
	local id = t.wild.spawn("campos").id
	local otherId = t.wild.spawn("vales").id
	local first = t.wild.begin(t.f.seller, id)
	reject("reservado", function() t.wild.begin(t.f.buyer, id) end)
	reject("já possui", function() t.wild.begin(t.f.seller, otherId) end)
	t.wild.action(t.f.seller, id, first.lease, 1, { kind = "observe" })
	t.wild.disconnect(t.f.seller)
	local next = t.wild.begin(t.f.buyer, id)
	assert(next.lease == first.lease + 1 and next.trust == 0)
	reject("outro jogador", function() t.wild.action(t.f.seller, id, first.lease, 2, { kind = "observe" }) end)
	t.wild.cancel(t.f.buyer, id, next.lease)
	assert(assert(t.wild.get(id)).reservedBy == nil)
end)

test("reserva expira e reconexão não herda confiança nem sequência", function()
	local t = Fixture.new()
	local s = t.wild.spawn("campos")
	local lease = t.wild.begin(t.f.seller, s.id).lease
	t.wild.action(t.f.seller, s.id, lease, 1, { kind = "observe" })
	t.f.clock.at += t.config.leaseSeconds
	local next = t.wild.begin(t.f.seller, s.id)
	assert(next.sequence == 0 and next.trust == 0 and next.lease ~= lease)
end)

test("alimento autorizado é consumido uma vez e rejeições preservam recursos", function()
	local t = Fixture.new()
	local actor = t.f.seller
	local id = t.wild.spawn("campos").id
	local s = t.wild.begin(actor, id)
	t.wild.action(actor, id, s.lease, 1, { kind = "observe" })
	t.f.clock.at += 4
	local stage = t.wild.action(actor, id, s.lease, 2, { kind = "approach" })
	while stage.fear > 45 do
		t.f.clock.at += 4
		stage = t.wild.action(actor, id, s.lease, stage.sequence + 1, { kind = "wait" })
	end
	t.f.clock.at += 4
	local sequence = stage.sequence + 1
	reject("incompatível", function() t.wild.action(actor, id, s.lease, sequence, { kind = "feed", itemId = "couro" }) end)
	local before = t.f.inventory.quantity(actor, "feno")
	t.input.fail = "before_food"
	reject("falha antes", function() t.wild.action(actor, id, s.lease, sequence, { kind = "feed", itemId = "feno" }) end)
	assert(t.f.inventory.quantity(actor, "feno") == before and assert(t.wild.get(id)).sequence == sequence - 1)
	t.input.fail = "after_food"
	reject("falha após", function() t.wild.action(actor, id, s.lease, sequence, { kind = "feed", itemId = "feno" }) end)
	assert(t.f.inventory.quantity(actor, "feno") == before - 1)
	local restored = Fixture.new(t.config, t.save(), t.f.clock.at)
	reject("replay incompatível", function() restored.wild.action(actor, id, s.lease, sequence, { kind = "calm" }) end)
	assert(restored.wild.action(actor, id, s.lease, sequence, { kind = "feed", itemId = "feno" }).sequence == sequence)
	assert(restored.f.inventory.quantity(actor, "feno") == before - 1)
	reject("sequência", function() restored.wild.action(actor, id, s.lease, sequence, { kind = "feed", itemId = "feno" }) end)
end)

test("domesticação exige etapas, tempo, acesso e cabresto ainda na bolsa", function()
	local t = Fixture.new()
	local actor = t.f.seller
	local id = t.wild.spawn("campos").id
	local s = t.wild.begin(actor, id)
	reject("indisponível", function() t.wild.action(actor, id, s.lease, 1, { kind = "start_taming" }) end)
	t.wild.cancel(actor, id, s.lease)
	local ready = Fixture.prepare(t, actor, id)
	t.f.clock.at = assert(ready.tamingAt) + 29
	reject("incompleta", function() t.wild.finish(actor, id, ready.lease, ready.sequence + 1) end)
	t.f.clock.at = assert(ready.tamingAt) + 60
	local halter = t.tools[actor]
	t.f.inventory.equipHorse(actor, t.f.mare, halter)
	reject("cabresto indisponível", function() t.wild.finish(actor, id, ready.lease, ready.sequence + 1) end)
	t.f.inventory.unequipHorse(actor, t.f.mare, "halter")
	t.input.access = false
	reject("acesso", function() t.wild.finish(actor, id, ready.lease, ready.sequence + 1) end)
	t.input.access = true
	assert(t.wild.finish(actor, id, ready.lease, ready.sequence + 1).id == id)
	assert(t.f.inventory.getIndividual(actor, halter) ~= nil)
end)

test("susto interrompe familiarização, remove elegibilidade e registra falha", function()
	local t = Fixture.new()
	local id = t.wild.spawn("campos").id
	local actor = t.f.seller
	local s = Fixture.prepare(t, actor, id)
	while s.behavior ~= "fleeing" do
		s = t.wild.action(actor, id, s.lease, s.sequence + 1, { kind = "sudden" })
		t.f.clock.at += t.config.cooldown
	end
	assert(s.tamingAt == nil)
	reject("incompleta", function() t.wild.finish(actor, id, s.lease, s.sequence + 1) end)
	local saved = t.wild.snapshot()
	assert(saved.history[#saved.history].outcome == "taming_failed")
	Fixture.new(t.config, t.save(), t.f.clock.at)
end)

test("plantel cheio preserva o encontro e nenhuma despesa extra", function()
	local t = Fixture.new()
	local actor = t.f.seller
	local id = t.wild.spawn("campos").id
	local ready = Fixture.prepare(t, actor, id, false)
	t.input.limit = #t.f.registry.list(actor)
	local food = t.f.inventory.quantity(actor, "feno")
	reject("sem capacidade", function() t.wild.finish(actor, id, ready.lease, ready.sequence + 1) end)
	assert(t.f.registry.getCapture(id) == nil and assert(t.wild.get(id)).trust == ready.trust)
	assert(t.f.inventory.quantity(actor, "feno") == food)
	t.input.limit += 1
	assert(t.wild.finish(actor, id, ready.lease, ready.sequence + 1).id == id)
end)

test("aquisição preserva sexo, fenótipo, genótipo, idade e vitais e encerra o encontro", function()
	local t = Fixture.new()
	local actor = t.f.seller
	local initial = t.wild.spawn("campos")
	local ready = Fixture.prepare(t, actor, initial.id)
	local result = t.wild.finish(actor, initial.id, ready.lease, ready.sequence + 1)
	local horse = assert(t.f.registry.get(actor, result.horseId))
	assert(horse.profile.bornAt == initial.animal.bornAt and horse.profile.sex == initial.animal.sex)
	assert(horse.profile.coatId == initial.animal.coatId and horse.profile.heightCm == initial.animal.height)
	assert(horse.state.health == initial.animal.health and horse.state.energy == initial.animal.energy)
	assert(horse.state.trust == math.floor(ready.trust * 0.4))
	assert(Genetics.same(assert(t.f.breeding.getGenetics(actor, horse.id)).genome, initial.animal.genome))
	assert(t.f.care.get(actor, horse.id).vitals.health == initial.animal.health)
	assert(assert(t.wild.acquisition(actor, initial.id)).behavior == "tamed")
	assert(t.wild.acquisition(t.f.buyer, initial.id) == nil and t.wild.get(initial.id) == nil)
	assert(t.wild.finish(actor, initial.id, ready.lease, ready.sequence + 1) == result)
	reject("já adquirido", function() t.wild.finish(t.f.buyer, initial.id, ready.lease, ready.sequence + 1) end)
end)

test("falha antes do registro mantém plano e permite repetir sem sorteio", function()
	local t = Fixture.new()
	local actor = t.f.seller
	local id = t.wild.spawn("campos").id
	local ready = Fixture.prepare(t, actor, id)
	t.input.fail = "before"
	reject("antes do registro", function() t.wild.finish(actor, id, ready.lease, ready.sequence + 1) end)
	assert(t.f.registry.getCapture(id) == nil and assert(t.wild.get(id)).status == "acquiring")
	reject("reservado", function() t.wild.begin(t.f.buyer, id) end)
	local restored = Fixture.new(t.config, t.save(), t.f.clock.at)
	assert(restored.wild.finish(actor, id, ready.lease, ready.sequence + 1).horseId ~= "")
end)

test("falha após registro é reconciliada após expiração e impede disputa", function()
	local t = Fixture.new()
	local actor = t.f.seller
	local initial = t.wild.spawn("campos")
	local ready = Fixture.prepare(t, actor, initial.id)
	t.input.hook = function()
		reject("em andamento", function() t.wild.finish(t.f.buyer, initial.id, ready.lease, ready.sequence + 1) end)
	end
	t.input.fail = "after_registry"
	reject("após registro", function() t.wild.finish(actor, initial.id, ready.lease, ready.sequence + 1) end)
	local registered = assert(t.f.registry.getCapture(initial.id))
	reject("reconciliação", function() t.wild.cancel(actor, initial.id, ready.lease) end)
	t.wild.disconnect(actor)
	t.f.clock.at = initial.expiresAt + 60
	local restored = Fixture.new(t.config, t.save(), t.f.clock.at)
	restored.input.present = false
	local result = restored.wild.finish(actor, initial.id, ready.lease, ready.sequence + 1)
	assert(result.horseId == registered.id and #restored.f.registry.list(actor) == 3)
	assert(Genetics.same(assert(restored.f.breeding.getGenetics(actor, result.horseId)).genome, initial.animal.genome))
end)

test("falha após aquisição completa e reenvio preservam registro e confiança", function()
	local t = Fixture.new()
	local actor = t.f.seller
	local id = t.wild.spawn("campos").id
	local ready = Fixture.prepare(t, actor, id)
	t.input.fail = "after_all"
	reject("após aquisição", function() t.wild.finish(actor, id, ready.lease, ready.sequence + 1) end)
	local horse = assert(t.f.registry.getCapture(id))
	t.input.fail = ""
	assert(t.wild.finish(actor, id, ready.lease, ready.sequence + 1).horseId == horse.id)
	assert(t.f.registry.getCapture(id) == horse)
	assert(not t.sellWindow(id))
	t.f.clock.at += 86400
	assert(t.sellWindow(id) and t.f.registry.get(actor, horse.id) == horse)
end)

test("mercado bloqueia revenda imediata e preserva origem após venda e restauração", function()
	local t = Fixture.new()
	local actor = t.f.seller
	local id = t.wild.spawn("campos").id
	local ready = Fixture.prepare(t, actor, id)
	local capture = t.wild.finish(actor, id, ready.lease, ready.sequence + 1)
	reject("ainda indisponível", function() t.f.economy.listHorse(actor, "too_soon", capture.horseId, 900) end)
	t.f.clock.at += 86400
	local listing = t.f.economy.listHorse(actor, "market", capture.horseId, 900)
	t.f.economy.buyHorse(t.f.buyer, "buy_wild", listing.id)
	local restored = Fixture.new(t.config, t.save(), t.f.clock.at)
	local horse = assert(restored.f.registry.get(restored.f.buyer, capture.horseId))
	assert(assert(horse.captureOrigin).originalOwner == actor and assert(horse.captureOrigin).id == id)
	assert(restored.wild.finish(actor, id, ready.lease, ready.sequence + 1).horseId == capture.horseId)
end)

test("limite diário vale após reiniciar e com outro encontro disponível", function()
	local config = Wild.defaults("teste", 245)
	config.dailyLimit = 1
	local t = Fixture.new(config)
	local actor = t.f.seller
	local first = t.wild.spawn("campos").id
	local ready = Fixture.prepare(t, actor, first)
	t.wild.finish(actor, first, ready.lease, ready.sequence + 1)
	local next = Fixture.new(config, t.save(), t.f.clock.at)
	local id = next.wild.spawn("vales").id
	ready = Fixture.prepare(next, actor, id)
	reject("limite diário", function() next.wild.finish(actor, id, ready.lease, ready.sequence + 1) end)
	assert(next.f.registry.getCapture(id) == nil)
end)

test("snapshots preservam a genética e recusam adulteração do animal e da renovação", function()
	local t = Fixture.new()
	local s = t.wild.spawn("campos")
	local fresh = t.buildWild()
	fresh.restore(t.wild.snapshot())
	assert(Genetics.same(assert(fresh.get(s.id)).animal.genome, s.animal.genome))
	reject("renovação", function() fresh.spawn("campos") end)
	local function bad(fragment: string, mutate: (any) -> ())
		local raw: any = t.wild.snapshot()
		mutate(raw)
		reject(fragment, function() t.buildWild().restore(raw) end)
	end
	bad("geração", function(v) v.seed += 1 end)
	bad("animal persistido", function(v)
		local animal = table.clone(v.active[s.id].animal)
		animal.rarity = "forjada"
		v.active[s.id].animal = animal
	end)
	bad("renovação", function(v) v.nextSpawn = {} end)
	bad("medo", function(v) v.active[s.id].fear = math.huge end)
end)

test("recusa snapshot anterior à intenção quando o registro já está adiantado", function()
	local t = Fixture.new()
	local actor = t.f.seller
	local id = t.wild.spawn("campos").id
	local ready = Fixture.prepare(t, actor, id)
	local old = t.wild.snapshot()
	t.wild.finish(actor, id, ready.lease, ready.sequence + 1)
	reject("registro de captura adiantado", function() t.buildWild().restore(old) end)
	local valid = Fixture.new(t.config, t.save(), t.f.clock.at)
	assert(valid.wild.finish(actor, id, ready.lease, ready.sequence + 1).horseId ~= "")
end)

test("política ajusta limiar de confiança, familiarização e uso opcional de feno", function()
	local config = Wild.defaults("teste", 245)
	config.maxFeeds, config.trustTarget, config.familiarizations = 0, 75, 3
	local t = Fixture.new(config)
	local id = t.wild.spawn("campos").id
	local ready = Fixture.prepare(t, t.f.seller, id)
	assert(ready.trust >= 75 and t.f.inventory.quantity(t.f.seller, "feno") == 12)
	t.wild.finish(t.f.seller, id, ready.lease, ready.sequence + 1)
end)

test("rejeita relógio regressivo, IDs inválidos e parâmetros numéricos adulterados", function()
	local t = Fixture.new()
	local id = t.wild.spawn("campos").id
	local lease = t.wild.begin(t.f.seller, id).lease
	reject("encounterId", function() t.wild.get("!") end)
	reject("outro mundo", function() t.wild.get("w_outro_1") end)
	reject("sequência", function() t.wild.action(t.f.seller, id, lease, math.huge, { kind = "observe" }) end)
	reject("ação inválida", function() t.wild.action(t.f.seller, id, lease, 1, { kind = "capture_now" }) end)
	t.f.clock.at -= 1
	reject("regressivo", function() t.wild.get(id) end)
end)

print(string.format("%d aprovados, %d reprovados", passed, failed))
assert(failed == 0, "a suíte contém falhas")
