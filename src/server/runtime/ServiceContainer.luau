--!strict

local HttpService = game:GetService("HttpService")
local Registry = require(script.Parent.Parent.horses.HorseRegistryService)
local Inventory = require(script.Parent.Parent.inventory.InventoryService)
local Care = require(script.Parent.Parent.care.HorseCareService)
local Breeding = require(script.Parent.Parent.breeding.BreedingService)
local Training = require(script.Parent.Parent.training.TrainingService)
local Economy = require(script.Parent.Parent.economy.EconomyService)
local Property = require(script.Parent.Parent.properties.PropertyService)
local Wild = require(script.Parent.Parent.exploration.WildEncounters)
local Capture = require(script.Parent.Parent.exploration.CaptureService)
local Competition = require(script.Parent.Parent.competitions.CompetitionService)
local Interface = require(script.Parent.Parent.interface.InterfaceService)
local Model = require(game:GetService("ReplicatedStorage").EquestrianShared.interface.InterfaceModel)
local WorldSnapshots = require(script.Parent.Parent.persistence.WorldSnapshots)
local WorldSession = require(script.Parent.Parent.persistence.WorldSession)
local Gateway = require(script.Parent.RemoteGateway)
local Actions = require(script.Parent.PlayerActions)
local Visual = require(script.Parent.Parent.mount.VisualService)

