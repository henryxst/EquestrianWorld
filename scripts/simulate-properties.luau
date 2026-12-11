--!strict

local Fixture = require("../tests/PropertyFixture")
local Properties = require("../src/server/properties/PropertyManagement")

type Scenario = typeof(Fixture.new())

local function breed(t: Scenario, owner: number, facility: string): string
	t.property.allocate(owner, t.f.mare, facility)
	t.property.allocate(owner, t.f.sire, "initial_baia")
	return assert(t.property.attemptBreeding(owner, t.f.sire, t.f.mare, 1))
end

local function run(name: string, configure: (Scenario, number) -> string)
	local t = Fixture.new()
	local owner = t.f.seller
	t.grant(owner)
	local result = configure(t, owner)
	local p = t.property.dashboard(owner, owner)
	print(string.format("| %s | %d/%d | %d/%d | %d | %d/%d | %d | %d | %s |",
		name, p.area.used, p.area.land, p.capacity.occupied, p.capacity.total, p.capacity.reserved,
		p.storageUsed, p.area.storage, p.finance.expenses, p.finance.balance, result))
end

print("| Perfil | Área usada/total | Plantel/limite | Reservas | Slots de estoque usados/total | Despesas (SEL) | Saldo (SEL) | Resultado |")
print("| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |")

run("Iniciante", function(t, owner)
	t.property.allocate(owner, t.f.mare, "initial_baia")
	t.property.moveStorage(owner, "feno", "deposit", "feno", 3)
	t.f.clock.at += 600
	t.property.feed(owner, t.f.mare, 1, "feno", 1)
	return "1 porção servida"
end)

run("Pequeno criador", function(t, owner)
	t.property.configure(owner, "Sítio Aurora", "fazenda")
	t.property.buy(owner, "mater", "build", "maternidade")
	breed(t, owner, "f_mater")
	return "1 gestação reservada"
end)

run("Haras reprodutivo", function(t, owner)
	t.property.configure(owner, "Haras Aurora", "centro_reproducao")
	t.property.buy(owner, "ampliar", "expand")
	t.property.buy(owner, "mater", "build", "maternidade")
	t.property.buy(owner, "repro", "build", "reproducao")
	local pregnancy = breed(t, owner, "f_repro")
	t.f.clock.at += 50
	t.property.registerBirth(owner, pregnancy)
	return "1 potro registrado"
end)

run("Centro de treinamento", function(t, owner)
	t.property.configure(owner, "Centro de marcha", "centro_treinamento")
	t.property.buy(owner, "ampliar", "expand")
	t.property.buy(owner, "red", "build", "redondel")
	t.property.buy(owner, "marcha", "build", "pista_marcha")
	t.property.allocate(owner, t.f.mare, "f_marcha")
	t.property.startTraining(owner, t.f.mare, "marcha_picada", 1, 1)
	return "1 sessão de marcha"
end)

run("Propriedade em expansão", function(t, owner)
	t.property.buy(owner, "ampliar", "expand")
	t.property.buy(owner, "pastagem", "build", "pastagem")
	t.property.buy(owner, "estoque", "upgrade", "initial_deposito")
	t.property.buy(owner, "ampliar_2", "expand")
	return "nível 3 com 16 slots de estoque"
end)

run("Despesas excessivas", function(t, owner)
	t.property.buy(owner, "ampliar", "expand")
	t.property.buy(owner, "ampliar_2", "expand")
	t.property.buy(owner, "mater", "build", "maternidade")
	t.property.buy(owner, "repro", "build", "reproducao")
	local ok, problem = pcall(function() t.property.buy(owner, "ampliar_3", "expand") end)
	assert(not ok and string.find(tostring(problem), "saldo", 1, true))
	t.f.clock.at += Properties.defaults().maintenanceInterval
	t.f.economy.credit(owner, "trabalho", "rural", "servico", 100)
	t.property.buy(owner, "manter", "maintain")
	return "1 expansão recusada, manutenção paga após receita de 100"
end)
