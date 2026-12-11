--!strict

local WildFixture = require("./WildFixture")
local PlantelCapacity = require("../src/server/properties/PlantelCapacity")
local PropertyCatalog = require("../src/server/properties/PropertyCatalog")
local PropertyManagement = require("../src/server/properties/PropertyManagement")
local HorseCare = require("../src/server/care/HorseCare")

type Saved = {
	read at: number,
	read world: typeof(WildFixture.new().save()),
	read properties: { [number]: unknown },
}

local function new(options: PropertyManagement.Config?, saved: Saved?, at: number?)
	local capacity = PlantelCapacity.new()
	local world = WildFixture.new(nil, if saved then saved.world else nil, at or (if saved then saved.at else nil), capacity)
	local f = world.f
	local fault = { mode = "", duringPay = nil :: (() -> ())? }

	local function newProperty()
		return PropertyManagement.new({
			now = function() return f.clock.at end,
			capacity = capacity,
			horseIds = function(owner: number): { string }
				local result: { string } = {}
				for _, horse in ipairs(f.registry.list(owner)) do table.insert(result, horse.id) end
				return result
			end,
			ownership = function(owner, id)
				local horse = f.registry.get(owner, id)
				return if horse then horse.lastTrade or "original" else nil
			end,
			fulfilled = function(owner, kind, reference)
				if kind == "birth" then return f.registry.historicalBirth(owner, reference) ~= nil end
				if kind == "capture" then
					local horse = f.registry.getCapture(reference)
					local origin = if horse then horse.captureOrigin else nil
					return origin ~= nil and origin.originalOwner == owner
				end
				for _, horse in ipairs(f.registry.list(owner)) do
					if horse.lastTrade == reference then return true end
				end
				return false
			end,
			facility = PropertyCatalog.getFacility,
			catalog = PropertyCatalog.facilities,
			propertyType = function(kind) return PropertyCatalog.propertyTypes[kind] end,
			region = function(id) return PropertyCatalog.regions[id] == true end,
			fitsTraining = PropertyCatalog.fitsTraining,
			pay = function(owner, request, reason, amount, reference)
				assert(fault.mode ~= "before", "falha de pagamento simulada")
				if fault.duringPay then fault.duringPay() end
				f.economy.debit(owner, request, reason, amount, reference)
				assert(fault.mode ~= "after", "falha após pagamento simulada")
			end,
			payments = function(owner: number): { [string]: PropertyManagement.Payment }
				local result: { [string]: PropertyManagement.Payment } = {}
				for key, receipt in pairs(f.economy.propertyPayments(owner)) do result[key] = receipt end
				return result
			end,
			warehouseUsage = function(owner)
				local stock = f.inventory.storage(owner)
				return #stock.stacks + #stock.individuals
			end,
			stockSummary = function(owner): { [string]: number }
				local result: { [string]: number } = {}
				local stock = f.inventory.storage(owner)
				for _, row in ipairs(stock.stacks) do result[row.itemId] = (result[row.itemId] or 0) + row.quantity end
				for _, row in ipairs(stock.individuals) do result[row.itemId] = (result[row.itemId] or 0) + 1 end
				return result
			end,
			moveStorage = f.inventory.moveStorage,
			storedQuantity = f.inventory.storedQuantity,
			consumeStored = f.inventory.consumeStored,
			care = function(owner: number, id: string, request: unknown, setting: string?, stock: HorseCare.Stock?)
				f.care.act(owner, id, request, setting, stock)
			end,
			train = function(owner, id, activity, intensity, sequence, setting)
				return f.training.start(owner, id, activity, intensity, sequence, setting).id
			end,
			breed = function(owner, sire, mare, sequence) return f.breeding.attempt(owner, sire, mare, sequence).pregnancyId end,
			birth = function(owner, id) return f.breeding.birth(owner, id).id end,
			inspectHorse = function(owner, id)
				local horse = assert(f.registry.get(owner, id))
				local stage = f.breeding.growth(owner, id).stage
				local cycle = if horse.profile.sex == "mare" then f.breeding.cycle(owner, id).phase else nil
				local care = if f.care.getBodyCondition(owner, id) then f.care.get(owner, id) else nil
				return {
					young = stage == "foal" or stage == "newborn",
					pregnant = cycle == "pregnant" or cycle == "due",
					training = f.training.isActive(owner, id),
					needsCare = not care or not care.canWork or next(care.state.conditions) ~= nil,
				}
			end,
			worth = f.economy.estimateHorse,
			finance = function(owner)
				local income, expenses = 0, 0
				for _, row in ipairs(f.economy.history(owner)) do
					if row.actor ~= owner then income += row.amount - row.fee
					elseif row.kind == "credit" or row.kind == "item_sell" then income += row.amount
					else expenses += row.amount end
				end
				return { balance = f.economy.balance(owner), income = income, expenses = expenses }
			end,
		}, options)
	end

	local property = newProperty()
	local granted: { [number]: boolean } = {}
	if saved then
		for owner, data in pairs(saved.properties) do
			property.restore(owner, data)
			granted[owner] = true
		end
	end

	local function grant(owner: number): string
		local result = property.grant(owner, "Haras de teste", "sitio", "campos")
		granted[owner] = true
		return result
	end

	local function save(): Saved
		local results: { [number]: unknown } = {}
		for owner in pairs(granted) do results[owner] = property.snapshot(owner, owner) end
		return { at = f.clock.at, world = world.save(), properties = results }
	end

	return { f = f, world = world, capacity = capacity, property = property, grant = grant, save = save,
		fault = fault, newProperty = newProperty }
end

return table.freeze({ new = new, prepareCapture = WildFixture.prepare })
