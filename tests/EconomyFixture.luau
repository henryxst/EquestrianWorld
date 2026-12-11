--!strict

local HorseRegistry = require("../src/server/horses/HorseRegistry")
local HorseCare = require("../src/server/care/HorseCare")
local Breeding = require("../src/server/breeding/Breeding")
local Genetics = require("../src/server/breeding/Genetics")
local HorseTraining = require("../src/server/training/HorseTraining")
local Inventory = require("../src/server/inventory/Inventory")
local ItemCatalog = require("../src/shared/catalog/ItemCatalog")
local BreedCatalog = require("../src/shared/catalog/BreedCatalog")
local Economy = require("../src/server/economy/Economy")
local HorseMarket = require("../src/server/economy/HorseMarket")
local Rules = require("../src/server/economy/MarketRules")
local Capacity = require("../src/server/properties/PlantelCapacity")

local SELLER, BUYER, OTHER = 42, 77, 88
local START, MARE, SIRE = 4_320_100, "aurora", "garanhao"

type Owned = { owner: number, id: string, data: unknown }
type Saves = {
	horses: unknown, inventories: { [number]: unknown }, care: { Owned }, training: { Owned },
	breeding: { [number]: unknown }, market: unknown,
}

local function new(config: Economy.Config?, capacity: number?, saved: Saves?, at: number?, plantel: typeof(Capacity.new())?)
	local clock = { at = at or START, failStock = false, failHorse = false, onHorse = nil :: (() -> ())?, roll = 0.1 }
	local nextHorse, nextItem = 0, 0
	local registry = HorseRegistry.new({
		capacity = plantel,
		now = function() return clock.at end,
		generateId = function()
			nextHorse += 1
			return if saved then "restored_horse_" .. nextHorse
				else ({ MARE, SIRE, "brisa" })[nextHorse] or ("horse_" .. nextHorse)
		end,
		hasBreed = function(breed) return BreedCatalog.get(breed) ~= nil end,
	}, if saved then saved.horses else nil)
	if not saved then
		local function profile(sex: "mare" | "stallion", sire: string?): HorseRegistry.HorseProfile
			return { name = "Animal de teste", breedId = "mangalarga_marchador", sex = sex, bornAt = START - 100,
				coatId = "castanho", markings = { "estrela" }, heightCm = 150, weightKg = 440,
				temperamentId = "calmo", attributes = { speed = 30, endurance = 31, agility = 32 },
				sireId = sire, damId = nil }
		end
		registry.create(SELLER, profile("mare", nil))
		registry.create(SELLER, profile("stallion", nil))
		registry.create(BUYER, profile("mare", SIRE))
	end
	local inventory = Inventory.new({
		catalogVersion = ItemCatalog.version, getItem = ItemCatalog.get,
		generateId = function()
			nextItem += 1
			return (if saved then "restored_item_" else "item_") .. nextItem
		end,
		getHorseBreed = function(owner, id)
			local horse = registry.get(owner, id)
			return if horse then horse.profile.breedId else nil
		end,
	})
	for _, owner in ipairs({ SELLER, BUYER, OTHER }) do
		if saved then
			if saved.inventories[owner] ~= nil then inventory.restore(owner, saved.inventories[owner]) end
		else
			inventory.create(owner, if owner == BUYER then capacity or 20 else 20)
		end
	end
	local care = HorseCare.new({
		now = function() return clock.at end,
		random = function() return clock.roll end,
		getHorse = registry.get, commitCareVitals = registry.commitCareVitals, commitTraining = registry.commitTraining,
		has = inventory.has, remove = inventory.remove, getIndividual = inventory.getIndividual,
	})
	if saved then
		for _, entry in ipairs(saved.care) do care.restore(entry.owner, entry.id, entry.data) end
	else
		care.create(SELLER, MARE)
		care.create(SELLER, SIRE)
		care.create(BUYER, "brisa")
	end
	local nextPregnancy = 0
	local breeding = Breeding.new({
		now = function() return clock.at end,
		random = function() return clock.roll end,
		generateId = function()
			nextPregnancy += 1
			return "pregnancy_" .. nextPregnancy
		end,
		get = registry.get, getBirth = registry.getBirth, createFoal = registry.createFoal,
		canReserveBirth = function(actor) return registry.canAcquire(actor) end,
		reserveBirth = function(actor, id) registry.reserveCapacity(actor, "birth", id) end,
		retainBirth = function(actor, id) registry.retainCapacity(actor, "birth", id) end,
		find = registry.find, historical = registry.historical, historicalBirth = registry.historicalBirth,
		listIds = function(owner)
			local result: { string } = {}
			for _, h in ipairs(registry.list(owner)) do table.insert(result, h.id) end
			return result
		end,
		getBodyCondition = care.getBodyCondition,
		allowsCoat = BreedCatalog.allowsBreedingCoat, genetics = Genetics,
	}, {
		newbornAge = 10, foalAge = 30, adultAge = 100, seniorAge = 2_000_000,
		cycleSeconds = 40, receptiveSeconds = 10, cycleVariationSeconds = 0, gestationSeconds = 50,
		recoverySeconds = 20, attemptCooldown = 12, relatedDepth = 2, fertility = 0.9, spread = 3,
		minHealth = 70, minBodyCondition = 55,
	})
	if saved then
		for _, owner in ipairs({ SELLER, BUYER, OTHER }) do breeding.restore(owner, saved.breeding[owner]) end
	else
		breeding.enroll(SELLER, MARE)
		breeding.enroll(SELLER, SIRE)
		breeding.enroll(BUYER, "brisa")
	end
	local training = HorseTraining.new({
		now = function() return clock.at end, get = registry.get, growth = breeding.growth,
		historicalOwner = function(owner, id) return registry.historical(owner, id) ~= nil end,
		potential = function(owner, id)
			local sample = breeding.getGenetics(owner, id)
			return if sample then sample.genome.potential else nil
		end,
		readiness = care.previewTraining, applyTraining = care.applyTraining,
		equipmentBonus = function() return 0 end,
	})
	if saved then
		for _, entry in ipairs(saved.training) do training.restore(entry.owner, entry.id, entry.data) end
	end
	local market = HorseMarket.new({
		hasEquipped = function(owner, id) return next(inventory.getHorseEquipment(owner, id)) ~= nil end,
		trainingActive = training.isActive,
		underTreatment = function(owner, id)
			if care.getBodyCondition(owner, id) == nil then return false end
			for _, sample in pairs(care.get(owner, id).state.conditions) do
				if sample and sample.recovering then return true end
			end
			return false
		end,
		assertBreeding = function(actor: number, id: string)
			local horse = assert(registry.get(actor, id), "cavalo fora do plantel")
			local origin = horse.captureOrigin
			if origin then
				assert(Rules.canSellCapture(origin.acquiredAt, clock.at) and breeding.getGenetics(actor, id)
					and care.getBodyCondition(actor, id) ~= nil, "captura ainda indisponível para venda")
			end
			breeding.assertTransferable(actor, id)
		end,
		prepareRegistry = function(from, to, id, transaction)
			local commit = registry.prepareTransfer(from, to, id, transaction)
			return function()
				if clock.onHorse then clock.onHorse() end
				assert(not clock.failHorse, "falha de transferência simulada")
				commit()
			end
		end,
		prepareBreeding = breeding.prepareTransfer,
	})

	local function buildEconomy()
		return Economy.new({
			now = function() return clock.at end,
			item = function(id)
				local item = ItemCatalog.get(id)
				return if item then { tradable = item.tradable, individual = item.equipment ~= nil or item.maxDurability ~= nil,
					maxDurability = item.maxDurability, category = item.category } else nil
			end,
			price = Rules.price, individual = inventory.getIndividual, quantity = inventory.quantity,
			stockRevision = function(owner)
				return if inventory.hasInventory(owner) then inventory.marketRevision(owner) else nil
			end,
			exchange = function(from, to, id, count, instance, fromRev, toRev)
				assert(not clock.failStock, "falha de entrega simulada")
				return inventory.exchange(from, to, id, count, instance, fromRev, toRev)
			end,
			horse = registry.find,
			horseTransfers = function()
				local result: { [string]: string } = {}
				for _, horse in ipairs(registry.snapshot().horses) do
					if horse.lastTrade then result[horse.id] = horse.lastTrade end
				end
				return result
			end,
			validateHorseSale = market.validate, prepareHorseSale = market.prepare,
			estimateHorse = function(owner, id)
				local horse = assert(registry.get(owner, id))
				local b = breeding.growth(owner, id)
				local body = care.getBodyCondition(owner, id)
				local t = if body then training.projection(owner, id) else nil
				local g = breeding.getGenetics(owner, id)
				local p = if g then g.genome.potential else nil
				local potential = if p then (p.aptitude + p.endurance + p.speed + p.agility) / 4 else 50
				local gait, specialty = 0, 0
				if t then
					for _, n in pairs(t.gait) do gait = math.max(gait, n) end
					for _, n in pairs(t.specialties) do specialty = math.max(specialty, n) end
				end
				local known = 0
				for parent, depth in pairs(breeding.pedigree(owner, id).ancestors) do
					if depth and depth <= 2 and registry.find(parent) then known += 1 end
				end
				return Rules.estimate({
					breedId = horse.profile.breedId, stage = b.stage, coatId = horse.profile.coatId,
					health = horse.state.health, bodyCondition = body or 70, fitness = if t then t.fitness else 40,
					trust = horse.state.trust, experience = horse.state.experience, level = if t then t.progress.level else 1,
					gait = gait, specialty = specialty, potential = potential, knownAncestors = known,
					temperamentId = horse.profile.temperamentId, reproductive = b.canBreed,
				})
			end,
		}, config)
	end
	local economy = buildEconomy()
	if saved then
		economy.restore(saved.market)
	end

	local function save(): Saves
		local result: Saves = { horses = registry.snapshot(), care = {}, inventories = {}, training = {},
			breeding = {}, market = economy.snapshot() }
		for _, owner in ipairs({ SELLER, BUYER, OTHER }) do
			result.inventories[owner] = if inventory.hasInventory(owner) then inventory.snapshot(owner) else nil
			result.breeding[owner] = breeding.snapshot(owner)
			for _, horse in ipairs(registry.list(owner)) do
				if care.getBodyCondition(owner, horse.id) ~= nil then
					table.insert(result.care, { owner = owner, id = horse.id, data = care.snapshot(owner, horse.id) })
				end
				table.insert(result.training, { owner = owner, id = horse.id, data = training.snapshot(owner, horse.id) })
			end
		end
		return result
	end

	return { economy = economy, buildEconomy = buildEconomy, inventory = inventory, registry = registry,
		breeding = breeding, training = training, care = care, clock = clock, save = save,
		seller = SELLER, buyer = BUYER, other = OTHER, mare = MARE, sire = SIRE }
end

return table.freeze({ new = new, START = START })