local function makeDriver()
	local wild = Capture.new({
		access = function() return false end,
		presence = function() return nil end,
	}, Wild.defaults("world_1", 72151))
	local competitions = Competition.new({
		organizer = function() return false end,
		performance = function() error("telemetria de prova indisponível") end,
	})
	local snapshots = WorldSnapshots.new({
		registry = Registry.snapshot, loadRegistry = Registry.restore,
		horses = function()
			local result: { { read id: string, read owner: number } } = {}
			for _, horse in ipairs(Registry.snapshot().horses) do table.insert(result, { id = horse.id, owner = horse.ownerUserId }) end
			return result
		end,
		inventory = Inventory.snapshot, loadInventory = Inventory.restore,
		breeding = Breeding.snapshot, loadBreeding = Breeding.restore,
		care = function(owner: number, id: string): unknown?
			return if Care.getBodyCondition(owner, id) ~= nil then Care.snapshot(owner, id) else nil
		end,
		loadCare = function(owner: number, id: string, data: unknown) Care.restore(owner, id, data) end,
		training = Training.snapshot, loadTraining = Training.restore,
		economy = Economy.snapshot, loadEconomy = Economy.restore,
		capture = wild.snapshot, loadCapture = function(data: unknown) wild.restore(data) end,
		property = function(owner: number) return Property.snapshot(owner, owner) end,
		loadProperty = function(owner: number, data: unknown)
			assert(Economy.hasWallet(owner), "carteira ausente no perfil")
			Property.restore(owner, data)
		end,
		competitions = competitions.snapshot,
		loadCompetitions = function(data: unknown) competitions.restore(data) end,
	})
	local function grant(owner: number)
		assert(not Economy.hasWallet(owner) and not Inventory.hasInventory(owner) and not Property.findId(owner)
			and #Registry.list(owner) == 0, "concessão já iniciada")
		Economy.createWallet(owner)
		Inventory.create(owner, 20)
		Property.grant(owner, "Haras inicial", "sitio", "campos")
		for _, sex in ipairs({ "mare" :: "mare" | "stallion", "stallion" :: "mare" | "stallion" }) do
			local horse = Registry.create(owner, {
				name = if sex == "mare" then "Aurora" else "Ventania", breedId = "mangalarga_marchador",
				sex = sex, bornAt = math.max(0, os.time() - 1100 * 86400), coatId = "castanho",
				markings = {}, heightCm = 150, weightKg = 430, temperamentId = "calmo",
				attributes = { speed = 28, endurance = 32, agility = 29 },
			})
			Breeding.enroll(owner, horse.id)
			Care.create(owner, horse.id)
			Property.allocate(owner, horse.id, "initial_baia")
		end
	end
	return {
		restore = snapshots.restore, snapshot = snapshots.snapshot, grant = grant,
		recover = function(owner: number)
			assert(Economy.hasWallet(owner) and Inventory.hasInventory(owner) and Property.findId(owner), "perfil parcial")
			for _, horse in ipairs(Registry.list(owner)) do
				if Care.getBodyCondition(owner, horse.id) ~= nil then Care.advance(owner, horse.id) end
			end
		end,
	}, wild.disconnect, competitions
end

local function new(storage: WorldSession.Storage, persistent: boolean, log: (string, string) -> ())
	local driver, disconnect, competitions = makeDriver()
	local random = Random.new()
	local visual = Visual.new(competitions.hasActiveEntrant)
	local session = WorldSession.new(storage, driver, {
		key = "world_v1", session = HttpService:GenerateGUID(false),
		server = if game.JobId ~= "" then game.JobId else HttpService:GenerateGUID(false),
		leaseSeconds = 120, autosaveSeconds = 35, attempts = 4,
		now = function(): number return os.time() end,
		sleep = function(seconds: number) task.wait(seconds) end,
		jitter = function(): number return random:NextNumber() end,
		log = log,
	})
	local view = Interface.new({
		storage = if persistent then "test" else "memory",
		revisionFor = session.revision,
		visualFor = function(owner, id)
			local horse = visual.horseFor(owner, id)
			if not horse then return {} end
			local fields: { Model.Field } = {
				{ label = "Modelo 3D", value = if horse.modelStatus == "ready" then "Aprovado para integração" else "Aguardando ativo compatível" },
				{ label = "Contexto", value = horse.context },
			}
			if horse.appearance then table.insert(fields, { label = "Pelagem registrada", value = horse.appearance.coat }) end
			for _, equipment in ipairs(horse.equipment) do
				table.insert(fields, { label = "Equipamento autorizado", value = equipment.itemId })
			end
			return fields
		end,
		allowsAction = function(_owner, action)
			if not Gateway.supports(action.kind) then return false end
			if action.kind == "train" then return action.reference ~= nil and Actions.workOnGround(action.reference) end
			return true
		end,
		eventsFor = function()
			local events: { Interface.Event } = {}
			for _, entry in ipairs(competitions.browse(nil, nil)) do
				local def = entry.definition
				local results: { Model.Field } = {}
				for i, standing in ipairs(entry.results) do
					if i > 20 then break end
					table.insert(results, { label = "Posição " .. tostring(standing.place or "—"),
						value = string.format("%.2f pontos · %d SEL", standing.score.total / 100, standing.award) })
				end
				table.insert(events, {
					id = def.id, name = def.name, discipline = def.mode, category = def.category.tier,
					phase = entry.state, fee = def.fee, enrolled = entry.entrants, maximum = def.maximum,
					starts = def.starts, canEnter = false, canWithdraw = false, results = results,
				})
			end
			return events
		end,
		sportsForHorse = function(owner: number, id: string)
			if not Registry.get(owner, id) then return {} end
			local result = {}
			for i, entry in ipairs(competitions.historyHorse(id)) do
				if i > 18 then break end
				table.insert(result, { label = entry.mode, value = string.format("%.2f pontos", entry.result.score.total / 100) })
			end
			for i, entry in ipairs(competitions.horseTitles(id)) do
				if i > 5 then break end
				table.insert(result, { label = "Título", value = entry.title .. " · " .. entry.season })
			end
			return result
		end,
	})
	return {
		session = session, read = view.read, apply = Actions.apply,
		resetMount = visual.mounts.invalidateRider,
		disconnect = disconnect,
		sweepMounts = visual.mounts.tick,
	}
end

return table.freeze({ new = new })
