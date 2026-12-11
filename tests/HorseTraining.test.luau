--!strict

local Fixture = require("./TrainingFixture")
local HorseTraining = require("../src/server/training/HorseTraining")
local START = Fixture.START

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

local function session(f: typeof(Fixture.new()), activity: string, intensity: number?)
	local p = f.training.projection(f.owner, f.id)
	return f.training.start(f.owner, f.id, activity, intensity or 1, p.nextSequence)
end

local function complete(f: typeof(Fixture.new()), activity: string, intensity: number?)
	local s = session(f, activity, intensity)
	f.time.now = s.dueAt
	return f.training.finish(f.owner, f.id, s.id)
end

local function rest(f: typeof(Fixture.new()), untilAt: number)
	f.careAction("rest")
	f.time.now = untilAt
	f.care.advance(f.owner, f.id)
end

test("cria sessão com relógio do servidor e bloqueia conclusão antecipada", function()
	local f = Fixture.new()
	local t = f.training
	local s = t.start(f.owner, f.id, "resistencia", 2, 1)
	assert(s.id == "aurora:1" and s.ownerUserId == f.owner and s.horseId == f.id and s.startedAt == START and s.dueAt == START + 300)
	assert(t.projection(f.owner, f.id).active == s)
	expectRejection("em andamento", function() t.finish(f.owner, f.id, s.id) end)
	assert(assert(f.horses.get(f.owner, f.id)).state.experience == 0)
	expectRejection("já ativa", function() t.start(f.owner, f.id, "caminhada", 1, 2) end)
end)

test("conclui uma vez e registra energia, fadiga, confiança, condicionamento e habilidade", function()
	local f = Fixture.new()
	local first = complete(f, "trabalho_chao")
	assert(first.status == "completed" and first.xp == 38 and first.energy == 4 and first.fatigue == 4)
	assert(assert(first.gains.obedience) > 0 and table.isfrozen(first.gains))
	local p = f.training.projection(f.owner, f.id)
	assert(p.progress.experience == 38 and p.progress.level == 1 and p.progress.nextLevelXp == 60)
	assert(p.trust == 1 and p.fitness == 41 and p.attributes.obedience == first.gains.obedience)
	local h = assert(f.horses.get(f.owner, f.id))
	assert(h.state.energy == 96 and h.state.trainingReward == 1)
	assert(f.care.get(f.owner, f.id).state.needs.fatigue == 4)
	expectRejection("já processada", function() f.training.finish(f.owner, f.id, first.session.id) end)
	expectRejection("repetida", function() f.training.start(f.owner, f.id, "obediencia", 1, 1) end)
end)

test("avança de nível pela curva e recupera energia por descanso verdadeiro", function()
	local f = Fixture.new()
	local first = complete(f, "trabalho_chao")
	expectRejection("recuperação", function() session(f, "caminhada") end)
	rest(f, first.recoveryUntil + 120)
	assert(assert(f.horses.get(f.owner, f.id)).state.energy == 100)
	assert(f.care.get(f.owner, f.id).state.needs.fatigue == 0)
	local second = complete(f, "caminhada")
	assert(second.xp == 36)
	local p = f.training.projection(f.owner, f.id)
	assert(p.progress.experience == 74 and p.progress.level == 2 and p.progress.nextLevelXp == 240)
end)

test("cancela sem custo e permite próxima sessão com outra identidade", function()
	local f = Fixture.new()
	local s = session(f, "caminhada")
	expectRejection("identidade", function() f.training.cancel(f.owner, f.id, "wrong") end)
	local result = f.training.cancel(f.owner, f.id, s.id)
	assert(result.status == "cancelled" and result.xp == 0 and result.energy == 0)
	assert(f.training.projection(f.owner, f.id).progress.experience == 0)
	assert(session(f, "caminhada").id == "aurora:2")
	expectRejection("identidade", function() f.training.cancel(f.owner, f.id, s.id) end)
end)

test("suspende sessão expirada e permite cancelá-la", function()
	local f = Fixture.new()
	local s = session(f, "caminhada")
	f.time.now = s.dueAt + 601
	expectRejection("expirada", function() f.training.finish(f.owner, f.id, s.id) end)
	assert(f.training.cancel(f.owner, f.id, s.id).status == "cancelled")
end)

