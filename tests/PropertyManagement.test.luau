--!strict

local Fixture = require("./PropertyFixture")
local Catalog = require("../src/server/properties/PropertyCatalog")
local Properties = require("../src/server/properties/PropertyManagement")
local Capacity = require("../src/server/properties/PlantelCapacity")
local Inventory = require("../src/server/inventory/Inventory")

local passed = 0
local function test(name: string, run: () -> ())
	local ok, problem = pcall(run)
	assert(ok, name .. "\n" .. tostring(problem))
	passed += 1
	print("OK " .. name)
end

local function reject(fragment: string, run: () -> ())
	local ok, problem = pcall(run)
	assert(not ok and string.find(tostring(problem), fragment, 1, true), tostring(problem))
end

local function live()
	local t = Fixture.new()
	t.grant(t.f.seller)
	return t, t.f.seller
end

local function addHorse(t: typeof(Fixture.new()), owner: number, exemplar: string): string
	return t.f.registry.create(owner, assert(t.f.registry.get(owner, exemplar)).profile).id
end

local function phase(t: typeof(Fixture.new()), owner: number): string
	t.property.buy(owner, "mater", "build", "maternidade")
	t.property.allocate(owner, t.f.mare, "f_mater")
	t.property.allocate(owner, t.f.sire, "initial_baia")
	return assert(t.property.attemptBreeding(owner, t.f.sire, t.f.mare, 1))
end

