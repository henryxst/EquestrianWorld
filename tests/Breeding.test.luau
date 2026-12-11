--!strict

local Genetics = require("../src/server/breeding/Genetics")
local Breeding = require("../src/server/breeding/Breeding")
local HorseRegistry = require("../src/server/horses/HorseRegistry")
local HorseCare = require("../src/server/care/HorseCare")
local BreedCatalog = require("../src/shared/catalog/BreedCatalog")

local OWNER, OTHER = 42, 77
local SIRE, MARE, FOREIGN = "sire", "mare", "foreign"
local START = 1000
local BREED = "mangalarga_marchador"
local CONFIG: Breeding.Config = {
	newbornAge = 10, foalAge = 30, adultAge = 100, seniorAge = 1000, cycleSeconds = 40, receptiveSeconds = 10,
	cycleVariationSeconds = 0, gestationSeconds = 50, recoverySeconds = 20, attemptCooldown = 12,
	relatedDepth = 2, fertility = 0.9, spread = 3, minHealth = 70, minBodyCondition = 55,
}

local function profile(
	sex: "mare" | "stallion", bornAt: number, coat: string, sireId: string?, damId: string?
): HorseRegistry.HorseProfile
	return {
		name = "Cavalo de teste", breedId = BREED, sex = sex, bornAt = bornAt, coatId = coat, markings = {},
		heightCm = 150, weightKg = 450, temperamentId = "atento", attributes = { speed = 80, endurance = 37, agility = 28 },
		sireId = sireId, damId = damId,
	}
end

local function fixture(snapshot: HorseRegistry.Snapshot?, at: number?)
	local time = { at = at or START, roll = 0.1, failBirth = false, failAfterBirth = false, draws = 0, pregnancyId = nil :: string? }
	local ids = { SIRE, MARE, FOREIGN, "extra", "extra_2" }
	local nextHorse, nextPregnancy = 0, 0
	local horses = HorseRegistry.new({
		generateId = function()
			nextHorse += 1
			return if snapshot then "restored_horse_" .. nextHorse else ids[nextHorse] or ("horse_" .. nextHorse)
		end,
		now = function() return time.at end,
		hasBreed = function(id) return BreedCatalog.get(id) ~= nil end,
	}, snapshot)
	if not snapshot then
		horses.create(OWNER, profile("stallion", 900, "preto"))
		horses.create(OWNER, profile("mare", 900, "castanho"))
		horses.create(OTHER, profile("mare", 900, "alazao"))
	end
	local care = HorseCare.new({
		now = function() return time.at end,
		random = function() return time.roll end,
		getHorse = horses.get, commitCareVitals = horses.commitCareVitals,
		has = function() return false end,
		remove = function() error("estoque de cuidados fora da reprodução") end,
		getIndividual = function() return nil end,
	})
	for _, owner in ipairs({ OWNER, OTHER }) do
		for _, horse in ipairs(horses.list(owner)) do care.create(owner, horse.id) end
	end
	local function newBreeding(options: Breeding.Config?)
		return Breeding.new({
			now = function() return time.at end,
			random = function()
				time.draws += 1
				return time.roll
			end,
			generateId = function()
				nextPregnancy += 1
				return time.pregnancyId or ("pregnancy_" .. nextPregnancy)
			end,
			get = horses.get,
			listIds = function(owner)
				local result: { string } = {}
				for _, horse in ipairs(horses.list(owner)) do table.insert(result, horse.id) end
				return result
			end,
			getBirth = horses.getBirth,
			createFoal = function(owner, id, data)
				assert(not time.failBirth, "falha de registro simulada")
				local foal = horses.createFoal(owner, id, data)
				assert(not time.failAfterBirth, "falha após registro simulada")
				return foal
			end,
			getBodyCondition = care.getBodyCondition,
			allowsCoat = BreedCatalog.allowsBreedingCoat, genetics = Genetics,
		}, options or CONFIG)
	end
	return { time = time, horses = horses, care = care, breeding = newBreeding(), newBreeding = newBreeding }
end

