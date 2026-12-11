--!strict

local HorseRegistry = require("../src/server/horses/HorseRegistry")
local HorseCare = require("../src/server/care/HorseCare")
local Breeding = require("../src/server/breeding/Breeding")
local Genetics = require("../src/server/breeding/Genetics")
local Inventory = require("../src/server/inventory/Inventory")
local ItemCatalog = require("../src/shared/catalog/ItemCatalog")
local HorseTraining = require("../src/server/training/HorseTraining")

local OWNER, OTHER = 42, 77
local START = 4_320_100

local function new(options: HorseTraining.Config?, seed: number?, bornAt: number?, breed: string?,
	savedHorses: HorseRegistry.Snapshot?, savedCare: HorseCare.Snapshot?, at: number?)
	local time = { now = at or START, fail = false }
	local nextId, nextItem = 0, 0
	local horseRegistry = HorseRegistry.new({
		generateId = function()
			nextId += 1
			return if nextId == 1 then "aurora" else "brisa"
		end,
		now = function() return time.now end,
		hasBreed = function(id) return id == "mangalarga_marchador" or id == "teste" end,
	}, savedHorses)
	local horseId = "aurora"
	if not savedHorses then
		local function profile(): HorseRegistry.HorseProfile
			return {
				name = "Égua de teste", breedId = breed or "mangalarga_marchador", sex = "mare",
				bornAt = bornAt or START - 350_000, coatId = "castanho", markings = {},
				heightCm = 150, weightKg = 430, temperamentId = "atento",
				attributes = { speed = 30, endurance = 30, agility = 30 },
			}
		end
		horseRegistry.create(OWNER, profile())
		horseRegistry.create(OTHER, profile())
	end
	local inventory = Inventory.new({
		catalogVersion = ItemCatalog.version, getItem = ItemCatalog.get,
		generateId = function()
			nextItem += 1
			return "item_" .. nextItem
		end,
		getHorseBreed = function(owner, id)
			local horse = horseRegistry.get(owner, id)
			return if horse then horse.profile.breedId else nil
		end,
	})
	local care = HorseCare.new({
		now = function() return time.now end,
		random = function() return 0 end,
		getHorse = horseRegistry.get, commitCareVitals = horseRegistry.commitCareVitals,
		commitTraining = horseRegistry.commitTraining,
		has = inventory.has, remove = inventory.remove, getIndividual = inventory.getIndividual,
	})
	if savedCare then care.restore(OWNER, horseId, savedCare) else care.create(OWNER, horseId) end
	local breeding = Breeding.new({
		now = function() return time.now end, random = function() return 0.5 end,
		generateId = function() return "fixture" end,
		get = horseRegistry.get, getBirth = horseRegistry.getBirth, createFoal = horseRegistry.createFoal,
		listIds = function(owner)
			local result: { string } = {}
			for _, horse in ipairs(horseRegistry.list(owner)) do table.insert(result, horse.id) end
			return result
		end,
		getBodyCondition = care.getBodyCondition,
		allowsCoat = function(_, coat) return coat == "castanho" end, genetics = Genetics,
	})
	if seed then
		local genome = Genetics.founder("castanho", 150, 430)
		local potential = table.clone(genome.potential)
		for key in pairs(potential) do
			if key ~= "heightCm" and key ~= "weightKg" then potential[key] = seed end
		end
		breeding.enroll(OWNER, horseId, { extension = genome.extension, agouti = genome.agouti, potential = potential })
	else
		breeding.enroll(OWNER, horseId)
	end
	local function buildTraining()
		return HorseTraining.new({
			now = function() return time.now end, get = horseRegistry.get, growth = breeding.growth,
			potential = function(owner, id)
				local genetic = breeding.getGenetics(owner, id)
				return if genetic then genetic.genome.potential else nil
			end,
			readiness = care.previewTraining,
			applyTraining = function(owner, id, instant, setting, load, previous, sequence, gain)
				assert(not time.fail, "interrupção simulada")
				care.applyTraining(owner, id, instant, setting, load, previous, sequence, gain)
			end,
			equipmentBonus = function(owner, id)
				if not inventory.hasInventory(owner) then return 0 end
				local saddle = inventory.getHorseEquipment(owner, id).saddle
				return if saddle and saddle.itemId == "sela_marchador" then 2 else 0
			end,
		}, options)
	end

	local function careAction(kind: string, extra: { [string]: any }?)
		local request: { [string]: any } = table.clone(extra or {})
		request.kind = kind
		request.sequence = care.get(OWNER, horseId).state.actionSequence + 1
		return care.act(OWNER, horseId, request)
	end

	return { owner = OWNER, other = OTHER, id = horseId, time = time, horses = horseRegistry,
		care = care, inventory = inventory, breeding = breeding, training = buildTraining(),
		buildTraining = buildTraining, careAction = careAction }
end

return table.freeze({ new = new, START = START })
