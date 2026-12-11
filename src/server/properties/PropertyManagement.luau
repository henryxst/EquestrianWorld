--!strict

type Reservation = { read kind: string, read reference: string }
type Capacity = {
	read setLimit: (number, number) -> (),
	read totals: (number, number) -> { total: number, occupied: number, reserved: number, available: number, overflow: number },
	read reservations: (number) -> { Reservation },
	read release: (number, string, string) -> (),
}
type FacilityRule = {
	read code: string, read name: string, read category: string, read cost: number, read footprint: number,
	read slots: number, read plantel: number, read storage: number, read comfort: number,
	read environment: string, read requires: string?, read training: string?, read interaction: string,
}
export type Payment = { read amount: number, read reason: string?, read subject: string? }
type Stock = { read has: (number, string, number) -> boolean, read remove: (number, string, number) -> () }
type AnimalSummary = { read young: boolean, read pregnant: boolean, read training: boolean, read needsCare: boolean }

export type Dependencies = {
	read now: () -> number,
	read capacity: Capacity,
	read horseIds: (number) -> { string },
	read ownership: (number, string) -> string?,
	read fulfilled: (number, string, string) -> boolean,
	read facility: (string) -> FacilityRule?,
	read catalog: { FacilityRule },
	read propertyType: (string) -> string?,
	read region: (string) -> boolean,
	read fitsTraining: (string, string) -> boolean,
	read pay: (number, string, string, number, string) -> (),
	read payments: (number) -> { [string]: Payment },
	read warehouseUsage: (number) -> number,
	read stockSummary: (number) -> { [string]: number },
	read moveStorage: (number, number, string, string, string, number, string?) -> (),
	read storedQuantity: (number, string) -> number,
	read consumeStored: (number, string, number) -> (),
	read care: (number, string, unknown, string?, Stock?) -> (),
	read train: (number, string, string, number, number, string?) -> string,
	read breed: (number, string, string, number) -> string?,
	read birth: (number, string) -> string,
	read inspectHorse: (number, string) -> AnimalSummary,
	read worth: (number, string) -> number,
	read reputation: ((string) -> number)?,
	read finance: (number) -> { income: number, expenses: number, balance: number },
}

export type Config = {
	initialCost: number, initialArea: number, maxLevel: number, expansionArea: number, expansionCost: number,
	maxFacilityLevel: number, maintenanceInterval: number, upkeepPerFacility: number,
	grassInterval: number, grassPerLevel: number, historyLimit: number,
}

type Role = "visitor" | "collaborator" | "administrator"
type Operation = "build" | "upgrade" | "expand" | "maintain"
type Placement = { read id: string, read code: string, read level: number, read ordinal: number }
type Change = {
	read request: string, read kind: Operation, read target: string?, read orientation: number,
	read at: number, read cost: number, read reference: string,
}
type Assignment = { read facility: string, read ownership: string }
type Grass = { units: number, at: number }
type Property = {
	owner: number, id: string, name: string, kind: string, region: string, createdAt: number, at: number,
	level: number, maintainedAt: number, facilities: { [string]: Placement? }, placements: { [string]: number? },
	allocations: { [string]: Assignment? }, roles: { [number]: Role? }, grass: { [string]: Grass? },
	changes: { Change }, receipts: { [string]: Change? },
}

type Object = { [string]: unknown }
local MAX = 9007199254740991
local VERSION = 1
local STARTER = { "sede", "baia", "piquete", "deposito", "bebedouro", "comedouro" }
local DEFAULTS: Config = {
	initialCost = 0, initialArea = 24, maxLevel = 5, expansionArea = 12, expansionCost = 420,
	maxFacilityLevel = 3, maintenanceInterval = 7 * 86400, upkeepPerFacility = 8,
	grassInterval = 300, grassPerLevel = 4, historyLimit = 24,
}

local function integer(value: unknown, lo: number, hi: number, label: string): number
	assert(type(value) == "number" and value >= lo and value <= hi and value % 1 == 0, label .. " inválido")
	return value
