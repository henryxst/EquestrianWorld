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
local PilotService = require(script.Parent.Parent.world.PilotService)
local Universe = require(script.Parent.Parent.universe.UniverseService)
local SharedUniverse=game:GetService("ReplicatedStorage").EquestrianShared.universe
local TravelState = require(SharedUniverse.TravelState)
local Places=require(SharedUniverse.WorldCatalog)
local Staff=require(script.Parent.Parent.living.StaffService)
local Visual = require(script.Parent.Parent.mount.VisualService)

local function makeDriver(pilot: PilotService.Pilot?, universe: Universe.Universe?, staff: Staff.Staff?)
	local wild = Capture.new({
		access = if pilot then pilot.access else function() return false end,
		presence = if pilot then pilot.presence else function() return nil end,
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
		pilot = if pilot then pilot.profiles.snapshot else nil,
		loadPilot = if pilot then pilot.profiles.restore else nil,
		staff=if staff then staff.snapshot else nil,loadStaff=if staff then staff.restore else nil,
		universe=if universe then universe.snapshot else nil,
		loadUniverse=if universe then universe.restore else nil,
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
	}, wild, competitions
end

local function new(storage: WorldSession.Storage, persistent: boolean, log: (string, string) -> (), pilot: PilotService.Pilot?, universe: Universe.Universe?)
	local staff=if universe then Staff.new(function(owner,id)
		return universe.world.id=="WORLD_HOME" and universe.travel.pending(owner)==nil
			and (not id or universe.travel.horseAt(id)=="WORLD_HOME")
	end,function(owner,id)
		return pilot~=nil and pilot.rides.rideFor(owner,id)~=nil
	end) else nil
	local driver, wild, competitions = makeDriver(pilot,universe,staff)
	local random = Random.new()
	local visual = Visual.new(competitions.hasActiveEntrant)
	local function claim(systems:unknown?,at:number):boolean
		if not universe or not universe.durable or systems==nil then return true end
		if type(systems)~="table" then return false end
		local world=(systems :: {[string]:unknown}).universe
		if world==nil then return true end
		if type(world)~="table" then return false end
		return TravelState.allowsWriter((world :: {[string]:unknown}).travel,universe.world.id,at)
	end
	local session = WorldSession.new(storage, driver, {claim=claim,
		key = "world_v1", session = HttpService:GenerateGUID(false),
		server = if game.JobId ~= "" then game.JobId else HttpService:GenerateGUID(false),
		leaseSeconds = 120, autosaveSeconds = 35, attempts = 4,
		now = function(): number return os.time() end,
		sleep = function(seconds: number) task.wait(seconds) end,
		jitter = function(): number return random:NextNumber() end,
		log = log,
	})
	local function captureAction(owner: number, request: { read kind: string, read target: string, read reference: string? }): (boolean, string?)
		if not pilot or not pilot.captureEnabled or not pilot.access(owner,"campos",true) then return false,"unavailable" end
		local ok = pcall(function()
			local row = assert(wild.get(request.target))
			if request.kind == "observe" and not row.reservedBy then row = wild.begin(owner,row.id) end
			if request.kind == "cancel_encounter" then wild.cancel(owner,row.id,row.lease)
			elseif request.kind == "capture_finish" then wild.finish(owner,row.id,row.lease,row.sequence+1)
			else
				local k = if request.kind=="capture_step" then request.reference else request.kind
				local raw: { [string]: unknown } = {kind=k}
				if k=="feed" then raw.itemId="feno" end
				if k=="halter" then
					for _, item in ipairs(Inventory.list(owner).individuals) do
						if item.itemId=="cabresto_corda" then raw.instanceId=item.id; break end
					end
				end
				wild.action(owner,row.id,row.lease,row.sequence+1,raw)
			end
		end)
		return ok,if ok then nil else "blocked"
	end
	local function sceneStep()
		if not pilot or not pilot.captureEnabled or session.phase()~="ready" then return end
		local rows: { {read id: string, read behavior: string} } = {}
		for _, row in ipairs(wild.list("campos")) do table.insert(rows,{id=row.id,behavior=row.behavior}) end
		if #rows < 2 then
			local ok, row = pcall(wild.spawn,"campos")
			if ok then table.insert(rows,{id=row.id,behavior=row.behavior}) end
		end
		local keep: { [string]: boolean } = {}
		for i,row in ipairs(rows) do
			pilot.showWild(row.id,row.behavior,i,os.time())
			keep[row.id] = true
		end
		pilot.sweepWild(keep)
	end
	local view = Interface.new({
		staffRead=if staff then staff.read else nil,
		universeRead=if universe then universe.read else nil,
		locationFor=if universe then function(id) return assert(Places.get(universe.travel.horseAt(id))).name end else nil,
		pilot = pilot ~= nil,
		captureEnabled = pilot ~= nil and pilot.captureEnabled,
		encounterFor = function(owner, id)
			if not pilot or not id or not pilot.access(owner,"campos",true) then return nil end
			local ok,row = pcall(wild.get,id)
			if not ok or not row then return nil end
			local reserved = row.reservedBy == owner
			return {id=id,region=row.region,behavior=row.behavior,status=row.status,fear=row.fear,trust=row.trust,
				canObserve=not row.reservedBy or reserved,canApproach=reserved,canCancel=reserved}
		end,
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
			if not Gateway.supports(action.kind,pilot~=nil,pilot~=nil and pilot.captureEnabled,universe~=nil) then return false end
			if action.kind == "train" then return action.reference ~= nil and (Actions.workOnGround(action.reference)
				or (pilot ~= nil and pilot.mountedActivities[action.reference]==true)) end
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
		sportsForHorse = function(owner: number, id: string): { Model.Field }
			if not Registry.get(owner, id) then return {} end
			local result: { Model.Field } = {}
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
	local function apply(owner: number, request: Model.Intent): (boolean, string?)
		local kind = request.kind
		if string.sub(kind,1,6)=="staff_" then
			if not staff then return false,"unavailable" end
			return staff.apply(owner,request)
		end
		if Gateway.universe(kind) then
			if not universe then return false,"unavailable" end
			return universe.apply(owner,request)
		end
		if universe and universe.durable then
			local horse=Registry.get(owner,request.target)
			local second=if request.reference then Registry.get(owner,request.reference) else nil
			if (horse and universe.travel.horseAt(horse.id)~=universe.world.id)
				or (second and universe.travel.horseAt(second.id)~=universe.world.id) then return false,"blocked" end
		end
		if kind=="observe" or kind=="approach" or kind=="cancel_encounter" or kind=="capture_step" or kind=="capture_finish" then
			return captureAction(owner,request)
		end
		if kind=="avatar" or kind=="decorate" or kind=="remove_decor" or kind=="purchase_prospect" then
			if pilot then return pilot.apply(owner,request) end
			return false,"unavailable"
		end
		if pilot then
			if (kind=="buy_item" or kind=="sell_item") and not pilot.merchant(owner,request.target) then return false,"blocked" end
			if (kind=="store" or kind=="withdraw" or kind=="feed_stock") and not pilot.atProperty(owner) then return false,"blocked" end
			if kind=="train" or kind=="finish_training" then
				if not pilot.trainAllowed(owner,kind,request.target,request.reference) then return false,"blocked" end
			end
		end
		local ok,reason = Actions.apply(owner,request,if pilot then pilot.mountedActivities else nil)
		if ok and pilot and (kind=="train" or kind=="finish_training" or kind=="cancel_training") then pilot.noteTraining(owner,request.target) end
		return ok,reason
	end
	return {
		session=session, read=view.read, apply=apply, disconnect=wild.disconnect, sceneStep=sceneStep,
		staff=staff, staffStep=function() if staff then return session.system(function() return assert(staff).sweep(os.time()) end) end return false end,
	}
end

return table.freeze({ new = new })