local function enrolled()
	local f = fixture()
	f.breeding.enroll(OWNER, SIRE)
	f.breeding.enroll(OWNER, MARE)
	return f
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

local function genotype(ep: string, em: string, ap: string, am: string): Genetics.Genome
	local base = Genetics.founder("preto", 150, 450)
	return Genetics.validate({
		extension = { paternal = ep, maternal = em }, agouti = { paternal = ap, maternal = am },
		potential = base.potential,
	})
end

test("Extension mascara Agouti e a dominância expressa as três pelagens", function()
	assert(Genetics.phenotype(genotype("e", "e", "A", "A")) == "alazao")
	assert(Genetics.phenotype(genotype("E", "e", "a", "a")) == "preto")
	assert(Genetics.phenotype(genotype("e", "E", "a", "A")) == "castanho")
	assert(BreedCatalog.allowsBreedingCoat(BREED, "alazao"))
	assert(not BreedCatalog.allowsBreedingCoat(BREED, "tordilho"))
	assert(not BreedCatalog.allowsBreedingCoat("outra", "preto"))
end)

test("segrega alelos paternos e maternos separadamente por locus", function()
	local sire = genotype("E", "e", "a", "a")
	local dam = genotype("e", "e", "A", "a")
	local values = { 0.9, 0.1, 0.1, 0.1 }
	local i = 0
	local function random(): number
		i += 1
		return values[i] or 0.5
	end
	local child = Genetics.cross(sire, dam, random, 5)
	assert(child.extension.paternal == "e" and child.extension.maternal == "e")
	assert(child.agouti.paternal == "a" and child.agouti.maternal == "A")
	assert(Genetics.phenotype(child) == "alazao" and Genetics.canInherit(child, sire, dam, 5))
	i = 0
	local same = Genetics.cross(sire, dam, random, 5)
	assert(child.extension.paternal == same.extension.paternal and child.potential.speed == same.potential.speed)
	assert(not Genetics.canInherit(genotype("e", "E", "a", "A"), sire, dam, 5))
end)

test("duplo recessivo e heterozigotos produzem as combinações mendelianas esperadas", function()
	local parent = genotype("E", "e", "a", "a")
	local blacks, reds = 0, 0
	for _, first in ipairs({0.25, 0.75}) do
		for _, second in ipairs({0.25, 0.75}) do
			local draws, i = { first, second }, 0
			local foal = Genetics.cross(parent, parent, function()
				i += 1
				return draws[i] or 0.5
			end, 0)
			if Genetics.phenotype(foal) == "preto" then blacks += 1 else reds += 1 end
		end
	end
	assert(blacks == 3 and reds == 1)
end)

test("valida alelos, sorteios, limites e herança quantitativa", function()
	local p = Genetics.founder("alazao", 900, 10)
	assert(p.potential.heightCm == 180 and p.potential.weightKg == 250)
	assert(table.isfrozen(p) and table.isfrozen(p.agouti) and table.isfrozen(p.potential))
	expectRejection("Extension", function() genotype("X", "e", "A", "a") end)
	expectRejection("Agouti", function() genotype("E", "e", "X", "a") end)
	expectRejection("aleatoriedade", function() Genetics.roll(function() return 0 / 0 end) end)
	expectRejection("variabilidade", function() Genetics.cross(p, p, function() return 0.5 end, 21) end)
	local child = Genetics.cross(p, p, function() return 0.999 end, 3)
	assert(child.potential.speed == 53 and child.potential.heightCm == 180)
	assert(not Genetics.canInherit(child, p, p, 2))
end)

test("migra fundador uma vez sem transformar velocidade adquirida em potencial", function()
	local f = fixture()
	assert(f.breeding.getGenetics(OWNER, SIRE) == nil)
	local founder = f.breeding.enroll(OWNER, SIRE)
	assert(founder.origin == "simulated_founder" and founder.genome.potential.speed == 50)
	assert(assert(f.horses.get(OWNER, SIRE)).profile.attributes.speed == 80)
	expectRejection("já cadastrada", function() f.breeding.enroll(OWNER, SIRE) end)
	local assigned = f.breeding.enroll(OWNER, MARE, genotype("E", "E", "A", "a"))
	assert(assigned.origin == "server_assigned")
	local unknown = f.horses.create(OWNER, profile("mare", 900, "tordilho"))
	expectRejection("pelagem legada", function() f.breeding.enroll(OWNER, unknown.id) end)
	expectRejection("pelagem incompatível", function()
		f.breeding.enroll(OWNER, unknown.id, genotype("e", "e", "A", "A"))
	end)
end)

