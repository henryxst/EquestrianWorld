--!strict

local Fixture = require("./CompetitionFixture")
local Catalog = require("../src/server/competitions/CompetitionCatalog")
local Projections = require("../src/server/competitions/CompetitionProjections")

local passed = 0
local function test(name: string, callback: () -> ())
	local ok, problem = pcall(callback)
	assert(ok, name .. "\n" .. tostring(problem))
	passed += 1
	print("OK " .. name)
end
local function reject(text: string, callback: () -> ())
	local ok, problem = pcall(callback)
	assert(not ok and string.find(tostring(problem), text, 1, true), tostring(problem))
end

local function event(mode: string?)
	local t = Fixture.new()
	local d = t.api.create(t.admin, t.draft("copa", mode))
	return t, d
end

local function readiness(horse: Catalog.Horse, health: number, energy: number, fatigue: number): Catalog.Horse
	local r = horse.readiness
	return {
		breed = horse.breed, sex = horse.sex, age = horse.age, stage = horse.stage, maturity = horse.maturity,
		experience = horse.experience, level = horse.level, rideable = horse.rideable, equipped = horse.equipped, busy = horse.busy,
		readiness = { health = health, energy = energy, fatigue = fatigue, hydration = r.hydration, stress = r.stress,
			severity = r.severity, bodyCondition = r.bodyCondition, fitness = r.fitness },
		ownership = horse.ownership, breeder = horse.breeder, horseProperty = horse.horseProperty,
		skills = horse.skills, genetics = horse.genetics, specialties = horse.specialties,
	}
end

