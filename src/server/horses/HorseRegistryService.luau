--!strict

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BreedCatalog = require(ReplicatedStorage.EquestrianShared.catalog.BreedCatalog)
local HorseRegistry = require(script.Parent.HorseRegistry)

local Capacity = require(script.Parent.Parent.properties.CapacityService)

return HorseRegistry.new({
	capacity = Capacity,
	generateId = function(): string
		return HttpService:GenerateGUID(false)
	end,
	now = function(): number return os.time() end,
	hasBreed = function(breedId: string): boolean
		return BreedCatalog.get(breedId) ~= nil
	end,
})
