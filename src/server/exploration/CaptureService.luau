--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BreedCatalog = require(ReplicatedStorage.EquestrianShared.catalog.BreedCatalog)
local Registry = require(script.Parent.Parent.horses.HorseRegistryService)
local Inventory = require(script.Parent.Parent.inventory.InventoryService)
local Care = require(script.Parent.Parent.care.HorseCareService)
local Breeding = require(script.Parent.Parent.breeding.BreedingService)
local Genetics = require(script.Parent.Parent.breeding.Genetics)
local WildEncounters = require(script.Parent.WildEncounters)
local CaptureAcquisition = require(script.Parent.CaptureAcquisition)
local Regions = require(script.Parent.RegionCatalog)

type World = {
	read access: (number, string, boolean) -> boolean,
	read presence: (number, string, string) -> { read distance: number, read visible: boolean, read present: boolean }?,
	read capacity: ((number) -> boolean)?,
}

local function new(world: World, config: WildEncounters.Config)
	local acquisition = CaptureAcquisition.new({
		get = Registry.getCapture,
		register = Registry.createCaptured,
		genetics = Breeding.getGenetics,
		enroll = function(owner: number, id: string, genome: Genetics.Genome)
			Breeding.enroll(owner, id, genome)
		end,
		sameGenome = Genetics.same,
		hasCare = function(owner: number, id: string): boolean
			return Care.getBodyCondition(owner, id) ~= nil
		end,
		startCare = function(owner: number, id: string)
			Care.create(owner, id)
		end,
	})

	return WildEncounters.new({
		now = function(): number return os.time() end,
		region = Regions.get,
		genetics = Genetics,
		allowsCoat = BreedCatalog.allowsBreedingCoat,
		access = world.access,
		presence = world.presence,
		hasHalter = function(owner: number, instanceId: string): boolean
			if not Inventory.hasInventory(owner) then return false end
			local item = Inventory.getIndividual(owner, instanceId)
			return item ~= nil and item.itemId == "cabresto_corda"
		end,
		foodReceipt = function(owner: number, receipt: string): string?
			return if Inventory.hasInventory(owner) then Inventory.captureFoodReceipt(owner, receipt) else nil
		end,
		consumeFood = Inventory.consumeCaptureFood,
		hasCapacity = function(owner: number, id: string): boolean
			return (not world.capacity or world.capacity(owner)) and Registry.canAcquire(owner, "capture", id)
		end,
		reserveCapacity = function(owner: number, id: string) Registry.reserveCapacity(owner, "capture", id) end,
		retainCapacity = function(owner: number, id: string) Registry.retainCapacity(owner, "capture", id) end,
		releaseCapacity = function(owner: number, id: string) Registry.releaseCapacity(owner, "capture", id) end,
		claim = function(id: string): WildEncounters.Claim?
			local horse = Registry.getCapture(id)
			local origin = if horse then horse.captureOrigin else nil
			return if horse and origin then {
				owner = origin.originalOwner, region = origin.region, at = origin.acquiredAt, horseId = horse.id,
			} else nil
		end,
		claims = function(): { [string]: WildEncounters.Claim }
			local result: { [string]: WildEncounters.Claim } = {}
			for _, horse in ipairs(Registry.snapshot().horses) do
				local origin = horse.captureOrigin
				if origin then
					result[origin.id] = { owner = origin.originalOwner, region = origin.region,
						at = origin.acquiredAt, horseId = horse.id }
				end
			end
			return result
		end,
		acquire = acquisition.acquire,
	}, config)
end

return table.freeze({ new = new })
