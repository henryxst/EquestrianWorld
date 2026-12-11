--!strict

local Fixture = require("./CompetitionFixture")
local PropertyFixture = require("./PropertyFixture")
local Storage = require("../src/server/persistence/MemoryStorage")
local Session = require("../src/server/persistence/WorldSession")
local Schema = require("../src/server/persistence/WorldSchema")
local Model = require("../src/shared/interface/InterfaceModel")
local Genetics = require("../src/server/breeding/Genetics")
type Saved = typeof(Fixture.new().save())

-- The fixtures' indexed owner tables are normalized to string keys for DataStore compatibility.
local function encode(saved: Saved): unknown
	local source = saved.game.world.game
	local owners: { [string]: { inventory: unknown, breeding: unknown, property: unknown } } = {}
	for owner, inventory in pairs(source.inventories) do
		owners[Schema.key(owner)] = { inventory = inventory, breeding = source.breeding[owner], property = saved.game.properties[owner] }
	end
	return { at = saved.game.at, registry = source.horses, care = source.care, training = source.training,
		market = source.market, wild = saved.game.world.wild, sports = saved.sports, extra = saved.extra, owners = owners }
end

local function decode(raw: unknown, at: number): Saved
	local data = raw :: {
		at: number, registry: unknown, care: typeof(Fixture.new().save().game.world.game.care),
		training: typeof(Fixture.new().save().game.world.game.training), market: unknown, wild: typeof(Fixture.new().save().game.world.wild), sports: unknown,
		extra: string, owners: { [string]: { inventory: unknown, breeding: unknown, property: unknown } },
	}
	local inventories, breeding, properties = {}, {}, {}
	for key, owner in pairs(data.owners) do
		local id = assert(tonumber(key))
		inventories[id], breeding[id], properties[id] = owner.inventory, owner.breeding, owner.property
	end
	return { extra = data.extra, sports = data.sports, game = { at = math.max(data.at, at), properties = properties,
		world = { wild = data.wild, game = { horses = data.registry, care = data.care, inventories = inventories,
			training = data.training, breeding = breeding, market = data.market } } } }
end

local function server(storage: typeof(Storage.new()), name: string, at: number?)
	local t = Fixture.new(nil, true)
	if at then t.f.clock.at = at end
	local api = Session.new(storage, {
		restore = function(saved)
			if saved then t = Fixture.new(decode(saved, t.f.clock.at)) end
		end,
		snapshot = function() return encode(t.save()) end,
		grant = function(owner) t.world.grant(owner) end,
		recover = function(owner)
			for _, horse in ipairs(t.f.registry.list(owner)) do
				if t.f.care.getBodyCondition(owner, horse.id) ~= nil then t.f.care.advance(owner, horse.id) end
			end
		end,
	}, {
		key = "integration", session = name, server = name, now = function() return t.f.clock.at end,
		leaseSeconds = 300, autosaveSeconds = 60, attempts = 3, sleep = function() end,
		jitter = function() return 0 end, log = function() end,
	})
	local function act(owner: number, receipt: string, op: () -> ())
		local expected = assert(api.revision(owner))
		local result = api.run(owner, receipt, receipt, expected, function()
			op()
			return true, nil
		end)
		assert(result.ok, result.code)
	end
	return { api = api, world = function() return t end, act = act }
end

