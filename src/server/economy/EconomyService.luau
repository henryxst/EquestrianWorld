--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Items = require(ReplicatedStorage.EquestrianShared.catalog.ItemCatalog)
local Registry = require(script.Parent.Parent.horses.HorseRegistryService)
local Inventory = require(script.Parent.Parent.inventory.InventoryService)
local Care = require(script.Parent.Parent.care.HorseCareService)
local Breeding = require(script.Parent.Parent.breeding.BreedingService)
local Training = require(script.Parent.Parent.training.TrainingService)
local Economy = require(script.Parent.Economy)
local HorseMarket = require(script.Parent.HorseMarket)
local Rules = require(script.Parent.MarketRules)
local Sports = require(script.Parent.Parent.competitions.CompetitionProjections)

local function maximum(values: { [string]: number }): number
	local largest = 0
	for _, v in pairs(values) do largest = math.max(largest, v) end
	return largest
end

local horseMarket = HorseMarket.new({
	hasEquipped = function(owner: number, id: string): boolean
		return Inventory.hasInventory(owner) and next(Inventory.getHorseEquipment(owner, id)) ~= nil
	end,
	trainingActive = Training.isActive,
	underTreatment = function(owner: number, id: string): boolean
		if Care.getBodyCondition(owner, id) == nil then return false end
		for _, condition in pairs(Care.get(owner, id).state.conditions) do
			if condition and condition.recovering then return true end
		end
		return false
	end,
	assertBreeding = function(owner: number, id: string)
		local horse = assert(Registry.get(owner, id), "cavalo fora do plantel")
		local origin = horse.captureOrigin
		if origin then
			assert(Rules.canSellCapture(origin.acquiredAt, os.time()) and Breeding.getGenetics(owner, id)
				and Care.getBodyCondition(owner, id) ~= nil, "captura ainda indisponível para venda")
		end
		Breeding.assertTransferable(owner, id)
	end,
	prepareRegistry = Registry.prepareTransfer,
	prepareBreeding = Breeding.prepareTransfer,
})

return Economy.new({
	now = function(): number return os.time() end,
	item = function(id: string)
		local item = Items.get(id)
		return if item then { tradable = item.tradable, individual = item.equipment ~= nil or item.maxDurability ~= nil,
			maxDurability = item.maxDurability, category = item.category } else nil
	end,
	price = Rules.price,
	individual = Inventory.getIndividual,
	quantity = Inventory.quantity,
	stockRevision = function(owner: number): number?
		return if Inventory.hasInventory(owner) then Inventory.marketRevision(owner) else nil
	end,
	exchange = Inventory.exchange,
	horse = Registry.find,
	horseTransfers = function(): { [string]: string }
		local transfers: { [string]: string } = {}
		for _, horse in ipairs(Registry.snapshot().horses) do
			if horse.lastTrade then transfers[horse.id] = horse.lastTrade end
		end
		return transfers
	end,
	validateHorseSale = horseMarket.validate,
	prepareHorseSale = horseMarket.prepare,
	estimateHorse = function(owner: number, id: string): number
		local horse = assert(Registry.get(owner, id))
		local growth = Breeding.growth(owner, id)
		local body = Care.getBodyCondition(owner, id)
		local trained = if body then Training.projection(owner, id) else nil
		local genetic = Breeding.getGenetics(owner, id)
		local p = if genetic then genetic.genome.potential else nil
		local known = 0
		for ancestor, depth in pairs(Breeding.pedigree(owner, id).ancestors) do
			if depth and depth <= 2 and Registry.find(ancestor) then known += 1 end
		end
		return Rules.estimate({
			breedId = horse.profile.breedId, stage = growth.stage, coatId = horse.profile.coatId,
			health = horse.state.health, bodyCondition = body or 70, fitness = if trained then trained.fitness else 40,
			trust = horse.state.trust, experience = horse.state.experience, level = if trained then trained.progress.level else 1,
			gait = if trained then maximum(trained.gait) else 0, specialty = if trained then maximum(trained.specialties) else 0,
			potential = if p then (p.aptitude + p.endurance + p.speed + p.agility) / 4 else 50,
			competitionBonus = Sports.valueBonus(id),
			knownAncestors = known, temperamentId = horse.profile.temperamentId, reproductive = growth.canBreed,
		})
	end,
})