test("restringe recém-nascido, jovem e idoso à carga apropriada", function()
	local newborn = Fixture.new(nil, nil, START - 5)
	expectRejection("maturidade", function() session(newborn, "marcha_picada") end)
	expectRejection("intensidade", function() session(newborn, "doma_racional", 2) end)
	assert(complete(newborn, "doma_racional").energy == 0)
	local young = Fixture.new(nil, nil, START - 100_000)
	expectRejection("maturidade", function() session(young, "velocidade") end)
	assert(complete(young, "equilibrio", 2).energy == 10)
	local senior = Fixture.new(nil, nil, START - 31 * 86_400)
	expectRejection("maturidade", function() session(senior, "trote") end)
	assert(complete(senior, "caminhada").status == "completed")
end)

test("aplica limites raciais à marcha sem esconder os demais andamentos", function()
	local f = Fixture.new(nil, nil, nil, "teste")
	local p = f.training.projection(f.owner, f.id)
	assert(p.gait.marchaPicada == nil and p.gait.marchaBatida == nil and p.gait.trot ~= nil)
	assert(p.specialties.marcha_picada == nil and p.specialties.enduro ~= nil)
	expectRejection("racial", function() session(f, "marcha_batida") end)
	assert(complete(f, "trote").status == "completed")
end)

test("sessões de outro proprietário e entradas inválidas são rejeitadas", function()
	local f = Fixture.new()
	local s = session(f, "caminhada")
	expectRejection("outro proprietário", function() f.training.finish(f.other, f.id, s.id) end)
	expectRejection("horseId", function() f.training.projection(f.owner, "bad!") end)
	local next = f.training.cancel(f.owner, f.id, s.id).session.sequence + 1
	expectRejection("intensidade", function() f.training.start(f.owner, f.id, "caminhada", math.huge, next) end)
	expectRejection("sequence", function() f.training.start(f.owner, f.id, "caminhada", 1, 0 / 0) end)
	expectRejection("desconhecida", function() f.training.start(f.owner, f.id, "desconhecida", 1, next) end)
end)

test("revalida saúde no fim sem fechar sessão quando a condição piora", function()
	local f = Fixture.new()
	local s = session(f, "caminhada")
	f.time.now = s.dueAt
	local current = assert(f.horses.get(f.owner, f.id))
	f.horses.commitCareVitals(f.owner, f.id, current.state, { health = 45, energy = 100, trust = 0 })
	expectRejection("saúde", function() f.training.finish(f.owner, f.id, s.id) end)
	assert(f.training.projection(f.owner, f.id).active == s)
	assert(assert(f.horses.get(f.owner, f.id)).state.experience == 0)
end)

test("esforço intenso reduz energia, eleva estresse e limita novas cargas", function()
	local f = Fixture.new()
	local r = complete(f, "velocidade", 3)
	assert(r.energy == 36 and r.fatigue == 42 and r.xp > 61)
	f.time.now = r.recoveryUntil
	local state = f.care.get(f.owner, f.id)
	assert(state.state.needs.stress >= 9 and state.vitals.energy == 64)
	expectRejection("saúde ou carga", function() session(f, "velocidade", 3) end)
end)

test("sela disponível reduz apenas o custo temporário e pode ser retirada", function()
	local f = Fixture.new()
	f.inventory.create(f.owner, 4)
	local item = f.inventory.add(f.owner, "sela_marchador", 1)[1]
	f.inventory.equipHorse(f.owner, f.id, item)
	local p = complete(f, "marcha_picada")
	assert(p.energy == 6 and p.fatigue == 9)
	rest(f, p.recoveryUntil + 120)
	local s = session(f, "marcha_picada")
	assert(s.equipmentBonus == 2)
	f.inventory.unequipHorse(f.owner, f.id, "saddle")
	f.time.now = s.dueAt
	assert(f.training.finish(f.owner, f.id, s.id).energy == 8)
	assert(assert(f.breeding.getGenetics(f.owner, f.id)).genome.potential.marchaPicada == 50)
end)

