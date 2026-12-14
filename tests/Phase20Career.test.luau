--!strict

local Career = require("../src/server/career/Career")
local Flags = require("../src/server/career/FeatureFlags")
local Auction = require("../src/server/career/AuctionRound")
local Gateway = require("../src/server/runtime/RemoteGateway")
local Protocol = require("../src/shared/interface/TransportProtocol")
local Model = require("../src/shared/interface/InterfaceModel")
local Specialty = require("../src/shared/career/SpecialtyPlan")
local Worlds = require("../src/shared/universe/WorldCatalog")
local Sports = require("./CompetitionFixture")

local count = 0
local function test(name: string, work: () -> ())
	local ok, err = pcall(work)
	assert(ok, name .. ": " .. tostring(err))
	count += 1
end

test("trilhas independentes e privadas por proprietário", function()
	local career = Career.new()
	assert(career.record(9, "breeder", "potro_1"))
	assert(career.record(9, "trainer", "sessao_2"))
	assert(career.read(9).trainer == 1 and career.read(9).breeder == 1 and career.read(9).manager == 0)
	assert(career.read(8).breeder == 0)
end)

test("mesma evidência após restauro não concede progresso", function()
	local career = Career.new()
	career.record(9, "trainer", "sessao_2")
	local restored = Career.new()
	restored.restore(career.snapshot())
	assert(not restored.record(9, "trainer", "sessao_2"))
	assert(restored.read(9).trainer == 1)
end)

test("snapshot antigo começa vazio e snapshots são isolados", function()
	local career = Career.new()
	career.record(9, "merchant", "compra")
	local copy = career.snapshot()
	copy.entries[1].tracks.merchant[1] = "alterada"
	assert(not career.record(9, "merchant", "compra"))
	career.restore(nil)
	assert(career.read(9).merchant == 0)
end)

test("snapshot corrompido é rejeitado sem substituir estado", function()
	local career = Career.new()
	career.record(9, "merchant", "compra")
	assert(not pcall(career.restore, { version = 1, entries = {{owner=9,tracks={merchant={"igual","igual"}}}} }))
	assert(not pcall(career.restore, { version = 2, entries = {} }))
	assert(not pcall(career.record, 9, "admin", "forjada"))
	assert(not pcall(career.record, 9, "manager", ".."))
	assert(career.read(9).merchant == 1)
end)

test("limite de evidências impede crescimento e reinterpretação de recibos", function()
	local career = Career.new()
	for i = 1, Career.limit do assert(career.record(9, "manager", "marco_" .. i)) end
	assert(not career.record(9, "manager", "marco_extra"))
	assert(career.read(9).manager == Career.limit)
end)

test("flags exigem mapa correto e perfil local", function()
	assert(Flags.resolve(true, "WORLD_COMPETITION", true, true).localShow)
	assert(not Flags.resolve(false, "WORLD_COMPETITION", true, true).localShow)
	assert(not Flags.resolve(true, "WORLD_COMPETITION", false, true).localShow)
	assert(Flags.resolve(true, "WORLD_MARKET", true, true).localHorseMarket)
	assert(not Flags.resolve(false, "WORLD_MARKET", true, true).localHorseMarket)
	assert(not Flags.resolve(true, "WORLD_HOME", true, true).localHorseMarket)
	local flags = Flags.resolve(true, "WORLD_MARKET", true, true)
	assert(not (flags.auctions or flags.bilateralCommerce or flags.directTrades or flags.playerServices
		or flags.competitionPayouts or flags.commercialBreeding or flags.spatialCapture or flags.biomechanicalJudging))
end)

test("gateway libera somente as intenções do piloto autorizado", function()
	assert(not Gateway.supports("enter_event", true, false, true))
	assert(not Gateway.supports("list_horse", true, false, true))
	assert(Gateway.supports("enter_event", true, false, true, true, false))
	assert(Gateway.supports("list_horse", true, false, true, false, true))
	for _, action in ipairs({"assess_event", "award", "offer", "accept_offer", "bid", "close_auction", "update_career"}) do
		assert(not Gateway.supports(action, true, false, true, true, true))
	end
	assert(not pcall(Protocol.unpack, {protocol=1,id="t",method="act",payload={
		kind="list_horse",target="potro",reference="100",requestId="b",version=1,price=1}}))
	assert(Model.query({route="career"}).route == "career")
end)