test("exibe ancestral, avós, descendentes e profundidade mínima", function()
	local f = enrolled()
	local mother = f.horses.create(OWNER, profile("mare", 900, "castanho", SIRE))
	local child = f.horses.create(OWNER, profile("stallion", 950, "preto", nil, mother.id))
	local tree = f.breeding.pedigree(OWNER, child.id)
	assert(tree.damId == mother.id and tree.ancestors[mother.id] == 1 and tree.ancestors[SIRE] == 2)
	assert(f.breeding.pedigree(OWNER, SIRE).descendants[child.id] == 2)
end)

test("impede cruzamentos entre ancestrais e descendentes e entre meio irmãos", function()
	local f = enrolled()
	local daughter = f.horses.create(OWNER, profile("mare", 900, "castanho", SIRE))
	f.care.create(OWNER, daughter.id)
	f.breeding.enroll(OWNER, daughter.id)
	expectRejection("parentesco proibido", function() f.breeding.attempt(OWNER, SIRE, daughter.id, 1) end)
	local brother = f.horses.create(OWNER, profile("stallion", 900, "preto", SIRE))
	f.care.create(OWNER, brother.id)
	f.breeding.enroll(OWNER, brother.id)
	expectRejection("parentesco proibido", function() f.breeding.attempt(OWNER, brother.id, daughter.id, 1) end)
end)

test("detecta ciclos importados antes de consultar pedigree ou cobrir", function()
	local f = enrolled()
	f.horses.create(OWNER, profile("mare", 900, "castanho", "extra_2"))
	f.horses.create(OWNER, profile("stallion", 900, "preto", "extra"))
	expectRejection("ciclo inválido", function() f.breeding.pedigree(OWNER, "extra") end)
	expectRejection("ciclo inválido", function() f.breeding.attempt(OWNER, SIRE, MARE, 1) end)
end)

test("exige propriedade, sexo, maturidade e condição atual no HorseCare", function()
	local f = enrolled()
	expectRejection("outro proprietário", function() f.breeding.attempt(OWNER, SIRE, FOREIGN, 1) end)
	expectRejection("sexos incompatíveis", function() f.breeding.attempt(OWNER, MARE, SIRE, 1) end)
	expectRejection("horseId", function() f.breeding.attempt(OWNER, "!", MARE, 1) end)
	local foal = f.horses.create(OWNER, profile("stallion", START, "preto"))
	f.care.create(OWNER, foal.id)
	f.breeding.enroll(OWNER, foal.id)
	expectRejection("maturidade", function() f.breeding.attempt(OWNER, foal.id, MARE, 1) end)
	local withoutCare = f.horses.create(OWNER, profile("stallion", 900, "preto"))
	f.breeding.enroll(OWNER, withoutCare.id)
	expectRejection("maturidade", function() f.breeding.attempt(OWNER, withoutCare.id, MARE, 1) end)
	local horse = assert(f.horses.get(OWNER, SIRE))
	f.horses.commitCareVitals(OWNER, SIRE, horse.state, {health = 60, energy = 100, trust = 0})
	expectRejection("saúde", function() f.breeding.attempt(OWNER, SIRE, MARE, 1) end)
end)