test("retornos decrescentes e limite por atividade controlam repetição", function()
	local f = Fixture.new()
	local expected = { 24, 15, 8, 4 }
	for index, xp in ipairs(expected) do
		local r = complete(f, "doma_racional")
		assert(r.xp == xp and r.session.sequence == index)
		f.time.now = r.recoveryUntil
	end
	expectRejection("limite diário da atividade", function() session(f, "doma_racional") end)
	f.time.now += 86_400
	f.careAction("water", { source = "trough" })
	f.inventory.create(f.owner, 3)
	f.inventory.add(f.owner, "feno", 3)
	f.careAction("feed", { itemId = "feno", amount = 3 })
	assert(complete(f, "doma_racional").xp == 24)
end)

local compact: HorseTraining.Config = {
	levelCap = 2, xpScale = 25, skillCap = 20, dailyLimit = 2, activityLimit = 2,
	durationPercent = 75, recoveryPercent = 100, historyLimit = 2, finishGrace = 600,
}

test("cap de nível, XP, habilidade e limite agregado são configuráveis", function()
	local f = Fixture.new(compact, 5)
	local r = complete(f, "trabalho_chao")
	assert(r.xp == 25 and r.session.dueAt - r.session.startedAt == 90)
	rest(f, r.recoveryUntil + 300)
	local second = complete(f, "obediencia")
	assert(second.xp == 0)
	f.time.now = second.recoveryUntil + 300
	expectRejection("limite diário de sessões", function() session(f, "caminhada") end)
	local view = f.training.projection(f.owner, f.id)
	assert(view.progress.level == 2 and view.progress.nextLevelXp == nil and (view.acquired.obedience or 0) <= 10)
end)

test("habilidade para de crescer ao alcançar o teto genético", function()
	local f = Fixture.new(compact, 5)
	f.inventory.create(f.owner, 3)
	f.inventory.add(f.owner, "feno", 24)
	local last = 0
	for day = 0, 5 do
		f.time.now = START + day * 86_400
		f.care.advance(f.owner, f.id)
		while f.care.get(f.owner, f.id).state.needs.hydration < 92 do
			f.careAction("water", { source = "trough" })
			f.time.now += 60
			f.care.advance(f.owner, f.id)
		end
		while f.care.get(f.owner, f.id).state.needs.satiety < 92 do
			if f.inventory.quantity(f.owner, "feno") < 3 then f.inventory.add(f.owner, "feno", 12) end
			f.careAction("feed", { itemId = "feno", amount = 3 })
			f.time.now += 120
			f.care.advance(f.owner, f.id)
		end
		local r = complete(f, "doma_racional")
		last = r.gains.obedience or 0
	end
	assert(f.training.projection(f.owner, f.id).acquired.obedience == 9 and last == 0)
end)

test("condição de casco baixa bloqueia esforço com saúde e energia normais", function()
	local f = Fixture.new()
	local care = f.care.snapshot(f.owner, f.id)
	care.state.needs.hooves = 30
	local restored = Fixture.new(nil, nil, nil, nil, f.horses.snapshot(), care, START)
	expectRejection("saúde ou carga", function() session(restored, "caminhada") end)
	assert(restored.training.projection(restored.owner, restored.id).nextSequence == 1)
end)

test("ganhos maiores com potencial elevado não alteram o genótipo", function()
	local low = Fixture.new(nil, 10)
	local high = Fixture.new(nil, 95)
	local gene = assert(high.breeding.getGenetics(high.owner, high.id)).genome
	local small = complete(low, "equilibrio")
	local large = complete(high, "equilibrio")
	assert(large.gains.balance > small.gains.balance)
	assert(assert(high.breeding.getGenetics(high.owner, high.id)).genome == gene)
	assert(gene.potential.conformation == 95)
end)

test("prática de marcha sobe a nota e a especialização correspondente", function()
	local f = Fixture.new()
	local before = f.training.projection(f.owner, f.id)
	local r = complete(f, "marcha_picada")
	rest(f, r.recoveryUntil + 300)
	f.careAction("water", { source = "trough" })
	local result = f.training.projection(f.owner, f.id)
	assert(result.gait.marchaPicada > before.gait.marchaPicada)
	assert((result.specialtyPractice.marcha_picada or 0) > 0 and result.specialties.marcha_picada > 0)
	assert(result.regularity > 0)
end)