test("centros independentes preservam gate de viagem", function()
	for _, name in ipairs({"WORLD_BREEDING","WORLD_TRAINING","WORLD_COMPETITION","WORLD_EXHIBITION"}) do
		local plan = assert(Specialty.get(name))
		local connected = name=="WORLD_BREEDING" or name=="WORLD_TRAINING"
		assert(assert(Worlds.get(name)).ready==connected and #plan.facilities >= 2)
		assert(Model.query({route=plan.route}).route == plan.route)
		local ground, arena = plan.ground, plan.arena
		assert(math.abs(plan.x-ground.x) < ground.w / 2 and math.abs(plan.z-9-ground.z) < ground.d / 2)
		for i,a in ipairs(plan.facilities) do
			assert(a.w > 0 and a.d > 0)
			assert(math.abs(a.x-ground.x) + a.w/2 <= ground.w/2 and math.abs(a.z-ground.z) + a.d/2 <= ground.d/2)
			if arena then
				assert(math.abs(a.x-arena.x) >= (a.w+arena.w)/2 + 2 or math.abs(a.z-arena.z) >= (a.d+arena.d)/2 + 2)
			end
			for j,b in ipairs(plan.facilities) do
				if j > i then assert(math.abs(a.x-b.x) >= (a.w+b.w)/2 or math.abs(a.z-b.z) >= (a.d+b.d)/2) end
			end
		end
	end
	assert(Specialty.get("WORLD_HOME") == nil)
end)

test("mostra lógica usa competição real, com crédito e débito zero", function()
	local f = Sports.new()
	local definition = f.draft("mostra", "morfologia")
	definition.fee, definition.payoutPercent = 0, 0
	local cash = f.f.economy.balance(f.f.seller)
	local show = f.api.create(f.admin, definition)
	assert(not f.api.registered(f.f.seller, show.id))
	f.participants(show.id)
	assert(f.api.registered(f.f.seller, show.id))
	local results = f.finish(show)
	assert(#results == 2 and results[1].award == 0 and results[2].award == 0)
	assert(f.f.economy.balance(f.f.seller) == cash and #f.api.historyHorse(f.f.mare) == 1)
end)

local function config()
	return { seller = 1, horse = "Aurora", opening = 100, increment = 10, ends = 120 }
end

test("lances concorrentes respeitam revisão e incremento", function()
	local at = 100
	local auction = Auction.new(config(), function() return at end, function(_, amount) return amount <= 120 end)
	assert(auction.bid(2, 100, 0))
	local accepted, reason = auction.bid(3, 110, 0)
	assert(not accepted and reason == "stale")
	assert(not auction.bid(3, 109, 1))
	assert(not auction.bid(2, 110, 1))
	assert(not auction.bid(3, 150, 1))
	assert(auction.bid(3, 110, 1))
	assert(not auction.close())
	at = 120
	local ok, winner = auction.close()
	assert(ok and winner and winner.owner == 3)
	assert(select(2, auction.close()) == winner)
	assert(not auction.bid(4, 120, 2))
	at = 105
	assert(auction.read().closed)
end)

test("lances inválidos e relógio expirado no validador", function()
	local at = 100
	assert(not pcall(Auction.new, {seller=1,horse="!",opening=1,increment=1,ends=120}, function() return at end, function() return true end))
	local auction = Auction.new(config(), function() return at end, function(owner)
		if owner == 2 then error("falha na avaliação") end
		at = 120
		return true
	end)
	assert(not auction.bid(1, 100, 0))
	assert(not auction.bid(4, math.huge, 0))
	assert(not auction.bid(4, 0/0, 0))
	assert(not auction.bid(2, 100, 0))
	assert(not auction.bid(3, 100, 0))
	local closed, winner = auction.close()
	assert(closed and winner == nil and auction.read().revision == 0)
end)

test("não há lance reentrante enquanto a verificação está em andamento", function()
	local attempt: (() -> ())? = nil
	local auction = Auction.new(config(), function() return 100 end, function()
		if attempt then attempt() end
		return true
	end)
	attempt = function() assert(not auction.bid(3, 110, 0) and not auction.close()) end
	assert(auction.bid(2, 100, 0))
	assert(assert(auction.read().highest).owner == 2)
end)

print(count .. " testes de carreira e centros especializados aprovados")
