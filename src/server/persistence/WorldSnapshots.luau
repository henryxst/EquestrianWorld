--!strict

local Schema = require("./WorldSchema")
type Profiles = Schema.Profiles
type OwnedHorse = { read id: string, read owner: number }
type Ports = {
	read registry: () -> unknown, read loadRegistry: (unknown) -> (), read horses: () -> { OwnedHorse },
	read inventory: (number) -> unknown, read loadInventory: (number, unknown) -> (),
	read breeding: (number) -> unknown, read loadBreeding: (number, unknown) -> (),
	read care: (number, string) -> unknown?, read loadCare: (number, string, unknown) -> (),
	read training: (number, string) -> unknown, read loadTraining: (number, string, unknown) -> (),
	read economy: () -> unknown, read loadEconomy: (unknown) -> (),
	read capture: () -> unknown, read loadCapture: (unknown) -> (),
	read property: (number) -> unknown, read loadProperty: (number, unknown) -> (),
	read pilot: ((number) -> unknown)?, read loadPilot: ((number, unknown?) -> ())?,
	read career: (() -> unknown)?, read loadCareer: ((unknown?) -> ())?,
	read staff: (() -> unknown)?, read loadStaff: ((unknown?) -> ())?,
	read universe: (() -> unknown)?, read loadUniverse: ((unknown?) -> ())?,
	read competitions: () -> unknown, read loadCompetitions: (unknown) -> (),
}

local function object(raw: unknown): { [string]: unknown }
	assert(type(raw) == "table" and getmetatable(raw) == nil, "seção de snapshot inválida")
	return raw :: { [string]: unknown }
end

local function new(ports: Ports)
	local function snapshot(profiles: Profiles): unknown
		local owners, horses = {}, {}
		local pilot = ports.pilot
		for key, profile in pairs(profiles) do
			local owner = profile.userId
			owners[key] = { inventory = ports.inventory(owner), breeding = ports.breeding(owner), property = ports.property(owner),
				pilot = if pilot then pilot(owner) else nil }
		end
		for _, horse in ipairs(ports.horses()) do
			assert(profiles[Schema.key(horse.owner)], "animal sem perfil no agregado")
			horses[horse.id] = { care = ports.care(horse.owner, horse.id), training = ports.training(horse.owner, horse.id) }
		end
		return { schemaVersion = 1, registry = ports.registry(), owners = owners, horses = horses,
			economy = ports.economy(), capture = ports.capture(), competitions = ports.competitions(),
			career = if ports.career then ports.career() else nil,
			universe=if ports.universe then ports.universe() else nil,staff=if ports.staff then ports.staff() else nil }
	end

	local function restore(raw: unknown?, profiles: Profiles)
		if raw == nil then
			assert(next(profiles) == nil, "agregado inicial inconsistente")
			return
		end
		local saved = object(raw)
		assert(saved.schemaVersion == 1, "versão do agregado de serviços desconhecida")
		local owners, personal = object(saved.owners), object(saved.horses)
		for key in pairs(owners) do assert(profiles[key], "seção sem perfil") end
		ports.loadRegistry(saved.registry)
		for key, profile in pairs(profiles) do
			ports.loadInventory(profile.userId, object(owners[key]).inventory)
		end
		local current = ports.horses()
		local seen: { [string]: boolean } = {}
		for _, horse in ipairs(current) do
			assert(profiles[Schema.key(horse.owner)] and not seen[horse.id], "proprietário ou identidade inconsistente")
			seen[horse.id] = true
			local data = object(personal[horse.id])
			if data.care ~= nil then ports.loadCare(horse.owner, horse.id, data.care) end
		end
		for id in pairs(personal) do assert(seen[id], "histórico sem cavalo") end
		for key, profile in pairs(profiles) do
			ports.loadBreeding(profile.userId, object(owners[key]).breeding)
		end
		for _, horse in ipairs(current) do ports.loadTraining(horse.owner, horse.id, object(personal[horse.id]).training) end
		ports.loadEconomy(saved.economy)
		ports.loadCapture(saved.capture)
		for key, profile in pairs(profiles) do ports.loadProperty(profile.userId, object(owners[key]).property) end
		if ports.loadPilot then
			for key, profile in pairs(profiles) do ports.loadPilot(profile.userId, object(owners[key]).pilot) end
		end
		ports.loadCompetitions(saved.competitions)
		if ports.loadUniverse then ports.loadUniverse(saved.universe) end
		if ports.loadCareer then ports.loadCareer(saved.career) end
		if ports.loadStaff then ports.loadStaff(saved.staff) end
	end

	return table.freeze({ snapshot = snapshot, restore = restore })
end

return table.freeze({ new = new })
