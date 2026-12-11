--!strict

local HorseRegistryService = require(script.Parent.Parent.horses.HorseRegistryService)
local InventoryService = require(script.Parent.Parent.inventory.InventoryService)
local HorseCare = require(script.Parent.HorseCare)

local random = Random.new()

return HorseCare.new({
	now = function(): number return os.time() end,
	random = function(): number
		return random:NextNumber()
	end,
	getHorse = HorseRegistryService.get,
	commitCareVitals = HorseRegistryService.commitCareVitals,
	commitTraining = HorseRegistryService.commitTraining,
	remove = InventoryService.remove,
	has = InventoryService.has,
	getIndividual = InventoryService.getIndividual,
})
