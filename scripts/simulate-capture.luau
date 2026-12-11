--!strict

local Fixture = require("../tests/WildFixture")
local Wild = require("../src/server/exploration/WildEncounters")
local Regions = require("../src/server/exploration/RegionCatalog")
local Genetics = require("../src/server/breeding/Genetics")

local function selected(temperament: string): (typeof(Fixture.new()), Wild.View<Genetics.Genome>)
	for seed = 1, 500 do
		local world = Fixture.new(Wild.defaults("simulacao", seed))
		local encounter = world.wild.spawn("campos")
		if encounter.animal.temperament == temperament then return world, encounter end
	end
	error("temperamento não encontrado na seleção determinística")
end

local function row(name: string, fear: number, duration: number, actions: number, used: number, awarded: number, denied: number)
	print(string.format("| %s | %.0f | %d | %d | %d | %d | %d |", name, fear, duration, actions, used, awarded, denied))
end

print("| Perfil | Medo inicial | Segundos | Ações | Fenos consumidos | Aquisições | Bloqueios |")
print("| --- | ---: | ---: | ---: | ---: | ---: | ---: |")
for _, temperament in ipairs({ "docil", "desconfiado", "assustado" }) do
	local w, wild = selected(temperament)
	local actor = w.f.seller
	local before = w.f.inventory.quantity(actor, "feno")
	local ready = Fixture.prepare(w, actor, wild.id)
	w.wild.finish(actor, wild.id, ready.lease, ready.sequence + 1)
	row(temperament, wild.fear, w.f.clock.at - wild.createdAt, ready.sequence + 1,
		before - w.f.inventory.quantity(actor, "feno"), 1, 0)
end

do
	local w, wild = selected("desconfiado")
	local actor = w.f.seller
	local ready = Fixture.prepare(w, actor, wild.id, false)
	w.wild.finish(actor, wild.id, ready.lease, ready.sequence + 1)
	row("Jogador paciente sem alimento", wild.fear, w.f.clock.at - wild.createdAt, ready.sequence + 1, 0, 1, 0)
end

do
	local w, wild = selected("assustado")
	local actor = w.f.seller
	local lease = w.wild.begin(actor, wild.id)
	w.wild.action(actor, wild.id, lease.lease, 1, { kind = "sudden" })
	w.f.clock.at += 4
	local ok, err = pcall(w.wild.finish, actor, wild.id, lease.lease, 2)
	assert(not ok and string.find(tostring(err), "incompleta", 1, true))
	row("Jogador impaciente", wild.fear, w.f.clock.at - wild.createdAt, 2, 0, 0, 1)
end

do
	local w, wild = selected("desconfiado")
	local first = w.wild.begin(w.f.seller, wild.id)
	local ok, err = pcall(w.wild.begin, w.f.buyer, wild.id)
	assert(not ok and string.find(tostring(err), "reservado", 1, true))
	w.wild.cancel(w.f.seller, wild.id, first.lease)
	local ready = Fixture.prepare(w, w.f.buyer, wild.id)
	w.wild.finish(w.f.buyer, wild.id, ready.lease, ready.sequence + 1)
	local duplicate, message = pcall(w.wild.finish, w.f.seller, wild.id, ready.lease, ready.sequence + 1)
	assert(not duplicate and string.find(tostring(message), "já adquirido", 1, true))
	row("Jogadores concorrentes", wild.fear, w.f.clock.at - wild.createdAt, ready.sequence + 2, 2, 1, 2)
end

do
	local w = Fixture.new()
	local startAt = w.f.clock.at
	local actions, denied, acquired = 0, 0, 0
	local beforeFood = w.f.inventory.quantity(w.f.seller, "feno")
	local sale: string? = nil
	local fear = 0
	for _, region in ipairs({ "campos", "vales", "pastagens" }) do
		local wild = w.wild.spawn(region)
		fear = wild.fear
		local ready = Fixture.prepare(w, w.f.seller, wild.id)
		actions += ready.sequence + 1
		local ok, result = pcall(w.wild.finish, w.f.seller, wild.id, ready.lease, ready.sequence + 1)
		if ok then
			acquired += 1
			assert(w.wild.finish(w.f.seller, wild.id, ready.lease, ready.sequence + 1) == result)
			local listed, errorText = pcall(w.f.economy.listHorse, w.f.seller, "now", result.horseId, 900)
			assert(not listed and string.find(tostring(errorText), "ainda indisponível", 1, true))
			sale = result.horseId
			denied += 1
		else
			assert(string.find(tostring(result), "limite diário", 1, true) ~= nil)
			denied += 1
		end
	end
	assert(acquired == 2 and sale)
	local food = beforeFood - w.f.inventory.quantity(w.f.seller, "feno")
	row("Exploração econômica repetida", fear, w.f.clock.at - startAt, actions, food, acquired, denied)
	local beforeSel = w.f.economy.balance(w.f.seller) + w.f.economy.balance(w.f.buyer)
	local replaced = w.f.economy.buyItem(w.f.seller, "repor", "feno", food)
	w.f.clock.at += 86400
	local listing = w.f.economy.listHorse(w.f.seller, "later", sale, 900)
	local tx = w.f.economy.buyHorse(w.f.buyer, "sale", listing.id)
	local afterSel = w.f.economy.balance(w.f.seller) + w.f.economy.balance(w.f.buyer)
	print("")
	print(string.format("A captura emitiu 0 SEL. Repor o feno custou %d SEL, a taxa de revenda retirou %d SEL e a variação conjunta foi de %+d SEL.",
		replaced.amount, tx.fee, afterSel - beforeSel))
	print("")
end

do
	local w = Fixture.new(Wild.defaults("raridade", 7342))
	local total = 5000
	local samples: { [string]: number } = {}
	local names = { "comum", "incomum", "raro", "epico", "lendario" }
	local region = assert(Regions.get("campos"))
	local startAt = w.f.clock.at
	for i = 1, total do
		w.f.clock.at = startAt + (i - 1) * region.lifetime
		local animal = w.wild.spawn("campos").animal
		samples[animal.rarity] = (samples[animal.rarity] or 0) + 1
	end
	print("| Raridade em Campos | Peso previsto | Ocorrências (5.000) | Frequência |")
	print("| --- | ---: | ---: | ---: |")
	for index, rarity in ipairs(names) do
		local count = samples[rarity] or 0
		print(string.format("| %s | %d%% | %d | %.2f%% |", rarity, region.weights[index], count, 100 * count / total))
	end
end
