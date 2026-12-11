--!strict

local HorseRegistryService = require(script.Parent.Parent.horses.HorseRegistryService)
local HorseCareService = require(script.Parent.Parent.care.HorseCareService)
local BreedingService = require(script.Parent.Parent.breeding.BreedingService)
local InventoryService = require(script.Parent.Parent.inventory.InventoryService)
local HorseTraining = require(script.Parent.HorseTraining)

local saddleSavings: { [string]: number? } = { sela_trilha = 1, sela_marchador = 2 }

return HorseTraining.new({
	now = function(): number return os.time() end,
	get = HorseRegistryService.get,
	historicalOwner = function(owner: number, id: string): boolean
		return HorseRegistryService.historical(owner, id) ~= nil
	end,
	growth = BreedingService.growth,
	potential = function(owner: number, id: string): { [string]: number }?
		local genetics = BreedingService.getGenetics(owner, id)
		return if genetics then genetics.genome.potential else nil
	end,
	readiness = HorseCareService.previewTraining,
	applyTraining = HorseCareService.applyTraining,
	equipmentBonus = function(owner: number, id: string): number
		if not InventoryService.hasInventory(owner) then
			return 0
		end
		local saddle = InventoryService.getHorseEquipment(owner, id).saddle
		return if saddle and (saddle.durability or 0) > 0 then saddleSavings[saddle.itemId] or 0 else 0
	end,
})
