--!strict

local Career = require("../src/server/career/Career")
local Auction = require("../src/server/career/AuctionRound")
local Properties = require("../tests/PropertyFixture")
local Sports = require("../tests/CompetitionFixture")
local Economy = require("../tests/EconomyFixture")
local Wild = require("../tests/WildFixture")
local Travel = require("../src/shared/universe/TravelState")
local Worlds = require("../src/shared/universe/WorldCatalog")

do
	local w = Properties.new()
	local f = w.f
	w.grant(f.seller)
	w.property.buy(f.seller, "mater", "build", "maternidade")
	w.property.allocate(f.seller, f.mare, "f_mater")
	w.property.allocate(f.seller, f.sire, "initial_baia")
	local id = assert(w.property.attemptBreeding(f.seller, f.sire, f.mare, 1))
	local checkpoint = Properties.new(nil, w.save())
	checkpoint.f.clock.at += 50
	local birth = checkpoint.property.registerBirth(f.seller, id)
	local career = Career.new()
	assert(career.record(f.seller, "breeder", birth))
	assert(checkpoint.property.registerBirth(f.seller, id) == birth)
	assert(not career.record(f.seller, "breeder", birth))
	assert(checkpoint.property.dashboard(f.seller, f.seller).capacity.reserved == 0)
	print("A | Nascimento idempotente após restauração e um marco de criador")
end

do
	local f = Sports.new()
	local draft = f.draft("mostra", "morfologia")
	draft.fee, draft.payoutPercent = 0, 0
	local d = f.api.create(f.admin, draft)
	f.participants(d.id)
	local standings = f.finish(d)
	local career = Career.new()
	for _, entry in ipairs(standings) do
		assert(entry.place and entry.award == 0)
		career.record(entry.owner, "competitor", d.id)
	end
	assert(career.read(f.f.seller).competitor == 1 and #f.api.historyHorse(f.f.mare) == 1)
	print("B | Dois competidores classificados em lógica pura; zero SEL de premiação")
end

do
	local f = Economy.new()
	f.economy.createWallet(f.seller)
	f.economy.createWallet(f.buyer)
	local before = f.economy.balance(f.buyer)
	local listing = f.economy.listHorse(f.seller, "aurora", f.mare, 600)
	local receipt = f.economy.buyHorse(f.buyer, "comprar", listing.id)
	assert(f.economy.buyHorse(f.buyer, "comprar", listing.id) == receipt)
	local restored = Economy.new(nil, nil, f.save())
	assert(restored.registry.get(f.buyer, f.mare) and not restored.registry.get(f.seller, f.mare))
	assert(restored.economy.balance(f.buyer) == before - 600)
	print("C | Venda, replay do recibo e restauração do mesmo animal")
end

do
	local now = 100
	local auction = Auction.new({seller=1,horse="aurora",opening=100,increment=10,ends=120},
		function() return now end, function(_, price) return price <= 130 end)
	assert(auction.bid(2, 100, 0) and not auction.bid(3, 110, 0))
	assert(auction.bid(3, 110, 1))
	now = 120
	local closed, winner = auction.close()
	assert(closed and assert(winner).owner == 3)
	print("D | Lance concorrente rejeitado; vencedor lógico sem custódia")
end

do
	local f = Wild.new()
	local animal = f.wild.spawn("campos")
	local reservation = f.wild.begin(f.f.seller, animal.id)
	assert(not pcall(f.wild.begin, f.f.buyer, animal.id))
	f.wild.cancel(f.f.seller, animal.id, reservation.lease)
	local ready = Wild.prepare(f, f.f.buyer, animal.id)
	f.wild.finish(f.f.buyer, animal.id, ready.lease, ready.sequence+1)
	assert(not pcall(f.wild.finish, f.f.seller, animal.id, ready.lease, ready.sequence+1))
	print("G | Reserva exclui segundo jogador e aquisição conclui uma vez")
end

do
	-- Numeric place assignments here are fixtures and never reach the engine.
	local ids = Worlds.configure({WORLD_HOME=100,WORLD_MARKET=200})
	local now = 1000
	local deps = {
		now=function() return now end, id=function() return "bilhete_simulado" end,
		owns=function(owner: number, horse: string) return owner==1 and horse=="aurora" end,
		eligible=function() return true end,
	}
	local origin = Travel.new(deps)
	local ticket = assert(origin.prepare(1,"WORLD_HOME","WORLD_MARKET",{"aurora"},ids))
	local destination = Travel.new(deps)
	destination.restore(origin.snapshot())
	assert(not destination.receive(2,ticket.id,"WORLD_MARKET"))
	assert(destination.receive(1,ticket.id,"WORLD_MARKET"))
	assert(destination.receive(1,ticket.id,"WORLD_MARKET"))
	assert(destination.horseAt("aurora") == "WORLD_MARKET")
	print("J | Ticket recuperado; replay não duplica localização")
end
