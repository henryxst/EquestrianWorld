--!strict

local Fixture = require("./PropertyFixture")
local Catalog = require("../src/server/competitions/CompetitionCatalog")
local Competitions = require("../src/server/competitions/Competitions")
local Breeds = require("../src/shared/catalog/BreedCatalog")
local Regions = require("../src/server/exploration/RegionCatalog")
local MarketRules = require("../src/server/economy/MarketRules")

type Game = typeof(Fixture.new().save())
type Saved = { game: Game, sports: unknown, extra: string }

local ADMIN = 99
local function new(previous: Saved?, deferProperties: boolean?)
	local world = Fixture.new(nil, if previous then previous.game else nil)
	local f = world.f
	local second = "brisa"
	local extra = if previous then previous.extra else f.registry.create(f.other, assert(f.registry.get(f.seller, f.mare)).profile).id
	if not previous then
		f.care.create(f.other, extra)
		f.breeding.enroll(f.other, extra)
		if not deferProperties then
			for _, owner in ipairs({ f.seller, f.buyer, f.other }) do world.grant(owner) end
		end
		for owner, horse in pairs({ [f.seller] = f.mare, [f.buyer] = second, [f.other] = extra }) do
			local item = f.inventory.add(owner, "sela_trilha", 1)[1]
			f.inventory.equipHorse(owner, horse, item)
		end
	end
	local options = {
		samples = {} :: { [string]: (Catalog.Horse) -> Catalog.Horse },
		performances = {} :: { [number]: Catalog.Performance },
		failKind = "", failOwner = 0, after = false, effortFails = false,
		prePayment = nil :: (() -> ())?, calls = 0,
	}

	local function findHorse(owner: number, id: string): Catalog.Horse?
		local horse = f.registry.get(owner, id)
		if not horse or f.care.getBodyCondition(owner, id) == nil then return nil end
		local growth, training = f.breeding.growth(owner, id), f.training.projection(owner, id)
		local genome = f.breeding.getGenetics(owner, id)
		local saddle = f.inventory.getHorseEquipment(owner, id).saddle
		local breeder = if horse.birthId then ((horse.pastOwners and horse.pastOwners[1]) or owner) else nil
		local sample: Catalog.Horse = {
			breed = horse.profile.breedId, sex = horse.profile.sex, age = growth.ageSeconds, stage = growth.stage,
			maturity = growth.development, experience = horse.state.experience, level = training.progress.level, rideable = growth.canRide,
			equipped = saddle ~= nil and (saddle.durability == nil or saddle.durability > 0),
			busy = training.active ~= nil or training.recoveryUntil > f.clock.at,
			readiness = f.care.previewTraining(owner, id, f.clock.at),
			skills = training.attributes, specialties = training.specialties,
			genetics = if genome then genome.genome.potential else {}, breeder = breeder,
			horseProperty = if breeder then world.property.findId(breeder) else nil, ownership = horse.lastTrade or "original",
		}
		local adjust = options.samples[id]
		return if adjust then adjust(sample) else sample
	end

	local normal: Catalog.Performance = { precision = 70, pace = 65, transitions = 60, faults = 0,
		simulatedMs = 18500, abandoned = false }
	local api = Competitions.new({
		now = function() return f.clock.at end,
		organizer = function(owner) return owner == ADMIN end,
		region = function(region) return Regions.get(region) ~= nil end,
		breed = function(id) return Breeds.get(id) ~= nil end,
		property = world.property.findId,
		horse = findHorse,
		performance = function(_, owner)
			options.calls += 1
			return options.performances[owner] or normal
		end,
		pay = function(owner, request, kind, amount)
			local fail = kind == options.failKind and (options.failOwner == 0 or owner == options.failOwner)
			if options.prePayment then options.prePayment() end
			assert(not fail or options.after, "falha antes de confirmar")
			if kind == "entry" then f.economy.debit(owner, request, "competition_entry", amount)
			else f.economy.credit(owner, request, if kind == "refund" then "competition_refund" else "competitions", request, amount) end
			assert(not fail, "falha após confirmar")
		end,
		receipt = f.economy.hasCompetitionPayment,
		effort = function(_, id, event, energy, fatigue)
			local horse = assert(f.registry.find(id))
			f.care.applyCompetition(horse.ownerUserId, id, event, energy, fatigue)
			assert(not options.effortFails, "falha após esforço")
		end,
	})
	if previous then api.restore(previous.sports) end

	local function draft(id: string, mode: string?, opening: number?)
		local start = opening or f.clock.at
		return { id = id, name = "Copa Aurora", mode = mode or "marcha_picada", region = "campos",
			category = { tier = "iniciante", minAge = 100 },
			opens = start, closes = start + 3, prepares = start + 5, starts = start + 7, ends = start + 13,
			minimum = 2, maximum = 3, fee = 100, payoutPercent = 75 }
	end

	local function participants(eventId: string)
		api.enter(f.seller, eventId, f.mare)
		api.enter(f.buyer, eventId, second)
	end

	local function finish(d: Competitions.Definition)
		f.clock.at = d.starts
		api.begin(ADMIN, d.id)
		f.clock.at = d.ends
		api.assess(ADMIN, d.id)
		return api.finalize(ADMIN, d.id)
	end

	local function save(): Saved return { game = world.save(), sports = api.snapshot(), extra = extra } end

	local function estimate(id: string): number
		return MarketRules.estimate({
			breedId = "mangalarga_marchador", stage = "adult", coatId = "castanho", health = 100, bodyCondition = 100,
			fitness = 50, trust = 70, experience = 0, level = 1, gait = 0, specialty = 0, potential = 50,
			knownAncestors = 0, temperamentId = "calmo", reproductive = false, competitionBonus = api.valueBonus(id),
		})
	end

	return { api = api, f = f, admin = ADMIN, options = options, world = world, second = second, extra = extra,
		findHorse = findHorse, draft = draft, participants = participants, finish = finish, estimate = estimate, save = save,
		normal = normal }
end

return table.freeze({ new = new })
