--!strict

local Registry = require(script.Parent.Parent.horses.HorseRegistryService)
local Inventory = require(script.Parent.Parent.inventory.InventoryService)
local HorseCare = require(script.Parent.Parent.care.HorseCare)
local Care = require(script.Parent.Parent.care.HorseCareService)
local Breeding = require(script.Parent.Parent.breeding.BreedingService)
local Training = require(script.Parent.Parent.training.TrainingService)
local Economy = require(script.Parent.Parent.economy.EconomyService)
local Capacity = require(script.Parent.CapacityService)
local Catalog = require(script.Parent.PropertyCatalog)
local PropertyManagement = require(script.Parent.PropertyManagement)
local Sports = require(script.Parent.Parent.competitions.CompetitionProjections)

return PropertyManagement.new({
	now = function(): number return os.time() end,
	capacity = Capacity,
	horseIds = function(owner: number): { string }
		local result: { string } = {}
		for _, horse in ipairs(Registry.list(owner)) do table.insert(result, horse.id) end
		return result
	end,
	ownership = function(owner: number, id: string): string?
		local horse = Registry.get(owner, id)
		return if horse then horse.lastTrade or "original" else nil
	end,
	fulfilled = function(owner: number, kind: string, reference: string): boolean
		if kind == "birth" then return Registry.historicalBirth(owner, reference) ~= nil end
		if kind == "capture" then
			local horse = Registry.getCapture(reference)
			return horse ~= nil and horse.captureOrigin ~= nil and horse.captureOrigin.originalOwner == owner
		end
		for _, horse in ipairs(Registry.list(owner)) do
			if horse.lastTrade == reference then return true end
		end
		return false
	end,
	facility = Catalog.getFacility,
	catalog = Catalog.facilities,
	propertyType = function(kind: string): string? return Catalog.propertyTypes[kind] end,
	region = function(id: string): boolean return Catalog.regions[id] == true end,
	fitsTraining = Catalog.fitsTraining,
	pay = function(owner: number, request: string, reason: string, amount: number, reference: string)
		Economy.debit(owner, request, reason, amount, reference)
	end,
	payments = function(owner: number): { [string]: PropertyManagement.Payment }
		local result: { [string]: PropertyManagement.Payment } = {}
		for key, receipt in pairs(Economy.propertyPayments(owner)) do result[key] = receipt end
		return result
	end,
	warehouseUsage = function(owner: number): number
		if not Inventory.hasInventory(owner) then return 0 end
		local stock = Inventory.storage(owner)
		return #stock.stacks + #stock.individuals
	end,
	stockSummary = function(owner: number): { [string]: number }
		local result: { [string]: number } = {}
		if not Inventory.hasInventory(owner) then return result end
		local stock = Inventory.storage(owner)
		for _, row in ipairs(stock.stacks) do result[row.itemId] = (result[row.itemId] or 0) + row.quantity end
		for _, row in ipairs(stock.individuals) do result[row.itemId] = (result[row.itemId] or 0) + 1 end
		return result
	end,
	moveStorage = Inventory.moveStorage,
	storedQuantity = function(owner: number, item: string): number
		return if Inventory.hasInventory(owner) then Inventory.storedQuantity(owner, item) else 0
	end,
	consumeStored = Inventory.consumeStored,
	care = function(owner: number, id: string, request: unknown, environment: string?, stock: HorseCare.Stock?)
		Care.act(owner, id, request, environment, stock)
	end,
	train = function(owner: number, id: string, activity: string, intensity: number, sequence: number, setting: string?): string
		return Training.start(owner, id, activity, intensity, sequence, setting).id
	end,
	breed = function(owner: number, sire: string, mare: string, sequence: number): string?
		return Breeding.attempt(owner, sire, mare, sequence).pregnancyId
	end,
	birth = function(owner: number, id: string): string return Breeding.birth(owner, id).id end,
	inspectHorse = function(owner: number, id: string)
		local row = assert(Registry.get(owner, id))
		local stage = Breeding.growth(owner, id).stage
		local phase = if row.profile.sex == "mare" then Breeding.cycle(owner, id).phase else nil
		local care = if Care.getBodyCondition(owner, id) ~= nil then Care.get(owner, id) else nil
		return {
			young = stage == "newborn" or stage == "foal",
			pregnant = phase == "pregnant" or phase == "due",
			training = Training.isActive(owner, id),
			needsCare = if care then care.vitals.health < 70 or not care.canWork or next(care.state.conditions) ~= nil else true,
		}
	end,
	worth = function(owner: number, id: string): number
		return if Economy.hasWallet(owner) then Economy.estimateHorse(owner, id) else 0
	end,
	reputation = Sports.reputation,
	finance = function(owner: number)
		if not Economy.hasWallet(owner) then return { balance = 0, income = 0, expenses = 0 } end
		local income, expenses = 0, 0
		for _, row in ipairs(Economy.history(owner)) do
			if row.actor ~= owner then income += row.amount - row.fee
			elseif row.kind == "credit" or row.kind == "item_sell" then income += row.amount
			else expenses += row.amount end
		end
		return { balance = Economy.balance(owner), income = income, expenses = expenses }
	end,
})
