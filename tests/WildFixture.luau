--!strict

local EconomyFixture = require("./EconomyFixture")
local BreedCatalog = require("../src/shared/catalog/BreedCatalog")
local Genetics = require("../src/server/breeding/Genetics")
local RegionCatalog = require("../src/server/exploration/RegionCatalog")
local WildEncounters = require("../src/server/exploration/WildEncounters")
local CaptureAcquisition = require("../src/server/exploration/CaptureAcquisition")
local Rules = require("../src/server/economy/MarketRules")
local Capacity = require("../src/server/properties/PlantelCapacity")

local function new(options: WildEncounters.Config?, saved: { read game: typeof(EconomyFixture.new().save()), read wild: unknown }?, at: number?, plantel: typeof(Capacity.new())?)
	local f = EconomyFixture.new(nil, nil, if saved then saved.game else nil, at, plantel)
	local config = options or WildEncounters.defaults("teste", 245)
	local input = { distance = 4, visible = true, present = true, access = true, permit = false,
		limit = 8, fail = "", hook = nil :: (() -> ())? }
	local tools: { [number]: string } = {}
	for _, actor in ipairs({ f.seller, f.buyer, f.other }) do
		if not saved then
			f.economy.createWallet(actor)
			f.inventory.add(actor, "feno", 12)
			f.inventory.add(actor, "cabresto_corda", 1)
		end
		for _, instance in ipairs(f.inventory.list(actor).individuals) do
			if instance.itemId == "cabresto_corda" then tools[actor] = instance.id end
		end
	end

	local acquisition = CaptureAcquisition.new({
		get = f.registry.getCapture,
		register = function(actor, origin, profile, vitals)
			assert(input.fail ~= "before", "falha antes do registro")
			if input.hook then input.hook() end
			local registered = f.registry.createCaptured(actor, origin, profile, vitals)
			assert(input.fail ~= "after_registry", "falha após registro")
			return registered
		end,
		genetics = f.breeding.getGenetics,
		enroll = function(actor: number, id: string, genome: Genetics.Genome)
			f.breeding.enroll(actor, id, genome)
		end,
		sameGenome = Genetics.same,
		hasCare = function(actor, id) return f.care.getBodyCondition(actor, id) ~= nil end,
		startCare = function(actor, id) f.care.create(actor, id) end,
	})

	local function buildWild()
		return WildEncounters.new({
			now = function() return f.clock.at end,
			region = RegionCatalog.get,
			genetics = Genetics,
			allowsCoat = BreedCatalog.allowsBreedingCoat,
			access = function(_, _, gated) return input.access and (not gated or input.permit) end,
			presence = function()
				return { distance = input.distance, visible = input.visible, present = input.present }
			end,
			hasHalter = function(actor, id)
				local instance = f.inventory.getIndividual(actor, id)
				return instance ~= nil and instance.itemId == "cabresto_corda"
			end,
			foodReceipt = f.inventory.captureFoodReceipt,
			consumeFood = function(actor, item, receipt)
				assert(input.fail ~= "before_food", "falha antes de consumir")
				f.inventory.consumeCaptureFood(actor, item, receipt)
				assert(input.fail ~= "after_food", "falha após consumir")
			end,
			hasCapacity = function(actor, id)
				return #f.registry.list(actor) < input.limit and f.registry.canAcquire(actor, "capture", id)
			end,
			reserveCapacity = function(actor, id) f.registry.reserveCapacity(actor, "capture", id) end,
			retainCapacity = function(actor, id) f.registry.retainCapacity(actor, "capture", id) end,
			releaseCapacity = function(actor, id) f.registry.releaseCapacity(actor, "capture", id) end,
			claim = function(id)
				local h = f.registry.getCapture(id)
				local origin = if h then h.captureOrigin else nil
				return if h and origin then { owner = origin.originalOwner, at = origin.acquiredAt,
					region = origin.region, horseId = h.id } else nil
			end,
			claims = function()
				local claims: { [string]: WildEncounters.Claim } = {}
				for _, horse in ipairs(f.registry.snapshot().horses) do
					local o = horse.captureOrigin
					if o then claims[o.id] = { horseId = horse.id, at = o.acquiredAt, region = o.region, owner = o.originalOwner } end
				end
				return claims
			end,
			acquire = function(id, region, animal, intent)
				local claim = acquisition.acquire(id, region, animal, intent)
				assert(input.fail ~= "after_all", "falha após aquisição")
				return claim
			end,
		}, config)
	end
	local wild = buildWild()
	if saved then wild.restore(saved.wild) end

	local function save()
		return { game = f.save(), wild = wild.snapshot() }
	end

	local function sellWindow(id: string): boolean
		local origin = assert(f.registry.getCapture(id)).captureOrigin
		return origin ~= nil and Rules.canSellCapture(origin.acquiredAt, f.clock.at)
	end

	return { wild = wild, f = f, input = input, tools = tools, config = config, save = save,
		buildWild = buildWild, sellWindow = sellWindow }
end

local function prepare(t: typeof(new()), actor: number, id: string, useFood: boolean?): WildEncounters.View<Genetics.Genome>
	local current = t.wild.begin(actor, id)
	local function step(request: { [string]: string })
		t.f.clock.at += t.config.cooldown
		current = t.wild.action(actor, id, current.lease, current.sequence + 1, request)
	end
	step({ kind = "observe" })
	while current.fear > 38 do step({ kind = "wait" }) end
	step({ kind = "approach" })
	step({ kind = "approach" })
	step({ kind = "calm" })
	step({ kind = "calm" })
	if useFood ~= false then
		for _ = 1, t.config.maxFeeds do step({ kind = "feed", itemId = "feno" }) end
	end
	while current.trust < 36 do step({ kind = "calm" }) end
	step({ kind = "start_taming" })
	for _ = 1, t.config.familiarizations do step({ kind = "familiarize" }) end
	while current.trust < t.config.trustTarget do step({ kind = "familiarize" }) end
	step({ kind = "halter", instanceId = t.tools[actor] })
	t.f.clock.at = math.max(t.f.clock.at + t.config.cooldown, assert(current.tamingAt) + t.config.tamingSeconds)
	return current
end

return table.freeze({ new = new, prepare = prepare })