test("concessão única e painel usam o plantel oficial", function()
	local t, owner = live()
	local p = t.property.dashboard(owner, owner)
	assert(p.id == "haras_42" and p.level == 1 and p.kind == "sitio" and p.region == "campos")
	assert(p.area.land == 24 and p.area.used == 16 and p.area.storage == 8 and #p.facilities == 6)
	assert(p.capacity.occupied == 2 and p.capacity.total == 4 and p.capacity.available == 2)
	assert(p.finance.balance == 2000 and p.estimatedAssets > p.finance.balance and p.unassigned == 2)
	reject("já concedida", function() t.grant(owner) end)
	reject("região", function() t.property.grant(t.f.other, "Outra", "fazenda", "invalida") end)
end)

test("concessão configurável cobra exatamente uma vez", function()
	local config = Properties.defaults()
	config.initialCost = 120
	config.initialArea = 26
	local t = Fixture.new(config)
	local owner = t.f.seller
	t.fault.mode = "before"
	reject("falha de pagamento", function() t.grant(owner) end)
	t.fault.mode = "after"
	t.grant(owner)
	assert(t.f.economy.balance(owner) == 1880 and t.property.dashboard(owner, owner).area.land == 26)
	local restored = Fixture.new(config, t.save())
	reject("já concedida", function() restored.grant(owner) end)
end)

test("seis categorias e dezesseis instalações consultáveis", function()
	local t, owner = live()
	local count = 0
	for kind in pairs(Catalog.propertyTypes) do
		t.property.configure(owner, "Haras Aurora", kind)
		assert(t.property.visit(owner, owner).kind == kind)
		count += 1
	end
	assert(count == 6 and #Catalog.facilities == 16 and #t.property.dashboard(owner, owner).construction == 16)
	reject("tipo de propriedade", function() t.property.configure(owner, "Vazio", "invalido") end)
end)

test("construção, orientação, melhoria e repetição usam débitos únicos", function()
	local t, owner = live()
	local first = t.property.buy(owner, "nova", "build", "baia", 3)
	assert(first.cost == 240 and t.property.buy(owner, "nova", "build", "baia", 3) == first)
	reject("reutilizado", function() t.property.buy(owner, "nova", "build", "baia", 2) end)
	assert(t.property.buy(owner, "mais", "upgrade", "f_nova").cost == 240)
	assert(t.property.buy(owner, "mais2", "upgrade", "f_nova").cost == 480)
	reject("nível máximo", function() t.property.buy(owner, "mais3", "upgrade", "f_nova") end)
	local p = t.property.dashboard(owner, owner)
	local placed = assert(p.facilities[7])
	assert(p.capacity.total == 10 and placed.level == 3 and placed.visual.orientation == 3)
	assert(placed.visual.offset == 16 and placed.visual.area == 6 and #placed.visual.points == 3)
	assert(t.f.economy.balance(owner) == 1040 and #p.history == 3)
end)

test("requisitos, falta de área e falha anterior ao débito não alteram nada", function()
	local t, owner = live()
	reject("requisito", function() t.property.buy(owner, "marcha", "build", "pista_marcha") end)
	t.property.buy(owner, "redondel", "build", "redondel")
	reject("área lógica", function() t.property.buy(owner, "marcha", "build", "pista_marcha") end)
	t.fault.mode = "before"
	reject("falha de pagamento", function() t.property.buy(owner, "expandir", "expand") end)
	assert(t.f.economy.balance(owner) == 1790 and t.property.dashboard(owner, owner).area.land == 24)
	t.fault.mode = ""
	assert(t.property.buy(owner, "expandir", "expand").cost == 420)
	t.property.buy(owner, "marcha", "build", "pista_marcha")
	assert(t.property.dashboard(owner, owner).area.land == 36)
end)

test("falha após débito é reconciliada e repetição é idempotente", function()
	local t, owner = live()
	t.fault.mode = "after"
	local row = t.property.buy(owner, "cerca", "build", "cerca")
	local restored = Fixture.new(nil, t.save())
	assert(restored.property.buy(owner, "cerca", "build", "cerca").cost == row.cost)
	assert(restored.f.economy.balance(owner) == 1945 and #restored.property.dashboard(owner, owner).facilities == 7)
end)

test("reentrada simultânea não duplica edição nem pagamento", function()
	local t, owner = live()
	t.fault.duringPay = function()
		reject("em andamento", function() t.property.buy(owner, "cerca", "build", "cerca") end)
		reject("em andamento", function() t.property.allocate(owner, t.f.mare, "initial_baia") end)
	end
	t.property.buy(owner, "cerca", "build", "cerca")
	assert(t.f.economy.balance(owner) == 1945 and #t.property.dashboard(owner, owner).history == 1)
end)

test("manutenção restaura conservação e falha sem saldo evita dívida", function()
	local t, owner = live()
	local cfg = Properties.defaults()
	reject("em dia", function() t.property.buy(owner, "manter", "maintain") end)
	t.f.clock.at += cfg.maintenanceInterval
	local p = t.property.dashboard(owner, owner)
	assert(p.maintenanceDue and p.facilities[1].condition == 95)
	t.f.economy.debit(owner, "outro_gasto", "training", 1980)
	reject("saldo", function() t.property.buy(owner, "manter", "maintain") end)
	assert(t.property.dashboard(owner, owner).maintenanceDue and t.f.economy.balance(owner) == 20)
	t.f.economy.credit(owner, "repor", "rural", "servico", 100)
	assert(t.property.buy(owner, "manter", "maintain").cost == 48)
	assert(not t.property.dashboard(owner, owner).maintenanceDue)
end)

test("papéis são privados e mutações exigem o proprietário", function()
	local t, owner = live()
	local guest = t.f.buyer
	t.grant(guest)
	assert(t.property.visit(guest, owner).role == "visitor")
	t.property.setRole(owner, guest, "administrator")
	assert(t.property.visit(guest, owner).role == "administrator")
	reject("exclusiva", function() t.property.dashboard(guest, owner) end)
	reject("exclusiva", function() t.property.snapshot(guest, owner) end)
	reject("outro proprietário", function() t.property.allocate(guest, t.f.mare, "initial_baia") end)
	reject("fixo", function() t.property.setRole(owner, owner, "visitor") end)
	t.property.setRole(owner, guest, "collaborator")
	assert(t.property.visit(guest, owner).role == "collaborator")
	t.property.setRole(owner, guest, nil)
	assert(t.property.visit(guest, owner).role == "visitor")
end)

test("alocação exclusiva, lotação, realocação e remoção", function()
	local t, owner = live()
	local extra = addHorse(t, owner, t.f.mare)
	t.property.allocate(owner, t.f.mare, "initial_baia")
	t.property.allocate(owner, t.f.sire, "initial_baia")
	reject("lotada", function() t.property.allocate(owner, extra, "initial_baia") end)
	reject("incompatível", function() t.property.allocate(owner, t.f.mare, "initial_deposito") end)
	t.property.allocate(owner, t.f.sire, "initial_piquete")
	t.property.allocate(owner, extra, "initial_baia")
	t.property.allocate(owner, t.f.mare, nil)
	local p = t.property.dashboard(owner, owner)
	assert(p.facilities[2].occupied == 1 and p.facilities[3].occupied == 1 and p.unassigned == 1)
end)

test("depósito move pilhas e indivíduos com identidade e recibos", function()
	local t, owner = live()
	local equipment = t.world.tools[owner]
	local before = assert(t.f.inventory.getIndividual(owner, equipment))
	t.property.moveStorage(owner, "food", "deposit", "feno", 6)
	t.property.moveStorage(owner, "food", "deposit", "feno", 6)
	reject("reutilizado", function() t.property.moveStorage(owner, "food", "deposit", "feno", 7) end)
	t.property.moveStorage(owner, "gear", "deposit", "cabresto_corda", 1, equipment)
	assert(t.f.inventory.getIndividual(owner, equipment) == nil)
	local restored = Fixture.new(nil, t.save())
	assert(restored.property.dashboard(owner, owner).stock.feno == 6)
	restored.property.moveStorage(owner, "gear", "deposit", "cabresto_corda", 1, equipment)
	restored.property.moveStorage(owner, "return", "withdraw", "cabresto_corda", 1, equipment)
	local after = assert(restored.f.inventory.getIndividual(owner, equipment))
	assert(before.id == after.id and before.durability == after.durability)
end)

test("estoque cheio, item inexistente e retirada sem saldo preservam itens", function()
	local t, owner = live()
	t.f.inventory.add(owner, "cabresto_corda", 5)
	t.f.inventory.add(owner, "manta_algodao", 2)
	for i, item in ipairs(t.f.inventory.list(owner).individuals) do
		if i <= 8 then t.property.moveStorage(owner, "x" .. i, "deposit", item.itemId, 1, item.id) end
	end
	reject("capacidade", function() t.property.moveStorage(owner, "a", "deposit", "feno", 1) end)
	reject("quantidade", function() t.property.moveStorage(owner, "b", "withdraw", "feno", 1) end)
	assert(t.property.dashboard(owner, owner).storageUsed == 8 and t.f.inventory.has(owner, "feno", 12))
	t.property.buy(owner, "estoque", "upgrade", "initial_deposito")
	t.property.moveStorage(owner, "a", "deposit", "feno", 1)
	assert(t.property.dashboard(owner, owner).storageUsed == 9)
end)

test("alimento e água usam inventário do haras e regras de cuidado", function()
	local t, owner = live()
	t.f.inventory.add(owner, "porcao_agua", 2)
	t.property.moveStorage(owner, "feno", "deposit", "feno", 3)
	t.property.moveStorage(owner, "agua", "deposit", "porcao_agua", 2)
	t.property.allocate(owner, t.f.mare, "initial_baia")
	t.f.clock.at += 600
	local before = t.f.care.advance(owner, t.f.mare, "shelter").state
	t.property.feed(owner, t.f.mare, 1, "feno", 1)
	t.property.feed(owner, t.f.mare, 2, "porcao_agua", 1)
	local after = t.f.care.get(owner, t.f.mare).state
	assert(after.needs.satiety > before.needs.satiety and after.needs.hydration > before.needs.hydration)
	assert(t.f.inventory.storedQuantity(owner, "feno") == 2)
	assert(t.f.inventory.storedQuantity(owner, "porcao_agua") == 1)
	reject("repetid", function() t.property.feed(owner, t.f.mare, 2, "feno", 1) end)
	assert(t.f.inventory.storedQuantity(owner, "feno") == 2)
end)

test("pasto é consumido, renova no limite e permite descanso", function()
	local t, owner = live()
	t.property.allocate(owner, t.f.mare, "initial_piquete")
	t.f.clock.at += 600
	t.property.graze(owner, t.f.mare, 1, 1)
	assert(t.property.dashboard(owner, owner).facilities[3].grass == 3)
	t.property.rest(owner, t.f.mare, 2)
	t.f.clock.at += 3000
	assert(t.property.dashboard(owner, owner).facilities[3].grass == 4)
	t.property.allocate(owner, t.f.mare, "initial_baia")
	reject("sem pasto", function() t.property.graze(owner, t.f.mare, 3, 1) end)
end)

test("área veterinária encaminha avaliação e cuidado ao serviço existente", function()
	local t, owner = live()
	t.property.allocate(owner, t.f.mare, "initial_baia")
	reject("veterinária", function() t.property.veterinary(owner, t.f.mare, { kind = "groom", sequence = 1 }) end)
	t.property.buy(owner, "vet", "build", "veterinaria")
	t.property.allocate(owner, t.f.mare, "f_vet")
	reject("incompatível", function() t.property.veterinary(owner, t.f.mare, { kind = "activity", sequence = 1 }) end)
	t.property.rest(owner, t.f.mare, 1)
	assert(t.f.care.snapshot(owner, t.f.mare).state.actionSequence == 1)
end)

test("redondel valida modalidade e delega limites de treino", function()
	local t, owner = live()
	t.property.buy(owner, "red", "build", "redondel")
	t.property.allocate(owner, t.f.mare, "f_red")
	reject("incompatível", function() t.property.startTraining(owner, t.f.mare, "marcha_picada", 1, 1) end)
	assert(#t.property.startTraining(owner, t.f.mare, "trabalho_chao", 1, 1) > 0)
	reject("já ativa", function() t.property.startTraining(owner, t.f.mare, "trabalho_chao", 1, 2) end)
	assert(t.property.dashboard(owner, owner).inTraining == 1)
end)

test("reprodução reserva lugar, restaura e registra potro com pedigree", function()
	local t, owner = live()
	reject("alocação", function() t.property.attemptBreeding(owner, t.f.sire, t.f.mare, 1) end)
	local pregnancy = phase(t, owner)
	assert(t.property.dashboard(owner, owner).capacity.reserved == 1)
	local restored = Fixture.new(nil, t.save())
	restored.f.clock.at += 50
	local child = restored.property.registerBirth(owner, pregnancy)
	assert(restored.property.registerBirth(owner, pregnancy) == child)
	local p = restored.property.dashboard(owner, owner)
	assert(p.capacity.reserved == 0 and p.capacity.occupied == 3 and p.young == 1 and p.allocations[child] == nil)
	assert(restored.f.breeding.getGenetics(owner, child) ~= nil)
end)

test("prenhez anterior à concessão termina em excedente sem excluir animais", function()
	local t = Fixture.new()
	local owner, f = t.f.seller, t.f
	local pregnancy = assert(f.breeding.attempt(owner, f.sire, f.mare, 1).pregnancyId)
	for _ = 1, 3 do addHorse(t, owner, f.mare) end
	t.grant(owner)
	local before = t.property.dashboard(owner, owner).capacity
	assert(before.occupied == 5 and before.overflow == 1 and before.reserved == 1 and before.available == 0)
	reject("sem capacidade", function() addHorse(t, owner, f.mare) end)
	f.clock.at += 50
	local child = t.property.registerBirth(owner, pregnancy)
	assert(f.registry.get(owner, child) ~= nil)
	local after = t.property.dashboard(owner, owner).capacity
	assert(after.occupied == 6 and after.overflow == 2 and after.available == 0 and after.reserved == 0)
end)

test("compra respeita capacidade e venda libera associação da origem", function()
	local t, owner = live()
	local f, p = t.f, t.property
	t.grant(f.buyer)
	for _ = 1, 3 do addHorse(t, f.buyer, "brisa") end
	p.allocate(owner, f.mare, "initial_baia")
	local listing = f.economy.listHorse(owner, "lote", f.mare, 500)
	reject("sem capacidade", function() f.economy.buyHorse(f.buyer, "compra", listing.id) end)
	assert(f.economy.balance(f.buyer) == 2000 and f.registry.get(owner, f.mare))
	p.buy(f.buyer, "mais", "build", "baia")
	f.economy.buyHorse(f.buyer, "compra", listing.id)
	assert(p.dashboard(owner, owner).allocations[f.mare] == nil)
	assert(p.dashboard(f.buyer, f.buyer).capacity.occupied == 5)
	p.allocate(f.buyer, f.mare, "initial_baia")
end)

test("captura usa as mesmas vagas do plantel antes e depois de expandir", function()
	local t, owner = live()
	addHorse(t, owner, t.f.mare)
	addHorse(t, owner, t.f.mare)
	local wild = t.world.wild
	local encounter = wild.spawn("campos").id
	local ready = Fixture.prepareCapture(t.world, owner, encounter)
	reject("sem capacidade", function() wild.finish(owner, encounter, ready.lease, ready.sequence + 1) end)
	t.property.buy(owner, "mais", "build", "baia")
	assert(#wild.finish(owner, encounter, ready.lease, ready.sequence + 1).horseId > 0)
	assert(t.property.dashboard(owner, owner).capacity.occupied == 5)
end)

test("falha no registro de captura mantém reserva e restauração a consome", function()
	local t, owner = live()
	local id = t.world.wild.spawn("campos").id
	local ready = Fixture.prepareCapture(t.world, owner, id)
	t.world.input.fail = "before"
	reject("antes do registro", function() t.world.wild.finish(owner, id, ready.lease, ready.sequence + 1) end)
	assert(t.property.dashboard(owner, owner).capacity.reserved == 1)
	local restored = Fixture.new(nil, t.save())
	assert(restored.property.dashboard(owner, owner).capacity.reserved == 1)
	restored.world.wild.finish(owner, id, ready.lease, ready.sequence + 1)
	assert(restored.property.dashboard(owner, owner).capacity.reserved == 0)
end)

test("instantâneo preserva histórico e papéis e remove associações ou reservas já encerradas", function()
	local t, owner = live()
	t.property.setRole(owner, t.f.buyer, "collaborator")
	t.property.buy(owner, "cerca", "build", "cerca")
	t.property.allocate(owner, t.f.mare, "initial_piquete")
	local saved = t.property.snapshot(owner, owner)
	local listing = t.f.economy.listHorse(owner, "levar", t.f.mare, 700)
	t.f.economy.buyHorse(t.f.buyer, "comprar", listing.id)
	local trade = assert(assert(t.f.registry.get(t.f.buyer, t.f.mare)).lastTrade)
	local buyer = t.grant(t.f.buyer)
	assert(buyer == "haras_77")
	local complete = t.save()
	complete.properties[owner] = saved
	local restored = Fixture.new(nil, complete)
	assert(restored.property.visit(t.f.buyer, owner).role == "collaborator")
	assert(restored.property.dashboard(owner, owner).allocations[t.f.mare] == nil)
	local foreign = restored.property.snapshot(t.f.buyer, t.f.buyer)
	table.insert(foreign.capacityReservations, { kind = "purchase", reference = trade })
	local another = restored.newProperty()
	another.restore(t.f.buyer, foreign)
	assert(another.dashboard(t.f.buyer, t.f.buyer).capacity.reserved == 0)
end)

test("restauração rejeita versões, custos falsos e duplicidade de reservas", function()
	local t, owner = live()
	t.property.buy(owner, "cerca", "build", "cerca")
	local data = t.property.snapshot(owner, owner)
	local another = t.newProperty()
	local wrong = table.clone(data)
	wrong.schemaVersion = 100
	reject("identidade", function() another.restore(owner, wrong) end)
	local forged = table.clone(data)
	table.clear(forged.changes)
	reject("journal financeiro", function() another.restore(owner, forged) end)
	local valid = t.property.snapshot(owner, owner)
	table.insert(valid.capacityReservations, { kind = "birth", reference = "fake" })
	table.insert(valid.capacityReservations, { kind = "birth", reference = "fake" })
	reject("reserva duplicada", function() another.restore(owner, valid) end)
	assert(#t.capacity.reservations(owner) == 0)
end)

test("reserva protege contra terceiros e valida a capacidade", function()
	local capacity = Capacity.new(2)
	capacity.reserve(1, 1, "birth", "a")
	assert(not capacity.available(1, 1) and capacity.available(1, 1, "birth", "a"))
	assert(capacity.available(2, 1))
	reject("sem capacidade", function() capacity.reserve(1, 1, "purchase", "b") end)
	reject("inválido", function() capacity.setLimit(1, -1) end)
	capacity.setLimit(1, 2)
	assert(capacity.totals(1, 1).reserved == 1)
	capacity.release(1, "birth", "a")
	assert(capacity.totals(1, 1).available == 1)
end)

test("venda e recompra não recuperam a alocação antiga", function()
	local t, owner = live()
	local f = t.f
	t.grant(f.buyer)
	t.property.allocate(owner, f.mare, "initial_baia")
	local out = f.economy.listHorse(owner, "ida", f.mare, 650)
	f.economy.buyHorse(f.buyer, "compra", out.id)
	local back = f.economy.listHorse(f.buyer, "volta", f.mare, 650)
	f.economy.buyHorse(owner, "recompra", back.id)
	assert(t.property.dashboard(owner, owner).allocations[f.mare] == nil)
	reject("sem alocação", function() t.property.rest(owner, f.mare, 1) end)
	t.property.allocate(owner, f.mare, "initial_baia")
	local restored = Fixture.new(nil, t.save())
	assert(restored.property.dashboard(owner, owner).allocations[f.mare] == "initial_baia")
end)

test("reserva obsoleta de captura não volta após cancelamento", function()
	local t, owner = live()
	local encounter = t.world.wild.spawn("campos").id
	local ready = Fixture.prepareCapture(t.world, owner, encounter)
	t.world.input.fail = "before"
	reject("antes do registro", function() t.world.wild.finish(owner, encounter, ready.lease, ready.sequence + 1) end)
	local older = t.property.snapshot(owner, owner)
	t.world.wild.cancel(owner, encounter, ready.lease)
	assert(t.property.dashboard(owner, owner).capacity.reserved == 0)
	local saved = t.save()
	saved.properties[owner] = older
	local restored = Fixture.new(nil, saved)
	assert(restored.property.dashboard(owner, owner).capacity.reserved == 0)
end)

test("instantâneo composto restaura após cópia de valores serializáveis", function()
	local function wire(value: unknown): unknown
		local kind = type(value)
		if kind == "table" then
			local object = value :: { [unknown]: unknown }
			assert(getmetatable(object) == nil)
			local copy: { [string | number]: unknown } = {}
			for key, member in pairs(object) do
				assert(type(key) == "number" or type(key) == "string")
				copy[key] = wire(member)
			end
			return copy
		end
		assert(kind == "number" or kind == "string" or kind == "boolean" or kind == "nil")
		return value
	end

	local t, owner = live()
	t.property.allocate(owner, t.f.mare, "initial_baia")
	t.property.moveStorage(owner, "depositar", "deposit", "feno", 2)
	t.property.buy(owner, "cerca", "build", "cerca")
	local clone = wire(t.save()) :: typeof(t.save())
	local restored = Fixture.new(nil, clone)
	local panel = restored.property.dashboard(owner, owner)
	assert(panel.allocations[t.f.mare] == "initial_baia" and panel.stock.feno == 2)
	assert(panel.finance.balance == 1945 and panel.improvementsWorth == 55 and #panel.history == 1)
end)

test("inventário rejeita a mesma instância na bolsa e no armazém", function()
	local t, owner = live()
	local equipment = t.world.tools[owner]
	local item = assert(t.f.inventory.getIndividual(owner, equipment))
	t.property.moveStorage(owner, "guardar", "deposit", item.itemId, 1, equipment)
	local saved = t.save()
	local inventory = assert(saved.world.game.inventories[owner]) :: Inventory.Snapshot
	table.insert(inventory.individuals, item)
	reject("duplicad", function() Fixture.new(nil, saved) end)
	assert(t.f.inventory.getIndividual(owner, equipment) == nil)
	assert(t.property.dashboard(owner, owner).stock[item.itemId] == 1)
end)

print(string.format("%d testes de Haras, Fazendas e Propriedades aprovados", passed))
