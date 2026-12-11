--!strict

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ItemCatalog = require(ReplicatedStorage.EquestrianShared.catalog.ItemCatalog)
local HorseRegistryService = require(script.Parent.Parent.horses.HorseRegistryService)
local Inventory = require(script.Parent.Inventory)

return Inventory.new({
	catalogVersion = ItemCatalog.version,
	getItem = ItemCatalog.get,
	generateId = function(): string
		return HttpService:GenerateGUID(false)
	end,
	getHorseBreed = function(ownerUserId: number, horseId: string): string?
		local horse = HorseRegistryService.get(ownerUserId, horseId)
		return if horse then horse.profile.breedId else nil
	end,
})