test("verifica janela estral, registra falha fértil e impede replay", function()
	local f = enrolled()
	assert(f.breeding.cycle(OWNER, MARE).phase == "receptive")
	assert(f.breeding.eligibility(OWNER, SIRE, MARE).fertility > 0)
	f.time.roll = 0.999
	assert(f.breeding.attempt(OWNER, SIRE, MARE, 1).pregnancyId == nil)
	assert(#f.breeding.history(OWNER, MARE) == 1)
	expectRejection("sequência", function() f.breeding.attempt(OWNER, SIRE, MARE, 1) end)
	expectRejection("intervalo", function() f.breeding.attempt(OWNER, SIRE, MARE, 2) end)
	f.time.at += 15
	local cycle = f.breeding.cycle(OWNER, MARE)
	assert(cycle.phase == "between_cycles" and cycle.nextReceptiveAt == 1040)
	expectRejection("janela", function() f.breeding.attempt(OWNER, SIRE, MARE, 2) end)
	f.time.at = 1040
	f.time.roll = 0.1
	assert(f.breeding.attempt(OWNER, SIRE, MARE, 2).pregnancyId)
end)

test("bloqueia cobertura simultânea do garanhão e segunda gestação da égua", function()
	local f = enrolled()
	local another = f.horses.create(OWNER, profile("mare", 900, "alazao"))
	f.care.create(OWNER, another.id)
	f.breeding.enroll(OWNER, another.id)
	local pregnancy = assert(f.breeding.attempt(OWNER, SIRE, MARE, 1).pregnancyId)
	expectRejection("intervalo", function() f.breeding.attempt(OWNER, SIRE, another.id, 1) end)
	f.time.at += 40
	expectRejection("janela", function() f.breeding.attempt(OWNER, SIRE, MARE, 2) end)
	f.time.pregnancyId = pregnancy
	expectRejection("duplicada", function() f.breeding.attempt(OWNER, SIRE, another.id, 1) end)
	assert(#f.breeding.history(OWNER, another.id) == 0)
end)

test("gestação define sexo e genes uma vez e impede nascimento antecipado", function()
	local f = enrolled()
	local id = assert(f.breeding.attempt(OWNER, SIRE, MARE, 1).pregnancyId)
	local conceived = f.breeding.getPregnancy(OWNER, id)
	assert(conceived.status == "gestating" and conceived.progress == 0)
	assert(conceived.pregnancy.startedAt == START and conceived.pregnancy.dueAt == 1050)
	local draws = f.time.draws
	f.time.roll = 0.999
	f.time.at += 25
	assert(f.breeding.getPregnancy(OWNER, id).progress == 0.5)
	expectRejection("andamento", function() f.breeding.birth(OWNER, id) end)
	expectRejection("inexistente", function() f.breeding.birth(OTHER, id) end)
	assert(f.time.draws == draws)
end)

test("falha de registro permite repetir o parto sem rerrolar nem duplicar", function()
	local f = enrolled()
	local id = assert(f.breeding.attempt(OWNER, SIRE, MARE, 1).pregnancyId)
	local expected = f.breeding.getPregnancy(OWNER, id).pregnancy
	assert(f.breeding.cycle(OWNER, MARE).phase == "pregnant")
	f.time.at = 1050
	f.time.failBirth = true
	expectRejection("falha de registro", function() f.breeding.birth(OWNER, id) end)
	assert(f.breeding.getPregnancy(OWNER, id).status == "due")
	assert(f.breeding.cycle(OWNER, MARE).phase == "due")
	assert(#f.horses.list(OWNER) == 2)
	f.time.failBirth = false
	f.time.roll = 0.999
	local foal = f.breeding.birth(OWNER, id)
	assert(foal.birthId == id and foal.profile.sireId == SIRE and foal.profile.damId == MARE)
	assert(foal.profile.sex == expected.sex and foal.profile.coatId == Genetics.phenotype(expected.genome))
	assert(foal.state.health == 100 and foal.profile.bornAt == 1050 and foal.profile.attributes.speed == 0)
	assert(assert(f.breeding.getGenetics(OWNER, foal.id)).genome == expected.genome)
	assert(f.breeding.birth(OWNER, id) == foal and #f.horses.list(OWNER) == 3)
	assert(f.breeding.cycle(OWNER, MARE).phase == "recovery")
	f.time.at += 20
	assert(f.breeding.cycle(OWNER, MARE).phase == "receptive")
end)

test("reconcilia uma interrupção após gravar o potro", function()
	local f = enrolled()
	local id = assert(f.breeding.attempt(OWNER, SIRE, MARE, 1).pregnancyId)
	f.time.at = 1050
	f.time.failAfterBirth = true
	expectRejection("falha após registro", function() f.breeding.birth(OWNER, id) end)
	local foal = assert(f.horses.getBirth(OWNER, id))
	f.time.failAfterBirth = false
	assert(f.breeding.birth(OWNER, id).id == foal.id and #f.horses.list(OWNER) == 3)
end)

test("restaura cobertura sem prenhez e gestações sucessivas após recuperação", function()
	local f = enrolled()
	f.time.roll = 0.999
	assert(f.breeding.attempt(OWNER, SIRE, MARE, 1).pregnancyId == nil)
	f.time.at, f.time.roll = 1040, 0.1
	local first = assert(f.breeding.attempt(OWNER, SIRE, MARE, 2).pregnancyId)
	f.time.at = 1090
	f.breeding.birth(OWNER, first)
	f.time.at = 1110
	local second = assert(f.breeding.attempt(OWNER, SIRE, MARE, 3).pregnancyId)
	local dst = fixture(f.horses.snapshot(), 1110)
	dst.breeding.restore(OWNER, f.breeding.snapshot(OWNER))
	assert(#dst.breeding.history(OWNER, MARE) == 3)
	assert(dst.breeding.getPregnancy(OWNER, first).status == "born")
	assert(dst.breeding.getPregnancy(OWNER, second).status == "gestating")
end)

test("crescimento projeta cinco estágios, dimensões e maturidade sem mudar idade oficial", function()
	local f = enrolled()
	local id = assert(f.breeding.attempt(OWNER, SIRE, MARE, 1).pregnancyId)
	f.time.at = 1050
	local foal = f.breeding.birth(OWNER, id)
	f.care.create(OWNER, foal.id)
	local newborn = f.breeding.growth(OWNER, foal.id)
	assert(newborn.stage == "newborn" and newborn.heightCm == foal.profile.heightCm)
	assert(newborn.weightKg == foal.profile.weightKg and not newborn.canRide)
	f.time.at += 10
	assert(f.breeding.growth(OWNER, foal.id).stage == "foal")
	f.time.at += 30
	local young = f.breeding.growth(OWNER, foal.id)
	assert(young.stage == "young" and young.canTrain and not young.canRide)
	f.time.at += 60
	local adult = f.breeding.growth(OWNER, foal.id)
	assert(adult.stage == "adult" and adult.mature and adult.canBreed and adult.canRide)
	assert(adult.heightCm > newborn.heightCm and adult.weightKg > newborn.weightKg and adult.ageSeconds == 100)
	f.time.at += 900
	local senior = f.breeding.growth(OWNER, foal.id)
	assert(senior.stage == "senior" and not senior.canBreed)
	assert(assert(f.horses.get(OWNER, foal.id)).profile.bornAt == 1050)
end)

test("restaura o lote de gestações e preserva genes e origem após reconexão", function()
	local f = enrolled()
	local id = assert(f.breeding.attempt(OWNER, SIRE, MARE, 1).pregnancyId)
	local plan = f.breeding.getPregnancy(OWNER, id).pregnancy
	local saved = f.breeding.snapshot(OWNER)
	local restored = fixture(f.horses.snapshot(), 1050)
	restored.time.roll = 0.999
	restored.breeding.restore(OWNER, saved)
	local foal = restored.breeding.birth(OWNER, id)
	local genetics = assert(restored.breeding.getGenetics(OWNER, foal.id))
	assert(genetics.origin == "offspring" and genetics.genome.extension.paternal == plan.genome.extension.paternal)
	assert(genetics.genome.potential.marchaPicada == plan.genome.potential.marchaPicada)
	assert(restored.time.draws == 0)
	expectRejection("já inicializada", function() restored.breeding.restore(OWNER, saved) end)
end)

test("registro adiantado em relação ao snapshot de gestação não cria outro potro", function()
	local f = enrolled()
	local id = assert(f.breeding.attempt(OWNER, SIRE, MARE, 1).pregnancyId)
	local saved = f.breeding.snapshot(OWNER)
	f.time.at = 1050
	local foal = f.breeding.birth(OWNER, id)
	local restored = fixture(f.horses.snapshot(), 1050)
	restored.breeding.restore(OWNER, saved)
	assert(restored.breeding.getPregnancy(OWNER, id).status == "born")
	assert(restored.breeding.birth(OWNER, id).id == foal.id and #restored.horses.list(OWNER) == 3)
	expectRejection("já tem genética", function() restored.breeding.enroll(OWNER, foal.id) end)
end)

test("rejeita relógio regressivo, sequência malformada e restauração futura", function()
	local f = enrolled()
	local saved = f.breeding.snapshot(OWNER)
	f.time.at -= 1
	expectRejection("regressivo", function() f.breeding.cycle(OWNER, MARE) end)
	expectRejection("observedAt", function() f.newBreeding().restore(OWNER, saved) end)
	f.time.at = START
	expectRejection("sequence", function() f.breeding.attempt(OWNER, SIRE, MARE, 0 / 0) end)
	expectRejection("sequence", function() f.breeding.attempt(OWNER, SIRE, MARE, math.huge) end)
	expectRejection("sequence", function() f.breeding.attempt(OWNER, SIRE, MARE, 1.2) end)
	assert(#f.breeding.history(OWNER, MARE) == 0)
end)

test("rejeita snapshots adulterados por identidade, prazo, histórico e transmissão", function()
	local f = fixture()
	f.breeding.enroll(OWNER, SIRE, genotype("E", "E", "a", "a"))
	f.breeding.enroll(OWNER, MARE, genotype("E", "E", "A", "A"))
	local id = assert(f.breeding.attempt(OWNER, SIRE, MARE, 1).pregnancyId)
	local function reject(fragment: string, mutate: (any) -> ())
		local snapshot: any = f.breeding.snapshot(OWNER)
		mutate(snapshot)
		local fresh = f.newBreeding()
		expectRejection(fragment, function() fresh.restore(OWNER, snapshot) end)
		fresh.restore(OWNER, f.breeding.snapshot(OWNER))
	end
	reject("versão ou proprietário", function(saved) saved.ownerUserId = OTHER end)
	reject("dueAt", function(saved)
		local forged = table.clone(saved.pregnancies[id])
		forged.dueAt += 1
		saved.pregnancies[id] = forged
	end)
	reject("herança impossível", function(saved)
		local forged = table.clone(saved.pregnancies[id])
		forged.genome = genotype("e", "e", "A", "a")
		saved.pregnancies[id] = forged
	end)
	reject("gestação sem tentativa", function(saved) saved.attempts = {} end)
	reject("histórico descontínuo", function(saved) saved.attempts[2], saved.attempts[1] = saved.attempts[1], nil end)
	reject("gestação ausente", function(saved) saved.pregnancies = {} end)
end)

test("registro valida proveniência única e preserva birthId após alteração de vitais", function()
	local f = enrolled()
	local id = assert(f.breeding.attempt(OWNER, SIRE, MARE, 1).pregnancyId)
	f.time.at = 1050
	local foal = f.breeding.birth(OWNER, id)
	expectRejection("outro nascimento", function()
		f.horses.createFoal(OWNER, id, profile("stallion", 1050, "preto", SIRE, MARE))
	end)
	expectRejection("birthId de cavalo duplicado", function()
		f.horses.createFoal(OTHER, id, profile("mare", 1050, "preto", SIRE, MARE))
	end)
	f.horses.commitCareVitals(OWNER, foal.id, assert(f.horses.get(OWNER, foal.id)).state,
		{ health = 95, energy = 95, trust = 0 })
	assert(assert(f.horses.getBirth(OWNER, id)).state.health == 95)
	assert(f.horses.getBirth(OTHER, id) == nil)
	local saved = f.horses.snapshot()
	local duplicate: any = table.clone(foal)
	duplicate.id = "duplicado"
	table.insert(saved.horses, duplicate)
	expectRejection("birthId de cavalo duplicado", function() fixture(saved, 1050) end)
end)

print(string.format("%d aprovados, %d reprovados", passed, failed))
assert(failed == 0, "a suíte contém falhas")
