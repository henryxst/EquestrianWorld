--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Breeds = require(ReplicatedStorage.EquestrianShared.catalog.BreedCatalog)
local Registry = require(script.Parent.Parent.horses.HorseRegistryService)
local Care = require(script.Parent.Parent.care.HorseCareService)
local Breeding = require(script.Parent.Parent.breeding.BreedingService)
local Training = require(script.Parent.Parent.training.TrainingService)
local Economy = require(script.Parent.Parent.economy.EconomyService)
local Inventory = require(script.Parent.Parent.inventory.InventoryService)
local Properties = require(script.Parent.Parent.properties.PropertyService)
local Regions = require(script.Parent.Parent.exploration.RegionCatalog)
local Competitions = require(script.Parent.Competitions)
local Catalog = require(script.Parent.CompetitionCatalog)
local Projections = require(script.Parent.CompetitionProjections)

type Config = {
	read organizer: (number) -> boolean,
	read performance: (string, number, string, string) -> Catalog.Performance,
}

local function new(config: Config)
	local competition = Competitions.new({
		now = function(): number return os.time() end,
		organizer = config.organizer,
		region = function(id: string): boolean return Regions.get(id) ~= nil end,
		breed = function(id: string): boolean return Breeds.get(id) ~= nil end,
		property = Properties.findId,
		horse = function(owner: number, id: string): Catalog.Horse?
			local horse = Registry.get(owner, id)
			if not horse or Care.getBodyCondition(owner, id) == nil then return nil end
			local at = os.time()
			local r, growth, trained = Care.previewTraining(owner, id, at), Breeding.growth(owner, id), Training.projection(owner, id)
			local sample = Breeding.getGenetics(owner, id)
			local equipment = if Inventory.hasInventory(owner) then Inventory.getHorseEquipment(owner, id) else nil
			local saddle = if equipment then equipment.saddle else nil
			local breeder = if horse.birthId then (if horse.pastOwners then horse.pastOwners[1] or owner else owner) else nil
			return {
				breed = horse.profile.breedId, sex = horse.profile.sex, age = growth.ageSeconds, stage = growth.stage,
				maturity = growth.development, experience = horse.state.experience, level = trained.progress.level, rideable = growth.canRide,
				equipped = saddle ~= nil and (saddle.durability == nil or saddle.durability > 0),
				busy = trained.active ~= nil or trained.recoveryUntil > at,
				readiness = r, skills = trained.attributes, specialties = trained.specialties,
				genetics = if sample then sample.genome.potential else {}, breeder = breeder,
				horseProperty = if breeder then Properties.findId(breeder) else nil,
				ownership = horse.lastTrade or "original",
			}
		end,
		performance = config.performance,
		pay = function(owner: number, request: string, kind: string, amount: number)
			if kind == "entry" then Economy.debit(owner, request, "competition_entry", amount)
			else Economy.credit(owner, request, if kind == "refund" then "competition_refund" else "competitions", request, amount) end
		end,
		receipt = Economy.hasCompetitionPayment,
		effort = function(_owner: number, id: string, event: string, energy: number, fatigue: number)
			local horse = assert(Registry.find(id), "cavalo do resultado ausente")
			Care.applyCompetition(horse.ownerUserId, id, event, energy, fatigue)
		end,
	})
	Projections.bind(competition)
	return competition
end

return table.freeze({ new = new })