test("rejeita relógio regressivo e preserva estado após interrupção do commit", function()
	local f = Fixture.new()
	local s = session(f, "resistencia")
	f.time.now -= 1
	expectRejection("regressivo", function() f.training.cancel(f.owner, f.id, s.id) end)
	f.time.now = s.dueAt
	f.time.fail = true
	expectRejection("interrupção", function() f.training.finish(f.owner, f.id, s.id) end)
	local raw = f.care.get(f.owner, f.id)
	assert(raw.state.lastUpdatedAt == START and raw.vitals.energy == 100)
	assert(f.training.projection(f.owner, f.id).active == s)
	assert(assert(f.horses.get(f.owner, f.id)).state.trainingReward == nil)
	f.time.fail = false
	assert(f.training.finish(f.owner, f.id, s.id).xp == 65)
end)

test("restaura sessão ativa e snapshot coerente e bloqueia snapshot anterior à recompensa", function()
	local f = Fixture.new()
	local s = session(f, "resistencia")
	local active = f.training.snapshot(f.owner, f.id)
	local beforeHorse, beforeCare = f.horses.snapshot(), f.care.snapshot(f.owner, f.id)
	local dst = Fixture.new(nil, nil, nil, nil, beforeHorse, beforeCare, s.dueAt)
	dst.training.restore(dst.owner, dst.id, active)
	assert(dst.training.finish(dst.owner, dst.id, s.id).xp == 65)
	local completed = dst.training.snapshot(dst.owner, dst.id)
	local savedHorse, savedCare = dst.horses.snapshot(), dst.care.snapshot(dst.owner, dst.id)
	local restored = Fixture.new(nil, nil, nil, nil, savedHorse, savedCare, s.dueAt)
	expectRejection("XP", function() restored.training.restore(restored.owner, restored.id, active) end)
	restored.training.restore(restored.owner, restored.id, completed)
	assert(restored.training.projection(restored.owner, restored.id).progress.experience == 65)
	expectRejection("já processada", function() restored.training.finish(restored.owner, restored.id, s.id) end)
end)

test("marcador protege mesmo quando o XP já atingiu seu teto e sobrevive ao descanso", function()
	local f = Fixture.new(compact)
	local r = complete(f, "resistencia")
	rest(f, r.recoveryUntil + 300)
	local s = session(f, "resistencia")
	local pending = f.training.snapshot(f.owner, f.id)
	f.time.now = s.dueAt
	local rewarded = f.training.finish(f.owner, f.id, s.id)
	assert(rewarded.xp == 0 and pending.experience == f.training.snapshot(f.owner, f.id).experience)
	local saved = f.horses.snapshot()
	local dst = Fixture.new(compact, nil, nil, nil, saved, f.care.snapshot(f.owner, f.id), f.time.now)
	expectRejection("revisão", function() dst.training.restore(dst.owner, dst.id, pending) end)
	assert((assert(dst.horses.get(dst.owner, dst.id)).state.trainingReward or 0) == 2)
end)

test("rejeita corrupção de snapshots e preserva histórico limitado e independente", function()
	local f = Fixture.new(compact)
	for _ = 1, 3 do
		local s = session(f, "caminhada")
		f.training.cancel(f.owner, f.id, s.id)
	end
	local s = session(f, "caminhada")
	local snap = f.training.snapshot(f.owner, f.id)
	assert(#snap.state.history == 2 and snap.state.history[1].session.sequence == 2)
	local function reject(fragment: string, mutate: (any) -> ())
		local saved: any = f.training.snapshot(f.owner, f.id)
		mutate(saved)
		expectRejection(fragment, function() f.buildTraining().restore(f.owner, f.id, saved) end)
	end
	reject("identidade", function(value) value.schemaVersion = 2 end)
	reject("habilidade", function(value) value.state.skills.speed = math.huge end)
	reject("contagem", function(value) value.state.counts.caminhada = -1 end)
	reject("histórico", function(value) value.state.history[1] = nil end)
	reject("dueAt", function(value)
		value.state.active = table.clone(value.state.active)
		value.state.active.dueAt = START
	end)
	local loaded = f.buildTraining()
	loaded.restore(f.owner, f.id, snap)
	table.clear(snap.state.history)
	assert(#loaded.projection(f.owner, f.id).history == 2)
	f.time.now = s.dueAt
	assert(loaded.finish(f.owner, f.id, s.id).xp == 25)
end)

print(string.format("%d aprovados, %d reprovados", passed, failed))
assert(failed == 0, "a suíte contém falhas")
