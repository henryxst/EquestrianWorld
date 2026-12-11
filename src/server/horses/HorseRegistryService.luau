--!strict

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BreedCatalog = require(ReplicatedStorage.EquestrianShared.catalog.BreedCatalog)
local HorseRegistry = require(script.Parent.HorseRegistry)

return HorseRegistry.new({
	generateId = function(): string
		return HttpService:GenerateGUID(false)
	end,
	now = os.time,
	hasBreed = function(breedId: string): boolean
		return BreedCatalog.get(breedId) ~= nil
	end,
})