end

local function id(value: unknown, label: string, max: number?): string
	assert(type(value) == "string" and #value <= (max or 64) and string.match(value, "^[%w][%w_%-]*$"), label .. " inválido")
	return value
end

local function nameFor(value: unknown): string
	assert(type(value) == "string" and #value <= 60 and string.find(value, "%S") and not string.find(value, "%c")
		and utf8.len(value) ~= nil, "nome inválido")
	return value
end

local function object(value: unknown, label: string): Object
	assert(type(value) == "table" and getmetatable(value) == nil, label .. " deve ser tabela simples")
	return value :: Object
end

local function array(value: unknown): { unknown }
	assert(type(value) == "table" and getmetatable(value) == nil, "lista inválida")
	local count, largest = 0, 0
	for key in pairs(value :: { [unknown]: unknown }) do
		count += 1
		largest = math.max(largest, integer(key, 1, MAX, "índice"))
	end
	assert(count == largest, "lista descontínua")
	return value :: { unknown }
end

local function roleFor(value: unknown): Role
	assert(value == "visitor" or value == "collaborator" or value == "administrator", "papel inválido")
	return value
end

local function operation(value: unknown): Operation
	assert(value == "build" or value == "upgrade" or value == "expand" or value == "maintain", "operação inválida")
	return value
end

local function propertyId(owner: number): string
	return "haras_" .. string.format("%.0f", owner)
end

local function policy(options: Config?): Config
	local cfg = table.clone(options or DEFAULTS)
	integer(cfg.initialCost, 0, 50000, "custo inicial")
	integer(cfg.initialArea, 1, 200, "área inicial")
	integer(cfg.maxLevel, 1, 10, "nível máximo")
	integer(cfg.expansionArea, 1, 200, "expansão de área")
	integer(cfg.expansionCost, 1, 5000, "custo de expansão")
	integer(cfg.maxFacilityLevel, 1, 5, "nível de instalação")
	integer(cfg.maintenanceInterval, 1, 31536000, "manutenção")
	integer(cfg.upkeepPerFacility, 1, 500, "custo de manutenção")
	integer(cfg.grassInterval, 1, 86400, "renovação")
	integer(cfg.grassPerLevel, 1, 30, "reserva de pasto")
	integer(cfg.historyLimit, 1, 100, "tamanho de histórico")
	return cfg
end

local function new(deps: Dependencies, options: Config?)
	local cfg = policy(options)
	local properties: { [number]: Property? } = {}
	local busy = false

	local function exclusive<T>(operationFn: () -> T): T
		assert(not busy, "operação de propriedade em andamento")
		busy = true
		local ok, result = pcall(operationFn)
		busy = false
		if not ok then error(result, 0) end
		return result
	end

	local function validOwner(owner: number): number
		return integer(owner, 1, MAX, "ownerUserId")
	end

	local function owned(actor: number, owner: number): Property
		assert(validOwner(actor) == validOwner(owner), "operação exclusiva do proprietário")
		return assert(properties[owner], "propriedade inexistente")
	end

	local function now(state: Property?): number
		return integer(deps.now(), if state then state.at else 0, MAX - 31536000, "relógio regressivo ou inválido")
	end

	local function ruleFor(code: string): FacilityRule
		return assert(deps.facility(id(code, "instalação")), "instalação inexistente")
	end

	local function validType(code: string): string
		return assert(deps.propertyType(id(code, "tipo")), "tipo de propriedade desconhecido")
	end

	local function exists(p: Property, code: string): boolean
		for _, row in pairs(p.facilities) do
			if row and row.code == code then return true end
		end
		return false
	end

	local function limits(p: Property)
		local used, space, slots, facilities = 0, 0, 0, 0
		for _, row in pairs(p.facilities) do
			if row then
				local r = ruleFor(row.code)
				used += r.footprint + row.level - 1
				space += r.plantel * row.level
				slots += r.storage * row.level
				facilities += 1
			end
		end
		return { used = used, land = cfg.initialArea + (p.level - 1) * cfg.expansionArea,
			plantel = space, storage = slots, count = facilities }
	end

	local function validateLimits(data: Property)
		local size = limits(data)
		assert(size.used <= size.land, "área lógica insuficiente")
		integer(size.plantel, 1, 200, "capacidade do plantel")
		integer(size.storage, 0, 200, "capacidade do depósito")
	end

	local function initial(owner: number, propertyName: string, kind: string, region: string, at: number): Property
		validType(kind)
		assert(deps.region(id(region, "região")), "região desconhecida")
		local p: Property = {
			owner = owner, id = propertyId(owner), name = nameFor(propertyName), kind = kind, region = region,
			createdAt = at, at = at, level = 1, maintainedAt = at, facilities = {}, placements = {},
			allocations = {}, roles = {}, grass = {}, changes = {}, receipts = {},
		}
		for i, code in ipairs(STARTER) do
			local key = "initial_" .. code
			p.facilities[key] = table.freeze({ id = key, code = code, level = 1, ordinal = i })
			p.placements[key] = 0
			if code == "piquete" then p.grass[key] = { units = cfg.grassPerLevel, at = at } end
		end
		validateLimits(p)
		return p
	end

	local function clone(p: Property): Property
		local result = table.clone(p)
		result.facilities = table.clone(p.facilities)
		result.placements = table.clone(p.placements)
		result.grass = table.clone(p.grass)
		result.changes = table.clone(p.changes)
		result.receipts = table.clone(p.receipts)
		return result
	end

	local function markPayment(expected: { [string]: { cost: number, reason: string, reference: string } },
		request: string, cost: number, reason: string, reference: string)
		if cost > 0 then expected["p_" .. request] = { cost = cost, reason = reason, reference = reference } end
	end

	local function checkPayments(owner: number, p: Property?)
		local expected: { [string]: { cost: number, reason: string, reference: string } } = {}
		if p then
			markPayment(expected, "initial", cfg.initialCost, "property_acquisition", p.id)
			for _, change in ipairs(p.changes) do
				markPayment(expected, change.request, change.cost,
					if change.kind == "maintain" then "property_upkeep" else "property_build", change.reference)
			end
		end
		local actual = deps.payments(owner)
		for key, receipt in pairs(actual) do
			local item = expected[key]
			assert(item and receipt.subject == item.reference and receipt.reason == item.reason and receipt.amount == item.cost,
				"journal financeiro da propriedade incompatível")
		end
		for key in pairs(expected) do assert(actual[key], "pagamento da propriedade ausente") end
	end

	local function charge(owner: number, request: string, reason: string, amount: number, reference: string)
		local ok, problem = pcall(deps.pay, owner, request, reason, amount, reference)
		if not ok then
			local recorded = deps.payments(owner)[request]
			if not recorded or recorded.amount ~= amount or recorded.reason ~= reason or recorded.subject ~= reference then
				error(problem, 0)
			end
		end
	end

	local function grant(owner: number, propertyName: string, kind: string, region: string): string
		return exclusive(function()
			validOwner(owner)
			assert(not properties[owner], "propriedade inicial já concedida")
			checkPayments(owner, nil)
			local p = initial(owner, propertyName, kind, region, now(nil))
			if cfg.initialCost > 0 then charge(owner, "p_initial", "property_acquisition", cfg.initialCost, p.id) end
			deps.capacity.setLimit(owner, limits(p).plantel)
			properties[owner] = p
			return p.id
		end)
	end

	local function plan(p: Property, request: string, op: Operation, target: string?, orientation: number, stamp: number)
		id(request, "requestId", 38)
		assert(request ~= "initial", "requestId reservado")
		local next = clone(p)
		local reference, cost = "", 0
		local before = limits(p)
		if op == "build" then
			local code = id(target, "instalação")
			local r = ruleFor(code)
			assert(not r.requires or exists(p, r.requires), "requisito de instalação ausente")
			local key = "f_" .. request
			assert(not p.facilities[key], "instalação duplicada")
			next.facilities[key] = table.freeze({ id = key, code = code, level = 1, ordinal = before.count + 1 })
			next.placements[key] = integer(orientation, 0, 3, "orientação")
			if code == "piquete" or code == "pastagem" then next.grass[key] = { units = cfg.grassPerLevel, at = stamp } end
			reference, cost = "build_" .. code .. "_" .. tostring(orientation), r.cost
		elseif op == "upgrade" then
			local key = id(target, "instalação")
			local row = assert(p.facilities[key], "instalação ausente")
			assert(row.level < cfg.maxFacilityLevel, "nível máximo da instalação")
			local level = row.level + 1
			next.facilities[key] = table.freeze({ id = row.id, code = row.code, level = level, ordinal = row.ordinal })
			reference, cost = "upgrade_" .. key .. "_" .. tostring(level), ruleFor(row.code).cost * row.level
		elseif op == "expand" then
			assert(target == nil and p.level < cfg.maxLevel, "nível máximo da propriedade")
			next.level = p.level + 1
			reference, cost = "expand_" .. tostring(next.level), cfg.expansionCost * p.level
		else
			assert(target == nil and stamp - p.maintainedAt >= cfg.maintenanceInterval, "manutenção ainda em dia")
			next.maintainedAt = stamp
			reference, cost = "upkeep_" .. request, before.count * cfg.upkeepPerFacility
		end
		validateLimits(next)
		local change: Change = table.freeze({
			request = request, kind = op, target = target, orientation = orientation, at = stamp,
			reference = reference, cost = cost,
		})
		table.insert(next.changes, change)
		next.receipts[request], next.at = change, stamp
		return next, change
	end

	local function buy(actor: number, request: string, rawOperation: string, target: string?, orientation: number?): Change
		return exclusive(function()
			local p = owned(actor, actor)
			local op = operation(rawOperation)
			local angle = integer(orientation or 0, 0, 3, "orientação")
			assert(op == "build" or angle == 0, "orientação só é aceita na construção")
			local previous = p.receipts[id(request, "requestId", 38)]
			if previous then
				assert(previous.kind == op and previous.target == target and previous.orientation == angle,
					"requestId reutilizado")
				return previous
			end
			checkPayments(actor, p)
			local next, change = plan(p, request, op, target, angle, now(p))
			local capacity = limits(next).plantel
			charge(actor, "p_" .. request, if op == "maintain" then "property_upkeep" else "property_build",
				change.cost, change.reference)
			deps.capacity.setLimit(actor, capacity)
			properties[actor] = next
			return change
		end)
	end

	local function configure(actor: number, name: string, kind: string)
		exclusive(function()
			local p = owned(actor, actor)
			local stamp, label = now(p), nameFor(name)
			validType(kind)
			p.at, p.name, p.kind = stamp, label, kind
			return true
		end)
	end

	local function setRole(actor: number, target: number, value: string?)
		exclusive(function()
			local p = owned(actor, actor)
			assert(validOwner(target) ~= actor, "papel do proprietário é fixo")
			local stamp = now(p)
			p.roles[target] = if value then roleFor(value) else nil
			p.at = stamp
			return true
		end)
	end

	local function visit(actor: number, owner: number)
		validOwner(actor)
		local p = assert(properties[validOwner(owner)], "propriedade inexistente")
		return { id = p.id, name = p.name, kind = p.kind, region = p.region,
			role = if actor == owner then "owner" else p.roles[actor] or "visitor" }
	end

	local function clean(p: Property): { [string]: Assignment? }
		local assignments: { [string]: Assignment? } = {}
		for horse, assignment in pairs(p.allocations) do
			if assignment and deps.ownership(p.owner, horse) == assignment.ownership then assignments[horse] = assignment end
		end
		return assignments
	end

	local function allocate(actor: number, horse: string, facility: string?)
		exclusive(function()
			local p = owned(actor, actor)
			local stamp = now(p)
			local ownership = assert(deps.ownership(actor, id(horse, "horseId")), "cavalo de outro proprietário")
			local assignments = clean(p)
			if facility then
				local row = assert(p.facilities[id(facility, "facilityId")], "instalação ausente")
				local limit = ruleFor(row.code).slots * row.level
				local count = 0
				for another, location in pairs(assignments) do
					if another ~= horse and location and location.facility == facility then count += 1 end
				end
				assert(count < limit, "instalação incompatível ou lotada")
			end
			assignments[horse] = if facility then table.freeze({ facility = facility, ownership = ownership }) else nil
			p.allocations, p.at = assignments, stamp
			return true
		end)
	end

	local function location(p: Property, horse: string): (Placement, FacilityRule)
		local ownership = assert(deps.ownership(p.owner, id(horse, "horseId")), "cavalo de outro proprietário")
		local assignment = p.allocations[horse]
		assert(assignment and assignment.ownership == ownership, "cavalo sem alocação")
		local row = assert(p.facilities[assignment.facility], "instalação ausente")
		return row, ruleFor(row.code)
	end

	local function projectedGrass(p: Property, row: Placement, stamp: number): Grass?
		local grass = p.grass[row.id]
		if not grass then return nil end
		local elapsed = math.floor((stamp - grass.at) / cfg.grassInterval)
		return { units = math.min(cfg.grassPerLevel * row.level, grass.units + elapsed),
			at = grass.at + elapsed * cfg.grassInterval }
	end

	local function moveStorage(actor: number, request: string, direction: string, item: string, amount: number, instance: string?)
		exclusive(function()
			local p = owned(actor, actor)
			local stamp, slots = now(p), limits(p).storage
			assert(slots > 0, "propriedade sem depósito")
			deps.moveStorage(actor, slots, request, direction, item, amount, instance)
			p.at = stamp
			return true
		end)
	end

	local function feed(actor: number, horse: string, sequence: number, item: string, amount: number)
		exclusive(function()
			local p = owned(actor, actor)
			local stamp = now(p)
			local _, r = location(p, horse)
			local isWater = item == "porcao_agua"
			if isWater then
				assert(exists(p, "bebedouro") and amount == 1, "bebedouro ausente ou quantidade inválida")
			else
				assert(exists(p, "comedouro"), "comedouro ausente")
			end
			local supply: Stock = {
				has = function(owner, stock, count) return deps.storedQuantity(owner, stock) >= count end,
				remove = deps.consumeStored,
			}
			local request = if isWater then { kind = "water", sequence = sequence, source = "container" }
				else { kind = "feed", sequence = sequence, itemId = item, amount = amount }
			deps.care(actor, horse, request, r.environment, supply)
			p.at = stamp
			return true
		end)
	end

	local function graze(actor: number, horse: string, sequence: number, amount: number)
		exclusive(function()
			local p = owned(actor, actor)
			local stamp = now(p)
			local row, r = location(p, horse)
			local grass = assert(projectedGrass(p, row, stamp), "instalação sem pasto")
			deps.care(actor, horse, { kind = "feed", sequence = sequence, itemId = "capim", amount = amount }, r.environment, {
				has = function(_, item, requested) return item == "capim" and grass.units >= requested end,
				remove = function(_, _, requested) grass.units -= requested end,
			})
			p.grass[row.id], p.at = grass, stamp
			return true
		end)
	end

	local function rest(actor: number, horse: string, sequence: number)
		exclusive(function()
			local p = owned(actor, actor)
			local stamp = now(p)
			local _, r = location(p, horse)
			assert(r.category == "alojamento" or r.category == "manejo" or r.category == "recuperacao"
				or r.interaction == "nascimento", "instalação sem área de descanso")
			deps.care(actor, horse, { kind = "rest", sequence = sequence }, r.environment, nil)
			p.at = stamp
			return true
		end)
	end

	local function veterinary(actor: number, horse: string, request: unknown)
		exclusive(function()
			local p = owned(actor, actor)
			local stamp = now(p)
			local _, r = location(p, horse)
			assert(r.category == "recuperacao", "área veterinária exigida")
			local action = object(request, "cuidados")
			assert(action.kind == "treat" or action.kind == "groom", "ação veterinária incompatível")
			deps.care(actor, horse, action, r.environment, nil)
			p.at = stamp
			return true
		end)
	end

	local function startTraining(actor: number, horse: string, activity: string, intensity: number, sequence: number): string
		return exclusive(function()
			local p = owned(actor, actor)
			local stamp = now(p)
			local _, r = location(p, horse)
			assert(r.training and deps.fitsTraining(r.training, activity), "instalação incompatível com treino")
			local session = deps.train(actor, horse, activity, intensity, sequence, r.environment)
			p.at = stamp
			return session
		end)
	end

	local function attemptBreeding(actor: number, sire: string, mare: string, sequence: number): string?
		return exclusive(function()
			local p = owned(actor, actor)
			local stamp = now(p)
			local _, female = location(p, mare)
			local _, male = location(p, sire)
			assert((female.interaction == "nascimento" or female.interaction == "reproducao")
				and (male.category == "alojamento" or male.category == "manejo" or male.interaction == "reproducao"),
				"instalações incompatíveis com reprodução")
			local pregnancy = deps.breed(actor, sire, mare, sequence)
			p.at = stamp
			return pregnancy
		end)
	end

	local function registerBirth(actor: number, pregnancy: string): string
		return exclusive(function()
			local p = owned(actor, actor)
			local stamp = now(p)
			local child = deps.birth(actor, id(pregnancy, "pregnancyId"))
			p.at = stamp
			return child
		end)
	end

	local function dashboard(actor: number, owner: number)
		local p = owned(actor, owner)
		local stamp = now(p)
		local assignments: { [string]: string? } = {}
		for horse, assignment in pairs(clean(p)) do if assignment then assignments[horse] = assignment.facility end end
		local horses = deps.horseIds(owner)
		local area = limits(p)
		local totals = deps.capacity.totals(owner, #horses)
		local facilities, construction = {}, {}
		for _, rule in ipairs(deps.catalog) do
			table.insert(construction, { code = rule.code, name = rule.name, cost = rule.cost, area = rule.footprint,
				requires = rule.requires, eligible = (not rule.requires or exists(p, rule.requires))
					and area.used + rule.footprint <= area.land and area.plantel + rule.plantel <= 200
					and area.storage + rule.storage <= 200 })
		end
		local employed: { string } = {}
		for place in pairs(p.facilities) do table.insert(employed, place) end
		table.sort(employed, function(a: string, b: string): boolean
			return assert(p.facilities[a]).ordinal < assert(p.facilities[b]).ordinal
		end)
		local offset = 0
		for _, key in ipairs(employed) do
			local row = assert(p.facilities[key])
			local r = ruleFor(row.code)
			local occupancy = 0
			for _, place in pairs(assignments) do if place == key then occupancy += 1 end end
			local grass = projectedGrass(p, row, stamp)
			local footprint = r.footprint + row.level - 1
			local neglect = math.floor((stamp - p.maintainedAt) / cfg.maintenanceInterval)
			table.insert(facilities, {
				id = key, code = row.code, level = row.level, name = r.name, slots = r.slots * row.level,
				occupied = occupancy, upgradeCost = if row.level < cfg.maxFacilityLevel then row.level * r.cost else nil,
				canUpgrade = row.level < cfg.maxFacilityLevel and area.used < area.land
					and area.plantel + r.plantel <= 200 and area.storage + r.storage <= 200, hygiene = math.max(40, 100 - neglect * 10 - occupancy * 3),
				condition = math.max(50, 100 - neglect * 5), comfort = if r.slots > 0 then math.min(100, r.comfort + 5 * (row.level - 1)) else 0,
				waterAvailable = exists(p, "bebedouro") and deps.storedQuantity(owner, "porcao_agua") > 0,
				foodAvailable = (exists(p, "comedouro") and (deps.storedQuantity(owner, "feno") > 0
					or deps.storedQuantity(owner, "racao") > 0 or deps.storedQuantity(owner, "aveia") > 0))
					or (grass ~= nil and grass.units > 0),
				grass = if grass then grass.units else nil,
				visual = { plotId = p.id, slot = row.ordinal, offset = offset, area = footprint,
					orientation = p.placements[key] or 0, points = { "entrada", "saida", r.interaction } },
			})
			offset += footprint
		end
		local young, pregnancies, training, attention, worth, unassigned = 0, 0, 0, 0, 0, 0
		for _, horse in ipairs(horses) do
			local summary = deps.inspectHorse(owner, horse)
			if summary.young then young += 1 end
			if summary.pregnant then pregnancies += 1 end
			if summary.training then training += 1 end
			if summary.needsCare then attention += 1 end
			if not assignments[horse] then unassigned += 1 end
			worth += deps.worth(owner, horse)
		end
		local history: { Change } = {}
		for i = math.max(1, #p.changes - cfg.historyLimit + 1), #p.changes do table.insert(history, p.changes[i]) end
		local finance = deps.finance(owner)
		local improvementsWorth = cfg.initialCost
		for _, change in ipairs(p.changes) do
			if change.kind ~= "maintain" then improvementsWorth += change.cost end
		end
		local maintenanceDue = stamp - p.maintainedAt >= cfg.maintenanceInterval
		return {
			id = p.id, owner = p.owner, name = p.name, kind = p.kind, region = p.region, createdAt = p.createdAt,
			level = p.level, area = area, capacity = totals, facilities = facilities, allocations = assignments,
			storageUsed = deps.warehouseUsage(owner), stock = deps.stockSummary(owner), young = young, pregnancies = pregnancies,
			reputation = if deps.reputation then deps.reputation(p.id) else 0,
			inTraining = training, needsCare = attention, unassigned = unassigned, livestockWorth = worth,
			improvementsWorth = improvementsWorth, estimatedAssets = worth + finance.balance + improvementsWorth,
			administrativeStatus = if maintenanceDue then "maintenance_due" else "active", finance = finance, history = history, roles = table.clone(p.roles),
			construction = construction, expansionCost = if p.level < cfg.maxLevel then cfg.expansionCost * p.level else nil,
			upkeepCost = area.count * cfg.upkeepPerFacility,
			canExpand = p.level < cfg.maxLevel, maintenanceDue = maintenanceDue,
		}
	end

	local function snapshot(actor: number, owner: number)
		local p = owned(actor, owner)
		local stamp = now(p)
		local grass: { [string]: Grass? } = {}
		for key, row in pairs(p.facilities) do
			if row then grass[key] = projectedGrass(p, row, stamp) end
		end
		local roles: { [string]: Role? } = {}
		for holder, role in pairs(p.roles) do roles[string.format("%.0f", holder)] = role end
		return {
			schemaVersion = VERSION, ownerUserId = owner, id = p.id, name = p.name, kind = p.kind,
			region = p.region, createdAt = p.createdAt, observedAt = stamp, changes = table.clone(p.changes),
			allocations = clean(p), roles = roles, grass = grass, capacityReservations = deps.capacity.reservations(owner),
		}
	end

	local function restore(owner: number, value: unknown)
		exclusive(function()
			validOwner(owner)
			assert(not properties[owner], "propriedade já inicializada")
			local saved = object(value, "snapshot")
			assert(saved.schemaVersion == VERSION and saved.ownerUserId == owner and saved.id == propertyId(owner),
				"identidade da propriedade inválida")
			local observed = integer(saved.observedAt, 0, now(nil), "data do snapshot")
			local created = integer(saved.createdAt, 0, observed, "aquisição")
			local p = initial(owner, nameFor(saved.name), id(saved.kind, "tipo"), id(saved.region, "região"), created)
			for _, value in ipairs(array(saved.changes)) do
				local row = object(value, "melhoria")
				local request = id(row.request, "requestId", 38)
				assert(not p.receipts[request], "melhoria duplicada")
				local kind = operation(row.kind)
				local orientation = integer(row.orientation, 0, if kind == "build" then 3 else 0, "orientação")
				local next, planned = plan(p, request, kind, if row.target == nil then nil else id(row.target, "instalação"),
					orientation, integer(row.at, p.at, observed, "data da melhoria"))
				assert(row.cost == planned.cost and row.reference == planned.reference, "recibo de melhoria incompatível")
				p = next
			end
			checkPayments(owner, p)
			local occupying: { [string]: number } = {}
			for horse, value in pairs(object(saved.allocations, "alocações")) do
				id(horse, "horseId")
				local assignment = object(value, "alocação")
				local facility = id(assignment.facility, "facilityId")
				local ownership = id(assignment.ownership, "identidade de posse", 128)
				local row = assert(p.facilities[facility], "alocação em instalação ausente")
				local limit = ruleFor(row.code).slots * row.level
				assert(limit > 0, "alocação incompatível")
				if deps.ownership(owner, horse) == ownership then
					local count = (occupying[facility] or 0) + 1
					assert(count <= limit, "instalação lotada no snapshot")
					occupying[facility] = count
					p.allocations[horse] = table.freeze({ facility = facility, ownership = ownership })
				end
			end
			for guest, value in pairs(object(saved.roles, "papéis")) do
				local actor = validOwner(assert(tonumber(guest)))
				assert(guest == string.format("%.0f", actor) and owner ~= actor, "papel incompatível")
				p.roles[actor] = roleFor(value)
			end
			local grass = object(saved.grass, "pastagens")
			for key, row in pairs(p.grass) do
				if row then
					local data = object(grass[key], "pasto")
					local f = assert(p.facilities[key])
					p.grass[key] = { units = integer(data.units, 0, cfg.grassPerLevel * f.level, "estoque de pasto"),
						at = integer(data.at, row.at, observed, "renovação de pasto") }
				end
			end
			for key in pairs(grass) do assert(p.grass[key], "pasto fora da instalação") end
			local cap = limits(p)
			assert(deps.warehouseUsage(owner) <= cap.storage, "estoque excede capacidade do depósito")
			local seen: { [string]: boolean } = {}
			for _, value in ipairs(array(saved.capacityReservations)) do
				local row = object(value, "reserva")
				local kind = id(row.kind, "reserva")
				assert(kind == "birth" or kind == "capture" or kind == "purchase", "tipo de reserva inválido")
				local reference = id(row.reference, "referência")
				local reservationId = kind .. ":" .. reference
				assert(not seen[reservationId], "reserva duplicada")
				seen[reservationId] = true
			end
			for _, reservation in ipairs(deps.capacity.reservations(owner)) do
				if deps.fulfilled(owner, reservation.kind, reservation.reference) then
					deps.capacity.release(owner, reservation.kind, reservation.reference)
				end
			end
			deps.capacity.setLimit(owner, cap.plantel)
			p.at, properties[owner] = observed, p
			return true
		end)
	end

	return table.freeze({
		grant = grant, buy = buy, configure = configure, setRole = setRole, visit = visit,
		findId = function(owner: number): string?
			local property = properties[validOwner(owner)]
			return if property then property.id else nil
		end,
		dashboard = dashboard, allocate = allocate, moveStorage = moveStorage, feed = feed, graze = graze,
		rest = rest, veterinary = veterinary, startTraining = startTraining, attemptBreeding = attemptBreeding, registerBirth = registerBirth,
		snapshot = snapshot, restore = restore,
	})
end

return table.freeze({ new = new, defaults = function(): Config return table.clone(DEFAULTS) end })
