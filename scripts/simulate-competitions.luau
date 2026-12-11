--!strict

local Fixture = require("../tests/CompetitionFixture")
local Catalog = require("../src/server/competitions/CompetitionCatalog")

type Scenario = { name: string, skill: number, genetics: number, level: number, picada: number?, batida: number?,
	fatigue: number?, cheat: boolean? }
local profiles: { Scenario } = {
	{ name = "Iniciante", skill = 18, genetics = 45, level = 1 },
	{ name = "Genética alta, pouco treino", skill = 18, genetics = 98, level = 1 },
	{ name = "Bem treinado", skill = 68, genetics = 50, level = 6 },
	{ name = "Especialista em picada", skill = 76, genetics = 65, level = 8, picada = 95, batida = 30 },
	{ name = "Especialista em batida", skill = 76, genetics = 65, level = 8, picada = 30, batida = 95 },
	{ name = "Fatigado", skill = 81, genetics = 80, level = 6, fatigue = 75 },
	{ name = "Tentativa de explorar premiação", skill = 60, genetics = 70, level = 5, cheat = true },
}

local function horse(p: Scenario): Catalog.Horse
	local s = p.skill
	return {
		breed = "mangalarga_marchador", sex = "mare", age = 500, stage = "adult",
		maturity = 1, experience = (p.level - 1) * 180, level = p.level, rideable = true, equipped = true, busy = false,
		readiness = { health = 95, energy = 90, hydration = 85, fatigue = p.fatigue or 10, stress = 15,
			fitness = math.max(s, 40), bodyCondition = 70, severity = 0 },
		skills = { marchaPicada = p.picada or s, marchaBatida = p.batida or s, balance = s, coordination = s,
			gaitControl = s, transitions = s, obedience = s, endurance = s },
		genetics = { marchaPicada = p.genetics, marchaBatida = p.genetics }, specialties = {},
	}
end

local function result(p: Scenario, mode: Catalog.Mode): string
	local h = horse(p)
	local tier = if p.level <= 3 then "iniciante" else "aberta"
	local reason = Catalog.eligibility(mode, { tier = tier, minAge = 0, minLevel = 1 }, h)
	if reason then return "recusado (" .. reason .. ")" end
	local score = Catalog.evaluate(mode, h, { precision = 75, pace = 72, transitions = 70,
		faults = if p.cheat then 6 else 0, abandoned = false })
	return if score.reason then "DQ (" .. score.reason .. ")" else string.format("%.2f", score.total / 100)
end

print("| Perfil | Categoria | Marcha picada /100 | Marcha batida /100 |")
print("| --- | --- | ---: | ---: |")
for _, scenario in ipairs(profiles) do
	print(string.format("| %s | %s | %s | %s |", scenario.name, if scenario.level <= 3 then "Iniciante" else "Aberta",
		result(scenario, Catalog.modes.marcha_picada), result(scenario, Catalog.modes.marcha_batida)))
end

local t = Fixture.new()
local d = t.api.create(t.admin, t.draft("economia"))
t.participants(d.id)
local ok = pcall(t.api.enter, t.f.seller, d.id, t.f.sire)
assert(not ok)
local podium = t.finish(d)
t.api.finalize(t.admin, d.id)
local remaining = t.f.economy.balance(t.f.seller) + t.f.economy.balance(t.f.buyer)
assert(remaining == 3935 and podium[1].award + podium[2].award == 135)
local property = assert(t.world.property.findId(podium[1].owner))
print(string.format("Duas inscrições de %d SEL, %d SEL pagos, redução líquida de %d SEL, reputação do vencedor %d.",
	d.fee, podium[1].award + podium[2].award, 4000 - remaining, t.api.reputation(property)))
print("A segunda inscrição pela mesma conta foi recusada. Repetir a finalização preservou os saldos.")
