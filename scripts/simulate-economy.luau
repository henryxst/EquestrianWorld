--!strict

local Fixture = require("../tests/EconomyFixture")

local function fresh()
	local f = Fixture.new()
	f.economy.createWallet(f.seller)
	f.economy.createWallet(f.buyer)
	return f
end

local function row(name: string, f: typeof(fresh()), blocked: number, note: string)
	local first, second = f.economy.balance(f.seller), f.economy.balance(f.buyer)
	print(string.format("| %s | %d | %d | %+d | %d | %s |", name, first, second, (first + second) - 4000, blocked, note))
end

print("| Perfil | Carteira A | Carteira B | Variação conjunta | Bloqueios | Operações do cenário |")
print("| --- | ---: | ---: | ---: | ---: | --- |")

do
	local f = fresh()
	f.economy.credit(f.seller, "payment", "rural", "first_day", 150)
	f.economy.buyItem(f.seller, "feed", "feno", 10)
	f.economy.buyItem(f.seller, "gear", "cabresto_corda", 1)
	row("Iniciante", f, 0, "Receita rural de 150, dez fenos e um cabresto")
end

do
	local f = fresh()
	f.economy.debit(f.seller, "fee", "breeding", 180)
	f.economy.buyItem(f.seller, "feed", "feno", 10)
	local attempt = f.breeding.attempt(f.seller, f.sire, f.mare, 1)
	f.clock.at += 50
	local foal = f.breeding.birth(f.seller, assert(attempt.pregnancyId))
	local listing = f.economy.listHorse(f.seller, "foal", foal.id, 450)
	f.economy.buyHorse(f.buyer, "buy_foal", listing.id)
	row("Criador", f, 0, "Despesas de 300, venda do potro por 450 com taxa de 18")
end

do
	local f = fresh()
	f.economy.debit(f.seller, "facility", "training", 40)
	local session = f.training.start(f.seller, f.mare, "trabalho_chao", 1, 1)
	f.clock.at = session.dueAt
	local result = f.training.finish(f.seller, f.mare, session.id)
	assert(result.status == "completed")
	f.economy.credit(f.seller, "service", "training_service", "aurora_1", 120)
	f.economy.buyItem(f.seller, "feed", "aveia", 2)
	row("Treinador", f, 0, "Serviço simulado de 120 vinculado ao treino, custo e aveia de 76")
end

do
	local f = fresh()
	f.inventory.add(f.seller, "couro", 5)
	local offer = f.economy.offer(f.seller, "batch", f.buyer, "couro", 5, nil, 160)
	f.economy.acceptOffer(f.buyer, "take", offer.id, offer.version)
	row("Comerciante", f, 0, "Venda bilateral de couro por 160, taxa de 6")
end

do
	local f = fresh()
	f.economy.debit(f.seller, "costs", "upkeep", 1400)
	f.economy.buyItem(f.seller, "gear", "sela_marchador", 1)
	local ok, failure = pcall(f.economy.buyItem, f.seller, "too_much", "racao", 10)
	assert(not ok and string.find(tostring(failure), "saldo insuficiente", 1, true))
	row("Despesas excessivas", f, 1, "Desembolsou 1.820 e tentou gastar mais 250")
end

do
	local f = fresh()
	for i = 1, 10 do
		local receipt = f.economy.buyItem(f.seller, "buy_" .. i, "feno", 1)
		assert(f.economy.buyItem(f.seller, "buy_" .. i, "feno", 1) == receipt)
		f.economy.sellItem(f.seller, "sell_" .. i, "feno", 1)
	end
	for i = 1, 5 do
		local posted = f.economy.listHorse(f.seller, "out_" .. i, f.mare, 1000)
		f.economy.buyHorse(f.buyer, "asset_in_" .. i, posted.id)
		local returned = f.economy.listHorse(f.buyer, "back_" .. i, f.mare, 1000)
		f.economy.buyHorse(f.seller, "asset_out_" .. i, returned.id)
	end
	assert(f.inventory.quantity(f.seller, "feno") == 0 and f.registry.get(f.seller, f.mare))
	f.economy.reconcile()
	row("Revenda repetida", f, 0, "Dez ciclos no NPC com replay e cinco idas e voltas do mesmo cavalo")
end