test("agenda, estado, consulta e autoridade de organização", function()
	local t = Fixture.new()
	local raw = t.draft("futura", nil, t.f.clock.at + 2)
	reject("organizador", function() t.api.create(t.f.seller, raw) end)
	local d = t.api.create(t.admin, raw)
	reject("duplicado", function() t.api.create(t.admin, raw) end)
	assert(t.api.view(d.id).state == "programada" and #t.api.browse("marcha_picada", "iniciante") == 1)
	t.f.clock.at = d.opens
	assert(t.api.view(d.id).state == "inscricoes_abertas")
	t.f.clock.at = d.closes
	assert(t.api.view(d.id).state == "inscricoes_encerradas")
	t.f.clock.at = d.prepares
	assert(t.api.view(d.id).state == "preparacao")
	reject("antecipado", function() t.api.begin(t.admin, d.id) end)
end)

test("catálogo inclui dez modalidades e cinco pilotos", function()
	local t = Fixture.new()
	local total, pilots = 0, 0
	for _, mode in pairs(Catalog.modes) do
		total += 1
		if mode.pilot then pilots += 1 end
	end
	assert(total == 10 and pilots == 5)
	reject("indisponível", function() t.api.create(t.admin, t.draft("salto", "salto")) end)
end)

test("validação rejeita região, calendário e premiação fora das faixas", function()
	local t = Fixture.new()
	local data = t.draft("copa")
	data.region = "nao_existe"
	reject("região", function() t.api.create(t.admin, data) end)
	data.region, data.payoutPercent = "campos", 101
	reject("percentual", function() t.api.create(t.admin, data) end)
	data.payoutPercent, data.ends = 75, data.starts
	reject("fim", function() t.api.create(t.admin, data) end)
end)

test("categoria combina raça, sexo, idade, maturidade e faixa de treinamento", function()
	local t = Fixture.new()
	local d = t.draft("aberta")
	d.category.tier = "aberta"
	t.api.create(t.admin, d)
	assert(t.api.eligibility(t.f.seller, d.id, t.f.mare) == "treinamento")
	local sample = assert(t.findHorse(t.f.seller, t.f.mare))
	local rule = Catalog.modes.marcha_picada
	assert(Catalog.eligibility(rule, { tier = "iniciante", breed = sample.breed, sex = "stallion",
		minAge = 100, minLevel = 1 }, sample) == "raca_ou_sexo")
	assert(Catalog.eligibility(rule, { tier = "iniciante", minAge = 1000, minLevel = 1 }, sample) == "maturidade")
	assert(Catalog.eligibility(rule, { tier = "iniciante", minAge = 0, minLevel = 1,
		specialization = "marcha_picada" }, sample) == "treinamento")
end)

test("registro verifica proprietário e equipamento do Inventory", function()
	local t, d = event()
	reject("propriedade", function() t.api.enter(t.f.buyer, d.id, t.f.mare) end)
	t.f.inventory.unequipHorse(t.f.seller, t.f.mare, "saddle")
	reject("equipamento", function() t.api.enter(t.f.seller, d.id, t.f.mare) end)
	assert(t.f.economy.balance(t.f.seller) == 2000)
end)

test("estado ruim e treino ativo impedem inscrição sem cobrança", function()
	local t, d = event()
	t.options.samples[t.f.mare] = function(h) return readiness(h, 62, 100, 0) end
	reject("condicao", function() t.api.enter(t.f.seller, d.id, t.f.mare) end)
	t.options.samples[t.f.mare] = nil
	t.f.training.start(t.f.seller, t.f.mare, "trabalho_chao", 1, 1)
	reject("ocupado", function() t.api.enter(t.f.seller, d.id, t.f.mare) end)
	assert(t.f.economy.balance(t.f.seller) == 2000)
end)

test("inscrição é idempotente e a lotação fica protegida", function()
	local t = Fixture.new()
	local data = t.draft("copa")
	data.maximum = 2
	local d = t.api.create(t.admin, data)
	local first = t.api.enter(t.f.seller, d.id, t.f.mare)
	assert(t.api.enter(t.f.seller, d.id, t.f.mare) == first)
	reject("duplicada", function() t.api.enter(t.f.seller, d.id, t.f.sire) end)
	t.api.enter(t.f.buyer, d.id, t.second)
	reject("lotado", function() t.api.enter(t.f.other, d.id, t.extra) end)
	assert(t.f.economy.balance(t.f.seller) == 1900 and t.f.economy.balance(t.f.other) == 2000)
end)

test("débito falho preserva vagas e retorno falho após débito é reconciliado", function()
	local t, d = event()
	t.options.failKind = "entry"
	reject("antes de confirmar", function() t.api.enter(t.f.seller, d.id, t.f.mare) end)
	assert(t.api.view(d.id).entrants == 0 and t.f.economy.balance(t.f.seller) == 2000)
	t.options.after = true
	t.api.enter(t.f.seller, d.id, t.f.mare)
	assert(t.api.view(d.id).entrants == 1 and t.f.economy.balance(t.f.seller) == 1900)
end)

test("saldo insuficiente não inscreve", function()
	local t, d = event()
	t.f.economy.debit(t.f.seller, "gasto", "training", 1950)
	reject("saldo", function() t.api.enter(t.f.seller, d.id, t.f.mare) end)
	assert(t.api.view(d.id).entrants == 0 and t.f.economy.balance(t.f.seller) == 50)
end)

test("desistência reembolsa uma única vez e congela tentativa", function()
	local t, d = event()
	t.api.enter(t.f.seller, d.id, t.f.mare)
	t.options.failKind, t.options.after = "refund", true
	assert(t.api.withdraw(t.f.seller, d.id))
	assert(t.api.withdraw(t.f.seller, d.id))
	assert(t.api.view(d.id).entrants == 0 and t.f.economy.balance(t.f.seller) == 2000)
	reject("cancelada", function() t.api.enter(t.f.seller, d.id, t.f.mare) end)
end)

test("desistência depois do prazo é rejeitada e evento sem mínimo é reembolsado", function()
	local t, d = event()
	t.api.enter(t.f.seller, d.id, t.f.mare)
	t.f.clock.at = d.closes
	reject("prazo", function() t.api.withdraw(t.f.seller, d.id) end)
	t.f.clock.at = d.starts
	assert(t.api.begin(t.admin, d.id) == "cancelada")
	assert(t.f.economy.balance(t.f.seller) == 2000)
end)

test("cancelamento parcial pode restaurar e concluir os reembolsos", function()
	local t, d = event()
	t.participants(d.id)
	t.options.failKind, t.options.failOwner = "refund", t.f.buyer
	reject("antes de confirmar", function() t.api.cancel(t.admin, d.id) end)
	assert(t.api.view(d.id).state == "cancelada" and t.f.economy.balance(t.f.seller) == 2000)
	local r = Fixture.new(t.save())
	r.api.reconcile(r.admin, d.id)
	r.api.cancel(r.admin, d.id)
	assert(r.f.economy.balance(r.f.seller) == 2000 and r.f.economy.balance(r.f.buyer) == 2000)
end)

test("reentrada de inscrição durante cobrança não consome outra vaga", function()
	local t, d = event()
	t.options.prePayment = function()
		reject("em andamento", function() t.api.enter(t.f.buyer, d.id, t.second) end)
	end
	t.api.enter(t.f.seller, d.id, t.f.mare)
	assert(t.api.view(d.id).entrants == 1)
end)

test("provas sobrepostas bloqueiam o mesmo conjunto", function()
	local t, d = event()
	t.api.enter(t.f.seller, d.id, t.f.mare)
	local other = t.api.create(t.admin, t.draft("segunda", "marcha_batida"))
	reject("simultânea", function() t.api.enter(t.f.seller, other.id, t.f.mare) end)
	assert(t.f.economy.balance(t.f.seller) == 1900)
end)

test("avaliação antecipada, premiação e cancelamento em andamento são bloqueados", function()
	local t, d = event()
	t.participants(d.id)
	reject("antecipada", function() t.api.assess(t.admin, d.id) end)
	reject("pendente", function() t.api.finalize(t.admin, d.id) end)
	t.f.clock.at = d.starts
	assert(t.api.begin(t.admin, d.id) == "em_andamento")
	reject("já iniciada", function() t.api.cancel(t.admin, d.id) end)
	reject("antecipada", function() t.api.assess(t.admin, d.id) end)
	t.f.clock.at = d.ends
	assert(t.api.view(d.id).state == "em_avaliacao")
end)

test("picada e batida usam predisposição, treinamento e pesos próprios", function()
	local t = Fixture.new()
	local h = assert(t.findHorse(t.f.seller, t.f.mare))
	h.skills.marchaPicada, h.skills.marchaBatida, h.skills.gaitControl = 90, 20, 70
	-- O genoma recebido pelo adaptador está congelado. O avaliador apenas lê os potenciais.
	local a = Catalog.evaluate(Catalog.modes.marcha_picada, h, t.normal)
	local b = Catalog.evaluate(Catalog.modes.marcha_batida, h, t.normal)
	assert(a.criteria.training == 9000 and b.criteria.training == 2000 and a.total > b.total)
	assert(a.criteria.naturalness >= 0 and a.criteria.naturalness <= 10000)
end)

test("morfologia sem sela usa proxies e mantém pontuação detalhada", function()
	local t, d = event("morfologia")
	t.f.inventory.unequipHorse(t.f.seller, t.f.mare, "saddle")
	t.participants(d.id)
	local rows = t.finish(d)
	assert(rows[1].score.criteria.conformation and rows[1].score.criteria.development == 10000)
	assert(t.f.care.snapshot(t.f.seller, t.f.mare).competitionEfforts == nil)
end)

test("enduro rejeita fadiga e condicionamento insuficiente", function()
	local t, d = event("enduro")
	t.options.samples[t.f.mare] = function(h) return readiness(h, 100, 100, 80) end
	assert(t.api.eligibility(t.f.seller, d.id, t.f.mare) == "condicao")
end)

test("três tambores limita penas e marca percurso sem tempo válido", function()
	local t, _ = event("tres_tambores")
	local h = assert(t.findHorse(t.f.seller, t.f.mare))
	local definition = Catalog.modes.tres_tambores
	local s = Catalog.evaluate(definition, h, { pace = 50, precision = 60, transitions = 40, faults = 2,
		abandoned = false, simulatedMs = 18600 })
	assert(s.penalty == 1000 and s.raw - s.total == 1000 and s.simulatedMs == 18600)
	assert(Catalog.evaluate(definition, h, { pace = 50, precision = 60, transitions = 40, faults = 0,
		abandoned = false, simulatedMs = 18600, courseViolation = true }).reason == "percurso_incompleto")
	assert(Catalog.evaluate(definition, h, { pace = 50, precision = 60, transitions = 40, faults = 5,
		abandoned = false, simulatedMs = 18600 }).reason == "faltas")
end)

test("desconexão pode ser corrigida antes do fim e afeta mínimo de premiação", function()
	local t, d = event()
	t.participants(d.id)
	t.api.enter(t.f.other, d.id, t.extra)
	t.api.connected(t.f.seller, d.id, false)
	t.api.connected(t.f.seller, d.id, true)
	t.api.connected(t.f.buyer, d.id, false)
	t.options.performances[t.f.other] = { precision = 50, pace = 50, transitions = 50, faults = 0, abandoned = true }
	local rows = t.finish(d)
	assert(rows[1].horse == t.f.mare and rows[1].award == 0 and rows[1].points == 0)
	local reasons = { [rows[2].owner] = rows[2].score.reason, [rows[3].owner] = rows[3].score.reason }
	assert(reasons[t.f.buyer] == "desconectado" and reasons[t.f.other] == "abandono")
end)

test("desempate é estável, prêmios são limitados e classificação fica pública após finalizar", function()
	local t, d = event()
	local sample = assert(t.findHorse(t.f.seller, t.f.mare))
	t.options.samples[t.second] = function() return sample end
	t.participants(d.id)
	local rows = t.finish(d)
	assert(rows[1].horse == t.f.mare and rows[1].score.total == rows[2].score.total)
	assert(rows[1].award == 90 and rows[2].award == 45 and rows[1].recognition == "trofeu")
	assert(t.f.economy.balance(t.f.seller) == 1990 and t.f.economy.balance(t.f.buyer) == 1945)
	assert(#t.api.view(d.id).results == 2 and t.api.ranking("marcha_picada", "iniciante")[1].horse == t.f.mare)
end)

test("venda durante prova invalida posse e não transfere inscrição", function()
	local t, d = event()
	t.participants(d.id)
	t.f.inventory.unequipHorse(t.f.seller, t.f.mare, "saddle")
	local listing = t.f.economy.listHorse(t.f.seller, "venda", t.f.mare, 500)
	t.f.economy.buyHorse(t.f.other, "compra", listing.id)
	local rows = t.finish(d)
	assert(rows[2].score.reason == "propriedade" and rows[1].award == 0)
end)

test("falha antes e depois do prêmio preserva resultado congelado, saldo e desgaste", function()
	local t, d = event()
	t.participants(d.id)
	t.f.clock.at = d.starts
	t.api.begin(t.admin, d.id)
	t.f.clock.at = d.ends
	local rows = t.api.assess(t.admin, d.id)
	assert(t.options.calls == 2 and t.api.view(d.id).state == "em_avaliacao")
	t.options.failKind, t.options.failOwner = "award", rows[2].owner
	reject("antes de confirmar", function() t.api.finalize(t.admin, d.id) end)
	assert(t.f.economy.balance(rows[1].owner) == 1990 and t.api.view(d.id).state == "em_avaliacao")
	local energy = assert(t.f.registry.get(rows[1].owner, rows[1].horse)).state.energy
	local recovered = Fixture.new(t.save())
	recovered.options.failKind, recovered.options.after = "award", true
	local completed = recovered.api.finalize(recovered.admin, d.id)
	assert(completed[1].score.total == rows[1].score.total and recovered.options.calls == 0)
	recovered.api.reconcile(recovered.admin, d.id)
	assert(assert(recovered.f.registry.get(rows[1].owner, rows[1].horse)).state.energy == energy)
	assert(recovered.f.economy.balance(rows[1].owner) == 1990 and recovered.f.economy.balance(rows[2].owner) == 1945)
end)

test("falha após publicar esforço não reaplica fadiga na tentativa seguinte", function()
	local t, d = event()
	t.participants(d.id)
	t.f.clock.at = d.starts
	t.api.begin(t.admin, d.id)
	t.f.clock.at = d.ends
	local rows = t.api.assess(t.admin, d.id)
	t.options.effortFails = true
	reject("após esforço", function() t.api.finalize(t.admin, d.id) end)
	local energy = assert(t.f.registry.get(rows[1].owner, rows[1].horse)).state.energy
	t.options.effortFails = false
	t.api.finalize(t.admin, d.id)
	assert(assert(t.f.registry.get(rows[1].owner, rows[1].horse)).state.energy == energy)
end)

test("temporada exige seletiva e final e atribui títulos ao conjunto original", function()
	local t = Fixture.new()
	local opening = t.f.clock.at + 1
	local mare = assert(t.findHorse(t.f.seller, t.f.mare))
	local second = assert(t.findHorse(t.f.buyer, t.second))
	t.options.samples[t.f.mare] = function() return mare end
	t.options.samples[t.second] = function() return second end
	local first = t.api.create(t.admin, t.draft("primeira", nil, opening))
	local final = t.api.create(t.admin, t.draft("final", nil, opening + 86400))
	t.api.createSeason(t.admin, { id = "temporada", label = "Circuito Aurora", stages = { first.id, final.id } })
	t.f.clock.at = first.opens
	t.participants(first.id)
	t.finish(first)
	assert(not t.api.championship("temporada").complete)
	t.f.clock.at = final.opens
	t.participants(final.id)
	t.finish(final)
	local champion = assert(t.api.championship("temporada").champion)
	assert(t.api.championship("temporada").reserve ~= nil)
	assert(#t.api.horseTitles(champion.horse) == 1 and #t.api.playerTitles(champion.owner) == 1)
	assert(#t.api.historyHorse(champion.horse) == 2 and #t.api.historyPlayer(champion.owner) == 2)
	local restored = Fixture.new(t.save())
	assert(assert(restored.api.championship("temporada").champion).horse == champion.horse)
end)

test("reputação e valor aumentam uma vez e histórico acompanha venda", function()
	local t, d = event()
	t.participants(d.id)
	local rows = t.finish(d)
	local winner = rows[1]
	local property = assert(t.world.property.findId(winner.owner))
	assert(t.api.reputation(property) == 4 and t.api.valueBonus(winner.horse) == 135)
	local before = t.estimate(winner.horse)
	t.api.finalize(t.admin, d.id)
	assert(t.api.reputation(property) == 4 and t.estimate(winner.horse) == before)
	t.f.inventory.unequipHorse(winner.owner, winner.horse, "saddle")
	local offer = t.f.economy.listHorse(winner.owner, "transferir", winner.horse, 300)
	t.f.economy.buyHorse(t.f.other, "receber", offer.id)
	assert(t.f.registry.get(t.f.other, winner.horse) and #t.api.historyHorse(winner.horse) == 1)
	assert(#t.api.historyPlayer(t.f.other) == 0 and t.api.valueBonus(winner.horse) == 135)
end)

test("repete a prova com os mesmos participantes sem gerar SEL ou reputação ilimitada", function()
	local t, first = event()
	t.participants(first.id)
	t.finish(first)
	local readyMare = assert(t.findHorse(t.f.seller, t.f.mare))
	local readySecond = assert(t.findHorse(t.f.buyer, t.second))
	t.options.samples[t.f.mare] = function() return readyMare end
	t.options.samples[t.second] = function() return readySecond end
	local opening = first.ends + 3601
	t.f.clock.at = opening
	local second = t.api.create(t.admin, t.draft("segunda", nil, opening))
	t.participants(second.id)
	local rows = t.finish(second)
	assert(t.f.economy.balance(t.f.seller) + t.f.economy.balance(t.f.buyer) == 3870)
	assert(t.api.reputation(assert(t.world.property.findId(rows[1].owner))) <= 6)
	assert(t.api.ranking(nil, nil)[1].points == 10 and t.api.valueBonus(rows[1].horse) == 135)
end)

test("restauração valida pagamento, versão e pontuação alterada", function()
	local t, d = event()
	assert(t.api.snapshot().schemaVersion == 1)
	t.participants(d.id)
	t.finish(d)
	local snapshot = t.api.snapshot()
	local destination = Fixture.new()
	destination.f.clock.at = t.f.clock.at
	reject("recibo", function() destination.api.restore(snapshot) end)
	local save = t.save()
	save.sports = { schemaVersion = 80 }
	reject("versão", function() Fixture.new(save) end)
	local e = snapshot.events[1]
	local key = tostring(t.f.seller)
	local forged = table.clone(e.scores[key])
	e.scores[key] = { criteria = forged.criteria, total = 10001, raw = forged.raw,
		penalty = forged.penalty, simulatedMs = forged.simulatedMs, reason = forged.reason }
	save.sports = snapshot
	reject("pontuação", function() Fixture.new(save) end)
end)

test("resultado é serializável e cópias do painel não reescrevem classificação", function()
	local function copy(raw: unknown): unknown
		if type(raw) ~= "table" then return raw end
		local dictionary = raw :: { [unknown]: unknown }
		assert(getmetatable(dictionary) == nil)
		local output: { [string | number]: unknown } = {}
		for key, value in pairs(dictionary) do
			assert(type(key) == "string" or type(key) == "number")
			output[key] = copy(value)
		end
		return output
	end
	local t, d = event()
	t.participants(d.id)
	local scored = t.finish(d)
	local view = t.api.view(d.id)
	table.clear(view.results)
	assert(#t.api.view(d.id).results == 2)
	local saved = t.save()
	saved.sports = copy(saved.sports)
	local recovered = Fixture.new(saved)
	assert(recovered.api.view(d.id).results[1].score.total == scored[1].score.total and recovered.options.calls == 0)
end)

test("entrada inválida do adaptador impede classificação e relógio não retrocede", function()
	local t, d = event()
	t.participants(d.id)
	t.f.clock.at = d.starts
	t.api.begin(t.admin, d.id)
	t.f.clock.at = d.ends
	t.options.performances[t.f.seller] = { precision = 0 / 0, pace = 60, transitions = 70, faults = 0, abandoned = false }
	reject("precisão", function() t.api.assess(t.admin, d.id) end)
	reject("pendente", function() t.api.finalize(t.admin, d.id) end)
	t.f.clock.at -= 1
	reject("relógio regressivo", function() t.api.view(d.id) end)
end)

test("projeções de servidor iniciam neutras e conectam uma vez", function()
	local t = Fixture.new()
	assert(Projections.valueBonus(t.f.mare) == 0 and Projections.reputation("haras_42") == 0)
	Projections.bind(t.api)
	reject("já conectadas", function() Projections.bind(t.api) end)
end)

test("saúde é verificada no início mesmo se o cavalo recuperar antes da avaliação", function()
	local t, d = event()
	t.participants(d.id)
	t.f.clock.at = d.starts
	t.options.samples[t.f.mare] = function(h) return readiness(h, 64, 100, 65) end
	t.api.begin(t.admin, d.id)
	t.options.samples[t.f.mare] = nil
	t.f.clock.at = d.ends
	local rows = t.api.assess(t.admin, d.id)
	assert(rows[2].horse == t.f.mare and rows[2].score.reason == "condicao")
	local restored = Fixture.new(t.save())
	assert(restored.api.finalize(restored.admin, d.id)[2].score.reason == "condicao")
end)

test("reembolso confirmado substitui inscrição ativa em instantâneo anterior", function()
	local t, d = event()
	t.api.enter(t.f.seller, d.id, t.f.mare)
	local older = t.api.snapshot()
	t.api.withdraw(t.f.seller, d.id)
	local saved = t.save()
	saved.sports = older
	local restored = Fixture.new(saved)
	assert(restored.api.view(d.id).entrants == 0 and restored.f.economy.balance(t.f.seller) == 2000)
	restored.api.reconcile(restored.admin, d.id)
	assert(restored.f.economy.balance(t.f.seller) == 2000)
end)

test("campeonato rejeita competição reutilizada e etapas de modalidades diferentes", function()
	local t = Fixture.new()
	local earliest = t.f.clock.at + 2
	t.api.create(t.admin, t.draft("seletiva", "marcha_picada", earliest))
	t.api.create(t.admin, t.draft("final", "marcha_picada", earliest + 3600))
	t.api.create(t.admin, t.draft("batida", "marcha_batida", earliest + 7200))
	t.api.createSeason(t.admin, { id = "circuito", label = "Circuito", stages = { "seletiva", "final" } })
	reject("vinculada", function()
		t.api.createSeason(t.admin, { id = "outra", label = "Outra", stages = { "seletiva", "final" } })
	end)
	reject("categorias diferentes", function()
		t.api.createSeason(t.admin, { id = "mista", label = "Mista", stages = { "seletiva", "batida" } })
	end)
end)

test("interrupção durante a prova é autorizada e permanece após reconexão", function()
	local t, d = event()
	t.participants(d.id)
	t.f.clock.at = d.starts
	t.api.begin(t.admin, d.id)
	reject("organizador", function() t.api.stop(t.f.seller, d.id, t.f.buyer) end)
	t.api.stop(t.admin, d.id, t.f.buyer)
	t.api.stop(t.f.seller, d.id)
	t.api.connected(t.f.buyer, d.id, true)
	t.f.clock.at = d.ends
	local rows = t.api.assess(t.admin, d.id)
	local reasons = { [rows[1].owner] = rows[1].score.reason, [rows[2].owner] = rows[2].score.reason }
	assert(reasons[t.f.seller] == "abandono" and reasons[t.f.buyer] == "interrupcao")
	assert(t.options.calls == 0)
end)

print(string.format("%d testes de Competições aprovados", passed))
