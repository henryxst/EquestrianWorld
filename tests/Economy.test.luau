--!strict

local Fixture = require("./EconomyFixture")
local Rules = require("../src/server/economy/MarketRules")
local Economy = require("../src/server/economy/Economy")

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

local function live(options: Economy.Config?, space: number?)
	local f = Fixture.new(options, space)
	for _, owner in ipairs({ f.seller, f.buyer, f.other }) do f.economy.createWallet(owner) end
	return f
end

test("saldo inicial é atribuído uma vez e isolado por carteira", function()
	local f = live()
	local m = f.economy
	assert(m.currency == "SEL" and m.balance(f.seller) == 2000 and m.balance(f.buyer) == 2000)
	reject("já criada", function() m.createWallet(f.seller) end)
	reject("inexistente", function() m.balance(7) end)
	assert(m.canAfford(f.seller, 2000) and not m.canAfford(f.seller, 2001))
	assert(#m.history(f.seller) == 0)
end)

test("crédito autoritativo deduplica por pedido e por evento de origem", function()
	local f = live()
	local m = f.economy
	local reward = m.credit(f.seller, "pay", "rural", "dia_1", 120)
	assert(m.credit(f.seller, "pay", "rural", "dia_1", 120) == reward)
	reject("já concedida", function() m.credit(f.seller, "pay_2", "rural", "dia_1", 120) end)
	reject("dados diferentes", function() m.credit(f.seller, "pay", "rural", "dia_1", 121) end)
	reject("fonte de receita", function() m.credit(f.seller, "abc", "cliente", "e", 1) end)
	assert(m.balance(f.seller) == 2120 and m.balance(f.buyer) == 2000)
end)

test("débitos e transferências rejeitam saldo insuficiente e autotransferência", function()
	local f = live()
	local m = f.economy
	local cost = m.debit(f.seller, "cost", "training", 300)
	assert(cost.amount == 300 and m.balance(f.seller) == 1700)
	assert(m.debit(f.seller, "cost", "training", 300) == cost)
	reject("saldo insuficiente", function() m.transfer(f.seller, "too", f.buyer, 1701) end)
	reject("consigo mesmo", function() m.transfer(f.seller, "wrong", f.seller, 100) end)
	m.transfer(f.seller, "move", f.buyer, 600)
	assert(m.balance(f.seller) == 1100 and m.balance(f.buyer) == 2600)
	assert(#m.history(f.seller) == 2 and #m.history(f.buyer) == 1 and #m.history(f.other) == 0)
end)

local capped: Economy.Config = {
	initialBalance = 95, balanceCap = 100, transactionCap = 100, horsePriceCap = 100,
	historyLimit = 2, feeBps = 400, offerTtl = 900,
}

test("validação rejeita números fracionários, não finitos, overflow e teto receptivo", function()
	local f = live(capped)
	local m = f.economy
	for _, amount in ipairs({ -1, 0, 1.5, math.huge, 0 / 0, 2 ^ 53 }) do
		reject("valor", function() m.debit(f.seller, "bad", "upkeep", amount) end)
	end
	reject("limite da carteira", function() m.transfer(f.seller, "large", f.buyer, 6) end)
	reject("saldo insuficiente", function() m.credit(f.seller, "cap", "rural", "day", 6) end)
	m.transfer(f.seller, "ok", f.buyer, 5)
	assert(m.balance(f.seller) == 90 and m.balance(f.buyer) == 100)
end)

test("compra alimento e equipamento com preços do servidor e sem entrega duplicada", function()
	local f = live()
	local m = f.economy
	local q = m.quote("feno")
	assert(q.buy == 12 and q.sell == 6 and q.available and Rules.price("ausente") == nil)
	local first = m.buyItem(f.buyer, "hay", "feno", 5)
	m.buyItem(f.buyer, "saddle", "sela_trilha", 1)
	assert(m.buyItem(f.buyer, "hay", "feno", 5) == first)
	assert(f.inventory.quantity(f.buyer, "feno") == 5 and f.inventory.quantity(f.buyer, "sela_trilha") == 1)
	assert(m.balance(f.buyer) == 1670 and f.inventory.marketRevision(f.buyer) == 2)
	reject("dados diferentes", function() m.buyItem(f.buyer, "hay", "feno", 6) end)
	reject("disponibilidade", function() m.buyItem(f.buyer, "mart", "martelo", 1) end)
	reject("limite de compra", function() m.buyItem(f.buyer, "too", "feno", 16) end)
end)

test("falha de inventário cheio ou entrega preserva saldo e pedido para nova tentativa", function()
	local f = live(nil, 1)
	local m = f.economy
	f.inventory.add(f.buyer, "madeira", 1)
	reject("capacidade", function() m.buyItem(f.buyer, "buy", "feno", 1) end)
	assert(m.balance(f.buyer) == 2000 and #m.history(f.buyer) == 0 and f.inventory.marketRevision(f.buyer) == 0)
	f.inventory.remove(f.buyer, "madeira", 1)
	f.clock.failStock = true
	reject("falha de entrega", function() m.buyItem(f.buyer, "buy", "feno", 1) end)
	assert(f.inventory.quantity(f.buyer, "feno") == 0 and m.balance(f.buyer) == 2000)
	f.clock.failStock = false
	m.buyItem(f.buyer, "buy", "feno", 1)
	assert(f.inventory.quantity(f.buyer, "feno") == 1 and m.balance(f.buyer) == 1988)
end)

test("venda aceita pilha ou instância, aplica conservação e impede revenda de item equipado", function()
	local f = live()
	local inv, m = f.inventory, f.economy
	inv.add(f.seller, "feno", 3)
	assert(m.sellItem(f.seller, "sell", "feno", 2).amount == 12)
	reject("estoque insuficiente", function() m.sellItem(f.seller, "more", "feno", 2) end)
	local saddle = inv.add(f.seller, "sela_trilha", 1)[1]
	inv.equipHorse(f.seller, f.mare, saddle)
	reject("equipado", function() m.sellItem(f.seller, "saddle", "sela_trilha", 1, saddle) end)
	reject("não comercializável", function() m.sellItem(f.seller, "helmet", "capacete_trilha", 1, "ghost") end)
	inv.unequipHorse(f.seller, f.mare, "saddle")
	assert(m.sellItem(f.seller, "saddle", "sela_trilha", 1, saddle).amount == 135)
	assert(m.balance(f.seller) == 2147 and inv.quantity(f.seller, "sela_trilha") == 0)
end)

test("durabilidade reduz preço de revenda e é carregada sem conversão do item", function()
	local f = live()
	local inv = f.inventory
	local id = inv.add(f.seller, "sela_trilha", 1)[1]
	local saved = f.save()
	local data: any = saved.inventories[f.seller]
	local instance = table.clone(data.individuals[1])
	instance.durability = 50
	data.individuals[1] = instance
	local dst = Fixture.new(nil, nil, saved, f.clock.at)
	assert(dst.economy.sellItem(dst.seller, "wear", "sela_trilha", 1, id).amount == 74)
	dst.inventory.add(dst.seller, "feno", 1)
	dst.economy.sellItem(dst.seller, "stack", "feno", 1)
	local again = Fixture.new(nil, nil, dst.save(), dst.clock.at)
	assert(again.economy.sellItem(again.seller, "wear", "sela_trilha", 1, id).amount == 74)
	assert(again.economy.balance(again.seller) == 2080)
end)

test("avaliação responde a saúde, estágio e treino sem usar o preço do anúncio", function()
	local f = live()
	local before = f.economy.estimateHorse(f.seller, f.mare)
	assert(before > 100)
	local listing = f.economy.listHorse(f.seller, "alpha", f.mare, 900)
	assert(listing.estimate == before and listing.price == 900 and before ~= 900)
	local original = assert(f.registry.get(f.seller, f.mare))
	f.registry.commitCareVitals(f.seller, f.mare, original.state, { health = 35, energy = 50, trust = 0 })
	assert(f.economy.estimateHorse(f.seller, f.mare) < before)
	local base: Rules.Valuation = {
		breedId = "mangalarga_marchador", coatId = "castanho", stage = "adult", health = 100,
		bodyCondition = 70, fitness = 40, trust = 0, experience = 0, level = 1, gait = 0, specialty = 0,
		potential = 50, knownAncestors = 0, temperamentId = "calmo", reproductive = true,
	}
	local healthy = Rules.estimate(base)
	base.level, base.specialty, base.gait, base.experience = 5, 25, 40, 1000
	assert(Rules.estimate(base) > healthy)
	base.stage = "newborn"
	assert(Rules.estimate(base) < healthy)
end)

test("anúncio exige propriedade, aceita cancelamento e bloqueia duplicação", function()
	local f = live()
	local m = f.economy
	reject("fora do plantel", function() m.listHorse(f.buyer, "bad", f.mare, 800) end)
	local listing = m.listHorse(f.seller, "offer", f.mare, 800)
	assert(m.listHorse(f.seller, "offer", f.mare, 800) == listing and #m.listings() == 1)
	reject("já anunciado", function() m.listHorse(f.seller, "again", f.mare, 800) end)
	reject("próprio", function() m.buyHorse(f.seller, "self", listing.id) end)
	reject("cancelamento", function() m.cancelListing(f.buyer, listing.id) end)
	assert(m.cancelListing(f.seller, listing.id).status == "cancelled" and #m.listings() == 0)
	reject("indisponível", function() m.buyHorse(f.buyer, "late", listing.id) end)
	assert(m.listHorse(f.seller, "fresh", f.mare, 1000).status == "open")
end)

test("pagamento e transferência rejeitados descartam saldos preparados e permitem repetir", function()
	local f = live()
	local m = f.economy
	local x = m.listHorse(f.seller, "high", f.mare, 2001)
	reject("saldo insuficiente", function() m.buyHorse(f.buyer, "purchase", x.id) end)
	m.credit(f.buyer, "job", "rural", "job1", 100)
	f.clock.failHorse = true
	reject("falha de transferência", function() m.buyHorse(f.buyer, "purchase", x.id) end)
	assert(m.balance(f.buyer) == 2100 and m.balance(f.seller) == 2000 and #m.listings() == 1)
	assert(f.registry.get(f.seller, f.mare) and not f.registry.get(f.buyer, f.mare))
	assert(f.breeding.getGenetics(f.seller, f.mare))
	f.clock.failHorse = false
	local tx = m.buyHorse(f.buyer, "purchase", x.id)
	assert(tx.amount == 2001 and tx.fee == 80 and m.balance(f.buyer) == 99 and m.balance(f.seller) == 3921)
end)

test("compra simultânea é recusada durante a confirmação e depois de vender", function()
	local f = live()
	local m = f.economy
	local x = m.listHorse(f.seller, "market", f.mare, 950)
	f.clock.onHorse = function()
		reject("em andamento", function() m.buyHorse(f.other, "race", x.id) end)
	end
	local tx = m.buyHorse(f.buyer, "buy", x.id)
	f.clock.onHorse = nil
	assert(m.buyHorse(f.buyer, "buy", x.id) == tx)
	reject("indisponível", function() m.buyHorse(f.other, "race", x.id) end)
	assert(m.balance(f.other) == 2000 and m.balance(f.buyer) == 1050 and #m.listings() == 0)
end)

test("venda preserva identidade, histórico, genética, saúde, XP e restaura os snapshots do comprador", function()
	local f = live()
	local s = f.training.start(f.seller, f.mare, "trabalho_chao", 1, 1)
	f.clock.at = s.dueAt
	f.training.finish(f.seller, f.mare, s.id)
	local before = assert(f.registry.get(f.seller, f.mare))
	local genes = assert(f.breeding.getGenetics(f.seller, f.mare)).genome
	local x = f.economy.listHorse(f.seller, "trained", f.mare, 1000)
	local tx = f.economy.buyHorse(f.buyer, "buy", x.id)
	local after = assert(f.registry.get(f.buyer, f.mare))
	assert(after.profile == before.profile and after.state == before.state and after.id == before.id and after.lastTrade == tx.id)
	assert(f.registry.get(f.seller, f.mare) == nil and f.registry.historical(f.seller, f.mare) == after)
	assert(assert(f.breeding.getGenetics(f.buyer, f.mare)).genome == genes)
	assert(f.care.get(f.buyer, f.mare).vitals.energy == 96)
	assert(f.training.projection(f.buyer, f.mare).progress.experience == 38)
	reject("outro proprietário", function() f.breeding.getGenetics(f.seller, f.mare) end)
	reject("outro proprietário", function() f.training.projection(f.seller, f.mare) end)
	local restored = Fixture.new(nil, nil, f.save(), f.clock.at)
	local profile = restored.training.projection(restored.buyer, restored.mare)
	assert(profile.progress.experience == 38 and profile.history[1].session.ownerUserId == f.seller)
	assert(assert(restored.breeding.getGenetics(restored.buyer, restored.mare)).genome.potential.speed == genes.potential.speed)
	assert(restored.economy.buyHorse(restored.buyer, "buy", x.id).id == tx.id)
end)

test("revalida equipamentos, treinamento e recuperação veterinária na venda", function()
	local f = live()
	local m = f.economy
	local x = m.listHorse(f.seller, "guard", f.mare, 500)
	local saddle = f.inventory.add(f.seller, "sela_trilha", 1)[1]
	f.inventory.equipHorse(f.seller, f.mare, saddle)
	reject("retire os equipamentos", function() m.buyHorse(f.buyer, "buy", x.id) end)
	f.inventory.unequipHorse(f.seller, f.mare, "saddle")
	local s = f.training.start(f.seller, f.mare, "caminhada", 1, 1)
	reject("sessão de treinamento", function() m.buyHorse(f.buyer, "buy", x.id) end)
	f.training.cancel(f.seller, f.mare, s.id)
	f.inventory.add(f.seller, "kit_veterinario", 1)
	f.care.act(f.seller, f.mare, { kind = "exposure", sequence = 1, conditionId = "ticks" }, "pasture")
	f.care.act(f.seller, f.mare, { kind = "treat", sequence = 2, conditionId = "ticks" })
	reject("em tratamento", function() m.buyHorse(f.buyer, "buy", x.id) end)
	assert(m.balance(f.buyer) == 2000 and #m.listings() == 1)
end)

test("prenhez e recuperação bloqueiam a venda, mas potro e linhagem podem ser transferidos", function()
	local f = live()
	local attempt = f.breeding.attempt(f.seller, f.sire, f.mare, 1)
	local id = assert(attempt.pregnancyId)
	reject("gestação ativa", function() f.economy.listHorse(f.seller, "preg", f.mare, 800) end)
	f.clock.at += 50
	local foal = f.breeding.birth(f.seller, id)
	reject("recuperação reprodutiva", function() f.economy.listHorse(f.seller, "rest", f.mare, 800) end)
	local listing = f.economy.listHorse(f.seller, "foal", foal.id, 450)
	f.economy.buyHorse(f.buyer, "baby", listing.id)
	assert(f.breeding.pedigree(f.buyer, foal.id).ancestors[f.mare] == 1)
	assert(assert(f.breeding.getGenetics(f.buyer, foal.id)).origin == "offspring")
	assert(f.breeding.getPregnancy(f.seller, id).foalId == foal.id)
	f.clock.at += 20
	local mare = f.economy.listHorse(f.seller, "adult", f.mare, 700)
	f.economy.buyHorse(f.buyer, "buy_mare", mare.id)
	assert(#f.breeding.history(f.buyer, f.mare) == 1)
	local restored = Fixture.new(nil, nil, f.save(), f.clock.at)
	assert(restored.breeding.getPregnancy(restored.buyer, id).foalId == foal.id)
	assert(assert(restored.breeding.getGenetics(restored.buyer, foal.id)).origin == "offspring")
	assert(restored.breeding.pedigree(restored.buyer, foal.id).ancestors[f.sire] == 1)
end)

test("oferta bilateral só aceita versão atual, transfere estoque e dinheiro uma vez", function()
	local f = live()
	local m = f.economy
	f.inventory.add(f.seller, "feno", 8)
	local o = m.offer(f.seller, "grain", f.buyer, "feno", 4, nil, 42)
	reject("somente o comprador", function() m.acceptOffer(f.seller, "self", o.id, 1) end)
	reject("não autorizado", function() m.acceptOffer(f.other, "third", o.id, 1) end)
	local revised = m.reviseOffer(f.seller, o.id, 1, "feno", 3, nil, 50)
	assert(revised.version == 2)
	reject("versão", function() m.acceptOffer(f.buyer, "accept", o.id, 1) end)
	local tx = m.acceptOffer(f.buyer, "accept", o.id, 2)
	assert(tx.fee == 2 and m.acceptOffer(f.buyer, "accept", o.id, 2) == tx)
	assert(m.balance(f.buyer) == 1950 and m.balance(f.seller) == 2048)
	assert(f.inventory.quantity(f.seller, "feno") == 5 and f.inventory.quantity(f.buyer, "feno") == 3)
	local restored = Fixture.new(nil, nil, f.save(), f.clock.at)
	assert(restored.economy.acceptOffer(restored.buyer, "accept", o.id, 2).id == tx.id)
end)

test("oferta expirada ou cancelada preserva carteiras e estoque", function()
	local f = live()
	f.inventory.add(f.seller, "maca", 5)
	local m = f.economy
	local o = m.offer(f.seller, "fruit", f.buyer, "maca", 1, nil, 10)
	f.clock.at = o.expiresAt
	local _, expired = m.getOffer(f.buyer, o.id)
	assert(expired)
	reject("estado", function() m.acceptOffer(f.buyer, "late", o.id, 1) end)
	assert(m.cancelOffer(f.buyer, o.id, 1).status == "cancelled")
	assert(m.balance(f.buyer) == 2000 and f.inventory.quantity(f.seller, "maca") == 5)
end)

test("capacidade e disponibilidade são revalidadas antes de publicar uma oferta", function()
	local f = live(nil, 1)
	local m = f.economy
	f.inventory.add(f.seller, "feno", 1)
	local o = m.offer(f.seller, "stack", f.buyer, "feno", 1, nil, 12)
	f.inventory.add(f.buyer, "madeira", 1)
	reject("capacidade", function() m.acceptOffer(f.buyer, "accept", o.id, 1) end)
	assert(f.inventory.quantity(f.seller, "feno") == 1 and m.balance(f.buyer) == 2000)
	f.inventory.remove(f.seller, "feno", 1)
	reject("estoque insuficiente", function() m.acceptOffer(f.buyer, "accept", o.id, 1) end)
	assert(m.balance(f.seller) == 2000)
end)

test("oferta individual preserva ID e durabilidade e deixa de pertencer ao vendedor", function()
	local f = live()
	local id = f.inventory.add(f.seller, "sela_trilha", 1)[1]
	local o = f.economy.offer(f.seller, "saddle", f.buyer, "sela_trilha", 1, id, 100)
	f.economy.acceptOffer(f.buyer, "accept", o.id, 1)
	assert(f.inventory.getIndividual(f.seller, id) == nil)
	assert(assert(f.inventory.getIndividual(f.buyer, id)).durability == 100)
end)

test("restauração conserva journal e limites de histórico, inclusive proteção antiga", function()
	local f = live(capped)
	f.economy.credit(f.seller, "credit", "rural", "day", 1)
	f.economy.debit(f.seller, "charge1", "training", 1)
	f.economy.debit(f.seller, "charge2", "training", 1)
	assert(#f.economy.history(f.seller) == 2)
	local dst = Fixture.new(capped, nil, f.save(), f.clock.at)
	assert(dst.economy.balance(dst.seller) == 94 and #dst.economy.history(dst.seller) == 2)
	assert(dst.economy.credit(dst.seller, "credit", "rural", "day", 1).amount == 1)
	reject("já concedida", function() dst.economy.credit(dst.seller, "new", "rural", "day", 1) end)
end)

test("reconcilia snapshots de estoque adiantado e acusa saldo ou journal corrompido", function()
	local f = live()
	local empty = f.economy.snapshot()
	f.economy.buyItem(f.buyer, "buy", "feno", 1)
	reject("estoque fora", function() f.buildEconomy().restore(empty) end)
	local function invalid(fragment: string, mutate: (any) -> ())
		local raw: any = f.economy.snapshot()
		mutate(raw)
		reject(fragment, function() f.buildEconomy().restore(raw) end)
	end
	invalid("saldo incompatível", function(s) s.wallets[tostring(f.buyer)] += 1 end)
	invalid("compra de estoque", function(s)
		local fake = table.clone(s.journal[1])
		fake.amount = 1
		s.journal[1] = fake
		s.wallets[tostring(f.buyer)] = 1999
	end)
	invalid("duplicado", function(s) s.journal[2] = s.journal[1] end)
	invalid("descontínuo", function(s) s.journal[2], s.journal[1] = s.journal[1], nil end)
	invalid("versão", function(s) s.currency = "REAL" end)
	f.economy.reconcile()
end)

test("restauração rejeita um registro de venda de cavalo adiantado", function()
	local f = live()
	local empty = f.economy.snapshot()
	local listing = f.economy.listHorse(f.seller, "trade", f.mare, 850)
	f.economy.buyHorse(f.buyer, "buy", listing.id)
	reject("cavalo fora da revisão", function() f.buildEconomy().restore(empty) end)
	f.economy.reconcile()
end)

test("recusa estoque adiantado na reconfirmação, mesmo sem restaurar o journal", function()
	local f = live()
	f.inventory.exchange(nil, f.buyer, "feno", 1, nil, nil, 0)
	reject("revisão de estoque", function() f.economy.buyItem(f.buyer, "buy", "feno", 1) end)
	assert(f.economy.balance(f.buyer) == 2000 and f.inventory.quantity(f.buyer, "feno") == 1)
end)

test("restaura mercado aberto e histórico encadeado de um cavalo revendido", function()
	local f = live()
	local first = f.economy.listHorse(f.seller, "first", f.mare, 1000)
	f.economy.buyHorse(f.buyer, "in", first.id)
	local back = f.economy.listHorse(f.buyer, "back", f.mare, 1000)
	f.economy.buyHorse(f.seller, "out", back.id)
	local open = f.economy.listHorse(f.seller, "open", f.mare, 1050)
	local dst = Fixture.new(nil, nil, f.save(), f.clock.at)
	assert(#dst.economy.listings() == 1 and dst.economy.listings()[1].id == open.id)
	assert(dst.economy.balance(dst.seller) == 1960 and dst.economy.balance(dst.buyer) == 1960)
	local genes = assert(dst.breeding.getGenetics(dst.seller, dst.mare)).genome
	dst.economy.buyHorse(dst.other, "buyagain", open.id)
	assert(assert(dst.breeding.getGenetics(dst.other, dst.mare)).genome == genes)
	dst.economy.reconcile()
end)

test("relógio regressivo recusa alterações novas e mantém saldo", function()
	local f = live()
	f.economy.debit(f.seller, "first", "upkeep", 1)
	f.clock.at -= 1
	reject("regressivo", function() f.economy.debit(f.seller, "next", "upkeep", 1) end)
	assert(f.economy.balance(f.seller) == 1999)
end)

print(string.format("%d aprovados, %d reprovados", passed, failed))
assert(failed == 0, "a suíte contém falhas")