local function main()
	local storage = Storage.new()
	local a = server(storage, "cloud_a")
	local t = a.world()
	local f, property = t.f, t.world.property
	assert(a.api.start())
	for _, owner in ipairs({ f.seller, f.buyer, f.other }) do assert(a.api.enter(owner)) end
	assert(property.findId(f.seller) == "haras_42" and a.api.enter(f.seller))
	assert(#f.registry.list(f.seller) == 2 and f.economy.balance(f.seller) == 2000)
	assert(a.api.save())

	local wild = t.world.world.wild
	local encounter = wild.spawn("campos").id
	local ready = PropertyFixture.prepareCapture(t.world.world, f.seller, encounter, false)
	local acquired = ""
	a.act(f.seller, "capture", function()
		acquired = wild.finish(f.seller, encounter, ready.lease, ready.sequence + 1).horseId
	end)
	assert(f.registry.get(f.seller, acquired) ~= nil)
	a.act(f.seller, "food", function() f.economy.buyItem(f.seller, "food", "feno", 4) end)
	a.act(f.seller, "store", function() property.moveStorage(f.seller, "store", "deposit", "feno", 2) end)
	a.act(f.seller, "allocation", function() property.allocate(f.seller, f.mare, "initial_baia") end)
	f.clock.at += 100
	a.act(f.seller, "care", function() property.feed(f.seller, f.mare, 1, "feno", 1) end)
	assert(f.inventory.storedQuantity(f.seller, "feno") == 1)
	local saddle = assert(f.inventory.getHorseEquipment(f.seller, f.mare).saddle).id
	a.act(f.seller, "unequip", function() f.inventory.unequipHorse(f.seller, f.mare, "saddle") end)
	assert(not f.inventory.getHorseEquipment(f.seller, f.mare).saddle)
	a.act(f.seller, "equip", function() f.inventory.equipHorse(f.seller, f.mare, saddle) end)
	assert(a.api.save())

	local training = ""
	a.act(f.seller, "start_training", function() training = f.training.start(f.seller, f.mare, "trabalho_chao", 1, 1).id end)
	f.clock.at = assert(f.training.projection(f.seller, f.mare).active).dueAt
	a.act(f.seller, "finish_training", function() assert(f.training.finish(f.seller, f.mare, training).xp > 0) end)
	local experience = assert(f.registry.get(f.seller, f.mare)).state.experience

	a.act(f.seller, "facility", function() property.buy(f.seller, "facility", "build", "maternidade") end)
	-- Building by request ID produces a stable facility ID.
	property.allocate(f.seller, f.mare, "f_facility")
	property.allocate(f.seller, f.sire, "initial_baia")
	local cycle = f.breeding.cycle(f.seller, f.mare)
	f.clock.at = math.max(f.clock.at, assert(cycle.nextReceptiveAt))
	local pregnancy = ""
	a.act(f.seller, "conceive", function() pregnancy = assert(property.attemptBreeding(f.seller, f.sire, f.mare, 1)) end)
	local pinned = f.breeding.getPregnancy(f.seller, pregnancy).pregnancy
	assert(property.dashboard(f.seller, f.seller).capacity.reserved == 1)
	assert(a.api.save())

	-- Leave the pregnancy pending through a cross-job checkpoint. The previously sampled genome is restored.
	assert(a.api.shutdown())
	local b = server(storage, "cloud_b", f.clock.at)
	assert(b.api.start())
	local restored, fr = b.world(), b.world().f
	for _, owner in ipairs({ fr.seller, fr.buyer, fr.other }) do assert(b.api.enter(owner)) end
	assert(Genetics.same(fr.breeding.getPregnancy(fr.seller, pregnancy).pregnancy.genome, pinned.genome))
	assert(restored.world.property.dashboard(fr.seller, fr.seller).capacity.reserved == 1)
	fr.clock.at = pinned.dueAt
	local foal = ""
	b.act(fr.seller, "birth", function() foal = restored.world.property.registerBirth(fr.seller, pregnancy) end)
	assert(restored.world.property.registerBirth(fr.seller, pregnancy) == foal)
	assert(restored.world.property.dashboard(fr.seller, fr.seller).capacity.reserved == 0)
	assert(fr.registry.get(fr.seller, foal))
	local growth = fr.breeding.growth(fr.seller, foal)
	assert(growth.stage == "newborn" and not growth.canRide)

	-- Trusted test organizer uses the existing deterministic competition contract.
	fr.clock.at = math.max(fr.clock.at, fr.training.projection(fr.seller, fr.mare).recoveryUntil)
	local event = restored.api.create(restored.admin, restored.draft("circuito"))
	restored.participants(event.id)
	local results = restored.finish(event)
	assert(results[1].award > 0 and #restored.api.historyHorse(fr.mare) == 1)
	local listing = fr.economy.listHorse(fr.seller, "market_listing", fr.sire, 600)
	b.act(fr.buyer, "market_purchase", function() fr.economy.buyHorse(fr.buyer, "market_purchase", listing.id) end)
	assert(not fr.registry.get(fr.seller, fr.sire) and fr.registry.get(fr.buyer, fr.sire))
	local previousLevel = restored.world.property.dashboard(fr.seller, fr.seller).level
	b.act(fr.seller, "expand", function() restored.world.property.buy(fr.seller, "expand", "expand") end)
	local purse = fr.economy.balance(fr.seller)
	local inventory = fr.inventory.quantity(fr.seller, "feno")
	local count = #fr.registry.list(fr.seller)
	assert(b.api.save() and b.api.leave(fr.seller) and b.api.shutdown())
	local c = server(storage, "cloud_c", fr.clock.at)
	assert(c.api.start() and c.api.enter(fr.seller) and c.api.enter(fr.buyer))
	local live, latest = c.world(), c.world().f
	assert(latest.economy.balance(latest.seller) == purse and latest.inventory.quantity(latest.seller, "feno") == inventory)
	assert(#latest.registry.list(latest.seller) == count and latest.registry.get(latest.seller, acquired))
	assert(assert(latest.registry.get(latest.seller, latest.mare)).state.experience == experience)
	assert(latest.care.get(latest.seller, latest.mare).state.actionSequence == 1)
	assert(live.world.property.dashboard(latest.seller, latest.seller).stock.feno == 1)
	assert(latest.registry.get(latest.seller, foal) and latest.breeding.getGenetics(latest.seller, foal))
	assert(latest.breeding.growth(latest.seller, foal).ageSeconds >= growth.ageSeconds)
	assert(assert(latest.inventory.getHorseEquipment(latest.seller, latest.mare).saddle).id == saddle)
	assert(latest.registry.get(latest.buyer, latest.sire) and not latest.registry.get(latest.seller, latest.sire))
	assert(live.world.property.dashboard(latest.seller, latest.seller).level == previousLevel + 1)
	assert(latest.registry.getCapture(encounter) and #live.api.historyHorse(latest.mare) == 1)
	assert(live.api.view(event.id).results[1].award == results[1].award)
	local view = Model.authorizedRead({ userId = latest.seller, displayName = "Rita" }, { route = "horses" },
		function(actor)
			local cards: { Model.Card } = {}
			for _, horse in ipairs(latest.registry.list(actor.userId)) do
				table.insert(cards, { id = horse.id, title = horse.profile.name })
			end
			return { cards = cards, hud = { player = actor.displayName, balance = latest.economy.balance(actor.userId) } }
		end, 1)
	assert(#view.cards == count and assert(view.hud).balance == purse)
end

main()
print("OK entrada, captura, mercado pessoal, cuidados, treino, reprodução, nascimento, competição e restauro em três sessões")

do
	local storage = Storage.new()
	local s = server(storage, "dupla_a")
	local t = s.world()
	local f = t.f
	assert(s.api.start() and s.api.enter(f.seller) and s.api.enter(f.buyer) and s.api.enter(f.other))
	local listing = f.economy.listHorse(f.seller, "sale", f.sire, 600)
	assert(s.api.save())
	local buyerBefore = f.economy.balance(f.buyer)
	f.clock.failHorse = true
	local failed = s.api.run(f.buyer, "purchase", "buy", 1, function()
		local ok = pcall(f.economy.buyHorse, f.buyer, "purchase", listing.id)
		return ok, "blocked"
	end)
	assert(not failed.ok and f.economy.balance(f.buyer) == buyerBefore and f.registry.get(f.seller, f.sire))
	f.clock.failHorse = false
	s.act(f.buyer, "purchase", function() f.economy.buyHorse(f.buyer, "purchase", listing.id) end)
	storage.inject("after")
	assert(s.api.save() and s.api.shutdown())
	local r = server(storage, "dupla_b", f.clock.at)
	assert(r.api.start() and r.api.enter(f.buyer) and r.api.enter(f.seller))
	local restored = r.world().f
	assert(restored.economy.balance(restored.buyer) == buyerBefore - 600)
	assert(not restored.registry.get(restored.seller, f.sire) and restored.registry.get(restored.buyer, f.sire))
	assert(r.api.run(f.buyer, "purchase", "purchase", 1, function() error("duplicata executada") end).ok)
end
print("OK dois jogadores com falha interna de troca, confirmação ambígua e recuperação sem cavalos ou débitos duplicados")
print("2 testes de integração integral aprovados")
