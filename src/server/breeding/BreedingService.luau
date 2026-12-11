--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local HorseRegistryService = require(script.Parent.Parent.horses.HorseRegistryService)
local HorseCareService = require(script.Parent.Parent.care.HorseCareService)
local BreedCatalog = require(ReplicatedStorage.EquestrianShared.catalog.BreedCatalog)
local Genetics = require(script.Parent.Genetics)
local Breeding = require(script.Parent.Breeding)

local random = Random.new()

return Breeding.new({
	now = function(): number return os.time() end,
	random = function(): number return random:NextNumber() end,
	generateId = function(): string return HttpService:GenerateGUID(false) end,
	get = HorseRegistryService.get,
	find = HorseRegistryService.find,
	historical = HorseRegistryService.historical,
	historicalBirth = HorseRegistryService.historicalBirth,
	listIds = function(owner: number): { string }
		local ids: { string } = {}
		for _, horse in ipairs(HorseRegistryService.list(owner)) do table.insert(ids, horse.id) end
		return ids
	end,
	getBirth = HorseRegistryService.getBirth,
	createFoal = HorseRegistryService.createFoal,
	canReserveBirth = function(owner: number): boolean return HorseRegistryService.canAcquire(owner) end,
	reserveBirth = function(owner: number, id: string) HorseRegistryService.reserveCapacity(owner, "birth", id) end,
	retainBirth = function(owner: number, id: string) HorseRegistryService.retainCapacity(owner, "birth", id) end,
	getBodyCondition = HorseCareService.getBodyCondition,
	allowsCoat = BreedCatalog.allowsBreedingCoat,
	genetics = Genetics,
})
