--!strict

local Fixture = require("../tests/TrainingFixture")

type Case = {
	name: string, potential: number, activities: { string }, intensity: number, dailyCare: boolean, restBetween: boolean,
}

local regular = { "trabalho_chao", "caminhada", "equilibrio", "resistencia" }
local cases: { Case } = {
	{ name = "Iniciante", potential = 50, activities = { "trabalho_chao" }, intensity = 1, dailyCare = true,
		restBetween = true },
	{ name = "Potencial alto", potential = 95, activities = regular, intensity = 1, dailyCare = true,
		restBetween = true },
	{ name = "Regular", potential = 50, activities = regular, intensity = 1, dailyCare = true,
		restBetween = true },
	{ name = "Excessivo", potential = 50,
		activities = { "velocidade", "velocidade", "velocidade", "velocidade", "velocidade", "velocidade" },
		intensity = 3, dailyCare = true, restBetween = false },
	{ name = "Especialista em marcha", potential = 50,
		activities = { "marcha_picada", "transicoes", "marcha_picada", "equilibrio" },
		intensity = 1, dailyCare = true, restBetween = true },
	{ name = "Cuidado insuficiente", potential = 50, activities = regular, intensity = 1, dailyCare = false,
		restBetween = false },
}

local function hydrate(f: typeof(Fixture.new()))
	while f.care.get(f.owner, f.id).state.needs.hydration < 92 do
		f.careAction("water", { source = "trough" })
		f.time.now += 60
		f.care.advance(f.owner, f.id)
	end
end

local function feed(f: typeof(Fixture.new()))
	while f.care.get(f.owner, f.id).state.needs.satiety < 92 do
		if f.inventory.quantity(f.owner, "feno") < 3 then f.inventory.add(f.owner, "feno", 12) end
		f.careAction("feed", { itemId = "feno", amount = 3 })
		f.time.now += 120
		f.care.advance(f.owner, f.id)
	end
end

local function prepareDay(f: typeof(Fixture.new()))
	f.care.advance(f.owner, f.id)
	hydrate(f)
	feed(f)
	f.careAction("rest")
	f.time.now += 1200
	f.care.advance(f.owner, f.id)
end

print("| Perfil | Concluídas | Bloqueadas | XP | Nível | Obediência | Resistência | Cond. | Nota MP | Esp. MP | Energia | Água |")
print("| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |")
for _, case in ipairs(cases) do
	local f = Fixture.new(nil, case.potential)
	f.inventory.create(f.owner, 6)
	local complete, rejected = 0, 0
	for day = 0, 6 do
		f.time.now = Fixture.START + day * 86_400
		if case.dailyCare then prepareDay(f) end
		for _, activity in ipairs(case.activities) do
			local current = f.training.projection(f.owner, f.id)
			f.time.now = math.max(f.time.now, current.recoveryUntil)
			local ok, candidate = pcall(f.training.start, f.owner, f.id, activity, case.intensity, current.nextSequence, nil)
			if ok then
				f.time.now = candidate.dueAt
				local result = f.training.finish(f.owner, f.id, candidate.id)
				complete += 1
				if case.restBetween then
					f.careAction("rest")
					f.time.now = result.recoveryUntil + 300
					f.care.advance(f.owner, f.id)
					hydrate(f)
					feed(f)
				end
			else
				local rejection = tostring(candidate)
				assert(string.find(rejection, "saúde ou carga", 1, true)
					or string.find(rejection, "idade ou maturidade", 1, true)
					or string.find(rejection, "limite diário", 1, true), rejection)
				rejected += 1
				f.time.now += 60
			end
		end
	end
	local projected = f.training.projection(f.owner, f.id)
	local health = f.care.previewTraining(f.owner, f.id, f.time.now)
	print(string.format("| %s | %d | %d | %d | %d | %d | %d | %.0f | %d | %d | %.0f | %.0f |", case.name,
		complete, rejected, projected.progress.experience, projected.progress.level, projected.attributes.obedience,
		projected.attributes.endurance, projected.fitness, projected.gait.marchaPicada, projected.specialties.marcha_picada,
		health.energy, health.hydration))
end
