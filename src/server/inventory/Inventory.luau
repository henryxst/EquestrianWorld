--!strict

export type Target = "horse" | "rider"
export type Location = "bag" | Target

type EquipmentRule = {
	read target: Target,
	read slot: string,
	read breedId: string?,
}

export type ItemRules = {
	read stackLimit: number,
	read maxQuantity: number,
	read maxDurability: number?,
	read equipment: EquipmentRule?,
}

export type Dependencies = {
	read catalogVersion: number,
	read getItem: (string) -> ItemRules?,
	read generateId: () -> string,
	read getHorseBreed: (ownerUserId: number, horseId: string) -> string?,
}

export type Stack = {
	read itemId: string,
	read quantity: number,
}

export type Individual = {
	read id: string,
	read itemId: string,
	read durability: number?,
	read location: Location,
	read horseId: string?,
}

export type Equipment = { [string]: Individual? }
export type Contents = { stacks: { Stack }, individuals: { Individual } }

export type Snapshot = {
	schemaVersion: number,
	catalogVersion: number,
	ownerUserId: number,
	capacity: number,
	marketRevision: number?,
	captureFood: { [string]: string }?,
	storage: Contents?,
	storageMoves: { [string]: string }?,
	stacks: { Stack },
	individuals: { Individual },
}

export type Service = {
	read storage: (number) -> Contents,
	read storedQuantity: (number, string) -> number,
	read consumeStored: (number, string, number) -> (),
	read moveStorage: (number, number, string, string, string, number, string?) -> (),
	read hasInventory: (ownerUserId: number) -> boolean,
	read marketRevision: (number) -> number,
	read captureFoodReceipt: (number, string) -> string?,
	read consumeCaptureFood: (number, string, string) -> (),
	read exchange: (number?, number?, string, number, string?, number?, number?) -> { string },
	read create: (ownerUserId: number, capacity: number) -> (),
	read add: (ownerUserId: number, itemId: string, quantity: number) -> { string },
	read remove: (ownerUserId: number, itemId: string, quantity: number) -> (),
	read removeIndividual: (ownerUserId: number, instanceId: string) -> (),
	read splitStack: (ownerUserId: number, itemId: string, stackIndex: number, quantity: number) -> (),
	read mergeStacks: (ownerUserId: number, itemId: string, sourceIndex: number, destinationIndex: number) -> number,
	read quantity: (ownerUserId: number, itemId: string) -> number,
	read has: (ownerUserId: number, itemId: string, quantity: number) -> boolean,
	read list: (ownerUserId: number) -> Contents,
	read getIndividual: (ownerUserId: number, instanceId: string) -> Individual?,
	read equipHorse: (ownerUserId: number, horseId: string, instanceId: string, replace: boolean?) -> Individual,
	read unequipHorse: (ownerUserId: number, horseId: string, slot: string) -> Individual,
	read getHorseEquipment: (ownerUserId: number, horseId: string) -> Equipment,
	read equipPlayer: (ownerUserId: number, instanceId: string, replace: boolean?) -> Individual,
	read unequipPlayer: (ownerUserId: number, slot: string) -> Individual,
	read getPlayerEquipment: (ownerUserId: number) -> Equipment,
	read snapshot: (ownerUserId: number) -> Snapshot,
	read restore: (ownerUserId: number, snapshot: unknown) -> (),
}

type Bag = {
	capacity: number,
	marketRevision: number,
	captureFood: { [string]: string? },
	stacks: { [string]: { number }? },
	individuals: { [string]: Individual? },
}

type Object = { [string]: unknown }

local MAX_SAFE_INTEGER = 9_007_199_254_740_991
local MAX_CAPACITY = 200
local SCHEMA_VERSION = 1

local function integer(value: unknown, min: number, max: number, field: string): number
	assert(
		type(value) == "number" and value >= min and value <= max and value % 1 == 0,
		field .. " deve ser inteiro dentro dos limites"
	)
	return value
end

local function identifier(value: unknown, field: string): string
	assert(
		type(value) == "string" and #value <= 64 and string.match(value, "^[%w][%w_%-]*$") ~= nil,
		field .. " inválido"
	)
	return value
end

local function object(value: unknown, field: string): Object
	assert(type(value) == "table" and getmetatable(value) == nil, field .. " deve ser uma tabela simples")
	return value :: Object
end

local function array(value: unknown, field: string): { unknown }
	assert(type(value) == "table" and getmetatable(value) == nil, field .. " deve ser uma lista simples")
	local count, last = 0, 0
	for key in pairs(value :: { [unknown]: unknown }) do
		assert(type(key) == "number" and key >= 1 and key % 1 == 0, field .. " contém uma chave inválida")
		count += 1
		last = math.max(last, key)
	end
	assert(last == count, field .. " deve ser uma lista contínua")
	return value :: { unknown }
end

local function makeBag(capacity: unknown): Bag
	return { capacity = integer(capacity, 1, MAX_CAPACITY, "capacity"), stacks = {}, individuals = {}, marketRevision = 0, captureFood = {} }
end

local function isIndividual(rules: ItemRules): boolean
	return rules.equipment ~= nil or rules.maxDurability ~= nil
end

local function atLocation(item: Individual, location: Location, horseId: string?): Individual
	return table.freeze({
		id = item.id,
		itemId = item.itemId,
		durability = item.durability,
		location = location,
		horseId = horseId,
	})
end

local function usedSlots(bag: Bag): number
	local total = 0
	for _, group in pairs(bag.stacks) do
		if group then
			total += #group
		end
	end
	for _, item in pairs(bag.individuals) do
		if item and item.location == "bag" then
			total += 1
		end
	end
	return total
end

local function itemQuantity(bag: Bag, itemId: string, includeEquipped: boolean): number
	local total = 0
	local group = bag.stacks[itemId]
	if group then
		for _, size in ipairs(group) do
			total += size
		end
	end
	for _, item in pairs(bag.individuals) do
		if item and item.itemId == itemId and (includeEquipped or item.location == "bag") then
			total += 1
		end
	end
	return total
end

local function requireSpace(bag: Bag, additionalSlots: number)
	assert(additionalSlots <= bag.capacity - usedSlots(bag), "capacidade da bolsa excedida")
end

local function contents(bag: Bag, includeEquipped: boolean): Contents
	local stackIds: { string } = {}
	for itemId in pairs(bag.stacks) do
		table.insert(stackIds, itemId)
	end
	table.sort(stackIds)

	local stacks: { Stack } = {}
	for _, itemId in ipairs(stackIds) do
		for _, size in ipairs(assert(bag.stacks[itemId])) do
			table.insert(stacks, table.freeze({ itemId = itemId, quantity = size }))
		end
	end

	local individuals: { Individual } = {}
	for _, item in pairs(bag.individuals) do
		if item and (includeEquipped or item.location == "bag") then
			table.insert(individuals, item)
		end
	end
	table.sort(individuals, function(left: Individual, right: Individual): boolean
		return left.id < right.id
	end)
	return { stacks = stacks, individuals = individuals }
end

local function new(dependencies: Dependencies): Service
	local generateId = dependencies.generateId
	local getItem = dependencies.getItem
	local getHorseBreed = dependencies.getHorseBreed
	local catalogVersion = integer(dependencies.catalogVersion, 1, MAX_SAFE_INTEGER, "catalogVersion")
	local bags: { [number]: Bag? } = {}
	local activeIds: { [string]: boolean? } = {}
	local warehouses: { [number]: Bag? } = {}
	local warehouseMoves: { [number]: { [string]: string }? } = {}

	local function bagFor(ownerUserId: number): Bag
		return assert(bags[integer(ownerUserId, 1, MAX_SAFE_INTEGER, "ownerUserId")], "inventário inexistente")
	end

	local function requireNewOwner(ownerUserId: number)
		integer(ownerUserId, 1, MAX_SAFE_INTEGER, "ownerUserId")
		assert(bags[ownerUserId] == nil, "inventário já existe")
	end

	local function rulesFor(itemId: string): ItemRules
		return assert(getItem(identifier(itemId, "itemId")), "item inexistente")
	end

	local function ownedHorseBreed(ownerUserId: number, horseId: unknown): string
		return assert(getHorseBreed(ownerUserId, identifier(horseId, "horseId")), "cavalo inexistente ou de outro proprietário")
	end

	local function equipmentRule(itemId: string, target: Target): EquipmentRule
		local rule = assert(rulesFor(itemId).equipment, "item não equipável")
		assert(rule.target == target, "item incompatível com destino")
		return rule
	end

	local function checkBreed(rule: EquipmentRule, horseBreed: string?)
		assert(rule.breedId == nil or rule.breedId == horseBreed, "item incompatível com raça do cavalo")
	end

	local function equipmentAt(bag: Bag, target: Target, horseId: string?): Equipment
		local result: Equipment = {}
		for _, item in pairs(bag.individuals) do
			if item and item.location == target and item.horseId == horseId then
				result[equipmentRule(item.itemId, target).slot] = item
			end
		end
		return result
	end

	local function hasInventory(ownerUserId: number): boolean
		integer(ownerUserId, 1, MAX_SAFE_INTEGER, "ownerUserId")
		return bags[ownerUserId] ~= nil
	end

	local function create(ownerUserId: number, capacity: number)
		requireNewOwner(ownerUserId)
		bags[ownerUserId] = makeBag(capacity)
	end

	local function addStack(bag: Bag, rules: ItemRules, itemId: string, quantity: number): { number }
		local group = table.clone(bag.stacks[itemId] or {})
		local remaining = quantity
		for index, size in ipairs(group) do
			local added = math.min(remaining, rules.stackLimit - size)
			group[index] += added
			remaining -= added
		end
		requireSpace(bag, math.ceil(remaining / rules.stackLimit))
		while remaining > 0 do
			local size = math.min(remaining, rules.stackLimit)
			table.insert(group, size)
			remaining -= size
		end
		return group
	end

	local function removeStack(bag: Bag, itemId: string, quantity: number): { number }?
		assert(itemQuantity(bag, itemId, false) >= quantity, "quantidade insuficiente")

		local group = table.clone(assert(bag.stacks[itemId]))
		local remaining = quantity
		while remaining > 0 do
			local last = #group
			local amount = math.min(group[last], remaining)
			group[last] -= amount
			remaining -= amount
			if group[last] == 0 then
				table.remove(group)
			end
		end
		return if #group > 0 then group else nil
	end

	local function add(ownerUserId: number, itemId: string, quantity: number): { string }
		local bag = bagFor(ownerUserId)
		local rules = rulesFor(itemId)
		integer(quantity, 1, rules.maxQuantity, "quantity")
		assert(quantity <= rules.maxQuantity - itemQuantity(bag, itemId, true), "quantidade máxima do item excedida")

		local ids: { string } = {}
		if isIndividual(rules) then
			requireSpace(bag, quantity)
			local staged: { [string]: Individual } = {}
			for _ = 1, quantity do
				local id = identifier(generateId(), "instanceId")
				assert(not activeIds[id] and staged[id] == nil, "instanceId duplicado")
				staged[id] = table.freeze({
					id = id,
					itemId = itemId,
					durability = rules.maxDurability,
					location = "bag" :: Location,
					horseId = nil :: string?,
				})
				table.insert(ids, id)
			end
			for id, item in pairs(staged) do
				activeIds[id] = true
				bag.individuals[id] = item
			end
		else
			bag.stacks[itemId] = addStack(bag, rules, itemId, quantity)
		end
		return ids
	end

	local function remove(ownerUserId: number, itemId: string, quantity: number)
		local bag = bagFor(ownerUserId)
		local rules = rulesFor(itemId)
		integer(quantity, 1, rules.maxQuantity, "quantity")
		assert(not isIndividual(rules), "remoção de item individual exige instanceId")
		bag.stacks[itemId] = removeStack(bag, itemId, quantity)
	end

	local function captureFoodReceipt(owner: number, receipt: string): string?
		return bagFor(owner).captureFood[identifier(receipt, "feedReceipt")]
	end

	local function consumeCaptureFood(owner: number, itemId: string, receipt: string)
		local previous = captureFoodReceipt(owner, receipt)
		if previous then
			assert(previous == itemId, "recibo de alimento incompatível")
			return
		end
		remove(owner, itemId, 1)
		bagFor(owner).captureFood[receipt] = itemId
	end

	local function removeIndividual(ownerUserId: number, instanceId: string)
		local bag = bagFor(ownerUserId)
		local item = assert(bag.individuals[identifier(instanceId, "instanceId")], "item individual não possuído")
		assert(item.location == "bag", "item individual já equipado")
		bag.individuals[instanceId] = nil
		activeIds[instanceId] = nil
	end

	local function marketRevision(owner: number): number
		return bagFor(owner).marketRevision
	end

	local function exchange(
		from: number?, to: number?, itemId: string, amount: number, instanceId: string?, fromRev: number?, toRev: number?
	): { string }
		assert(from ~= to, "origem e destino incompatíveis")
		local source = if from then bagFor(from) else nil
		local target = if to then bagFor(to) else nil
		if source then
			assert(source.marketRevision == fromRev and source.marketRevision < MAX_SAFE_INTEGER, "revisão de estoque incompatível")
		end
		if target then
			assert(target.marketRevision == toRev and target.marketRevision < MAX_SAFE_INTEGER, "revisão de estoque incompatível")
		end
		local rules = rulesFor(itemId)
		integer(amount, 1, rules.maxQuantity, "quantity")
		if not from then
			assert(instanceId == nil, "compra de estoque gera identificação no servidor")
			local inventory = assert(target)
			local granted = add(assert(to), itemId, amount)
			inventory.marketRevision += 1
			return granted
		end

		local seller = assert(source)
		local ids: { string } = {}
		if target then
			assert(amount <= rules.maxQuantity - itemQuantity(target, itemId, true), "quantidade máxima do item excedida")
		end
		if isIndividual(rules) then
			local id = identifier(instanceId, "instanceId")
			local item = assert(seller.individuals[id], "item individual não possuído")
			assert(amount == 1 and item.itemId == itemId and item.location == "bag", "instância incompatível ou equipada")
			if target then
				requireSpace(target, 1)
				target.individuals[id] = item
			else
				activeIds[id] = nil
			end
			seller.individuals[id] = nil
			ids[1] = id
		else
			assert(instanceId == nil, "pilha não possui instanceId")
			local left = removeStack(seller, itemId, amount)
			local received = if target then addStack(target, rules, itemId, amount) else nil
			seller.stacks[itemId] = left
			if target then target.stacks[itemId] = received end
		end
		seller.marketRevision += 1
		if target then target.marketRevision += 1 end
		return ids
	end

	local function splitStack(ownerUserId: number, itemId: string, stackIndex: number, quantity: number)
		local bag = bagFor(ownerUserId)
		local rules = rulesFor(itemId)
		assert(not isIndividual(rules), "item individual não pode ser dividido")
		local group = assert(bag.stacks[itemId], "pilha inexistente")
		local index = integer(stackIndex, 1, #group, "stackIndex")
		integer(quantity, 1, group[index] - 1, "quantity")
		requireSpace(bag, 1)
		group[index] -= quantity
		table.insert(group, quantity)
	end

	local function mergeStacks(ownerUserId: number, itemId: string, sourceIndex: number, destinationIndex: number): number
		local bag = bagFor(ownerUserId)
		local rules = rulesFor(itemId)
		assert(not isIndividual(rules), "item individual não pode ser empilhado")
		local group = assert(bag.stacks[itemId], "pilha inexistente")
		local source = integer(sourceIndex, 1, #group, "sourceIndex")
		local destination = integer(destinationIndex, 1, #group, "destinationIndex")
		assert(source ~= destination, "use pilhas diferentes")
		local amount = math.min(group[source], rules.stackLimit - group[destination])
		assert(amount > 0, "pilha de destino cheia")
		group[destination] += amount
		group[source] -= amount
		if group[source] == 0 then
			table.remove(group, source)
		end
		return amount
	end

	local function quantity(ownerUserId: number, itemId: string): number
		local bag = bagFor(ownerUserId)
		rulesFor(itemId)
		return itemQuantity(bag, itemId, false)
	end

	local function has(ownerUserId: number, itemId: string, amount: number): boolean
		integer(amount, 1, MAX_SAFE_INTEGER, "quantity")
		return quantity(ownerUserId, itemId) >= amount
	end

	local function getIndividual(ownerUserId: number, instanceId: string): Individual?
		local bag = bagFor(ownerUserId)
		local item = bag.individuals[identifier(instanceId, "instanceId")]
		return if item and item.location == "bag" then item else nil
	end

	local function list(ownerUserId: number): Contents
		return contents(bagFor(ownerUserId), false)
	end

	local function equip(
		ownerUserId: number, target: Target, horseId: string?, instanceId: string, replace: boolean?
	): Individual
		local bag = bagFor(ownerUserId)
		assert(replace == nil or type(replace) == "boolean", "replace deve ser booleano")
		local item = assert(bag.individuals[identifier(instanceId, "instanceId")], "item individual não possuído")
		assert(item.location == "bag", "item individual já equipado")
		local rule = equipmentRule(item.itemId, target)
		local breed = if target == "horse" then ownedHorseBreed(ownerUserId, horseId) else nil
		checkBreed(rule, breed)
		local previous = equipmentAt(bag, target, horseId)[rule.slot]
		assert(previous == nil or replace == true, "slot ocupado")

		local equipped = atLocation(item, target, horseId)
		if previous then
			bag.individuals[previous.id] = atLocation(previous, "bag", nil)
		end
		bag.individuals[item.id] = equipped
		return equipped
	end

	local function unequip(ownerUserId: number, target: Target, horseId: string?, slot: string): Individual
		local bag = bagFor(ownerUserId)
		if target == "horse" then
			ownedHorseBreed(ownerUserId, horseId)
		end
		local item = assert(equipmentAt(bag, target, horseId)[identifier(slot, "slot")], "slot vazio")
		requireSpace(bag, 1)
		local returned = atLocation(item, "bag", nil)
		bag.individuals[item.id] = returned
		return returned
	end

	local function equipHorse(ownerUserId: number, horseId: string, instanceId: string, replace: boolean?): Individual
		return equip(ownerUserId, "horse", horseId, instanceId, replace)
	end

	local function unequipHorse(ownerUserId: number, horseId: string, slot: string): Individual
		return unequip(ownerUserId, "horse", horseId, slot)
	end

	local function getHorseEquipment(ownerUserId: number, horseId: string): Equipment
		local bag = bagFor(ownerUserId)
		ownedHorseBreed(ownerUserId, horseId)
		return equipmentAt(bag, "horse", horseId)
	end

	local function equipPlayer(ownerUserId: number, instanceId: string, replace: boolean?): Individual
		return equip(ownerUserId, "rider", nil, instanceId, replace)
	end

	local function unequipPlayer(ownerUserId: number, slot: string): Individual
		return unequip(ownerUserId, "rider", nil, slot)
	end

	local function getPlayerEquipment(ownerUserId: number): Equipment
		return equipmentAt(bagFor(ownerUserId), "rider", nil)
	end

	local function storage(owner: number): Contents
		bagFor(owner)
		local warehouse = warehouses[owner]
		return if warehouse then contents(warehouse, false) else { stacks = {}, individuals = {} }
	end

	local function storedQuantity(owner: number, item: string): number
		bagFor(owner)
		rulesFor(item)
		local warehouse = warehouses[owner]
		return if warehouse then itemQuantity(warehouse, item, false) else 0
	end

	local function consumeStored(owner: number, item: string, amount: number)
		bagFor(owner)
		local warehouse = assert(warehouses[owner], "depósito vazio")
		local rule = rulesFor(item)
		integer(amount, 1, rule.maxQuantity, "quantidade")
		assert(not isIndividual(rule), "consumo do depósito exige item empilhável")
		warehouse.stacks[item] = removeStack(warehouse, item, amount)
	end

	local function moveStorage(
		owner: number, slots: number, request: string, direction: string, item: string, amount: number, instance: string?
	)
		local personal = bagFor(owner)
		integer(slots, 1, MAX_CAPACITY, "capacidade do depósito")
		identifier(request, "requestId")
		assert(direction == "deposit" or direction == "withdraw", "movimento inválido")
		local rule = rulesFor(item)
		integer(amount, 1, rule.maxQuantity, "quantidade")
		if isIndividual(rule) then
			assert(amount == 1, "item individual exige uma unidade")
			identifier(instance, "instanceId")
		else
			assert(instance == nil, "pilha sem instanceId")
		end
		local receipt = table.concat({direction, item, tostring(amount), instance or "-"}, ":")
		local moves = warehouseMoves[owner] or {}
		if moves[request] then
			assert(moves[request] == receipt, "requestId reutilizado com transferência diferente")
			return
		end
		local warehouse = table.clone(warehouses[owner] or makeBag(MAX_CAPACITY))
		warehouse.capacity = slots
		local from, to = if direction == "deposit" then personal else warehouse,
			if direction == "deposit" then warehouse else personal
		assert(amount <= rule.maxQuantity - itemQuantity(to, item, true), "quantidade máxima do item excedida")
		if instance then
			local entry = assert(from.individuals[instance], "item individual não possuído")
			assert(entry.itemId == item and entry.location == "bag", "instância incompatível ou equipada")
			requireSpace(to, 1)
			to.individuals[instance], from.individuals[instance] = entry, nil
		else
			local left, right = removeStack(from, item, amount), addStack(to, rule, item, amount)
			from.stacks[item], to.stacks[item] = left, right
		end
		warehouses[owner] = warehouse
		moves[request] = receipt
		warehouseMoves[owner] = moves
	end

	local function snapshot(ownerUserId: number): Snapshot
		local bag = bagFor(ownerUserId)
		local saved = contents(bag, true)
		return {
			schemaVersion = SCHEMA_VERSION,
			catalogVersion = catalogVersion,
			ownerUserId = ownerUserId,
			capacity = bag.capacity,
			marketRevision = bag.marketRevision,
			captureFood = table.clone(bag.captureFood) :: { [string]: string },
			storage = if warehouses[ownerUserId] then storage(ownerUserId) else nil,
			storageMoves = if warehouseMoves[ownerUserId] then table.clone(assert(warehouseMoves[ownerUserId])) else nil,
			stacks = saved.stacks,
			individuals = saved.individuals,
		}
	end

	local function parseContents(ownerUserId: number, bag: Bag, saved: Object, pending: { [string]: boolean }, warehouse: boolean)
		local counts: { [string]: number? } = {}

		local function addCount(itemId: string, amount: number, maxQuantity: number)
			local count = (counts[itemId] or 0) + amount
			assert(count <= maxQuantity, "quantidade máxima do item excedida")
			counts[itemId] = count
		end

		local stacks = array(saved.stacks, "stacks")
		assert(#stacks <= bag.capacity, "capacidade da bolsa excedida")
		for _, value in ipairs(stacks) do
			local raw = object(value, "stack")
			local itemId = identifier(raw.itemId, "itemId")
			local rules = rulesFor(itemId)
			assert(not isIndividual(rules), "pilha contém item individual")
			local size = integer(raw.quantity, 1, rules.stackLimit, "stack.quantity")
			addCount(itemId, size, rules.maxQuantity)
			local group = bag.stacks[itemId] or {}
			table.insert(group, size)
			bag.stacks[itemId] = group
		end

		for _, value in ipairs(array(saved.individuals, "individuals")) do
			local raw = object(value, "individual")
			local id = identifier(raw.id, "instanceId")
			assert(not activeIds[id] and not pending[id], "instanceId duplicado")
			pending[id] = true
			local itemId = identifier(raw.itemId, "itemId")
			local rules = rulesFor(itemId)
			assert(isIndividual(rules), "registro individual contém item empilhável")
			addCount(itemId, 1, rules.maxQuantity)

			local durability: number? = nil
			if rules.maxDurability then
				durability = integer(raw.durability, 0, rules.maxDurability, "durability")
			else
				assert(raw.durability == nil, "durability inesperada")
			end

			local location = raw.location
			assert(location == "bag" or (not warehouse and (location == "rider" or location == "horse")),
				"location inválida")
			local horseId: string? = nil
			local breed: string? = nil
			if location == "horse" then
				horseId = identifier(raw.horseId, "horseId")
				breed = ownedHorseBreed(ownerUserId, horseId)
			else
				assert(raw.horseId == nil, "horseId inesperado")
			end

			if location ~= "bag" then
				local rule = equipmentRule(itemId, location)
				checkBreed(rule, breed)
				assert(equipmentAt(bag, location, horseId)[rule.slot] == nil, "slot duplicado no snapshot")
			end
			bag.individuals[id] = table.freeze({
				id = id, itemId = itemId, durability = durability, location = location, horseId = horseId,
			})
		end
		requireSpace(bag, 0)
	end

	local function restore(ownerUserId: number, rawSnapshot: unknown)
		requireNewOwner(ownerUserId)
		local saved = object(rawSnapshot, "snapshot")
		assert(saved.schemaVersion == SCHEMA_VERSION, "schemaVersion não suportada")
		assert(saved.catalogVersion == catalogVersion, "catalogVersion não suportada")
		assert(saved.ownerUserId == ownerUserId, "snapshot de outro proprietário")
		local bag = makeBag(saved.capacity)
		bag.marketRevision = if saved.marketRevision == nil then 0 else integer(saved.marketRevision, 0, MAX_SAFE_INTEGER, "marketRevision")
		if saved.captureFood ~= nil then
			for receipt, itemId in pairs(object(saved.captureFood, "captureFood")) do
				local item = identifier(itemId, "itemId")
				assert(not isIndividual(rulesFor(item)), "recibo de alimento inválido")
				bag.captureFood[identifier(receipt, "feedReceipt")] = item
			end
		end
		local pending: { [string]: boolean } = {}
		parseContents(ownerUserId, bag, saved, pending, false)
		local warehouse: Bag? = nil
		if saved.storage ~= nil then
			warehouse = makeBag(MAX_CAPACITY)
			parseContents(ownerUserId, warehouse, object(saved.storage, "storage"), pending, true)
		end
		local moves: { [string]: string }? = nil
		if saved.storageMoves ~= nil then
			assert(warehouse, "transferências sem depósito")
			local parsed: { [string]: string } = {}
			for receipt, fingerprint in pairs(object(saved.storageMoves, "storageMoves")) do
				assert(type(fingerprint) == "string" and #fingerprint <= 180, "recibo de depósito inválido")
				local direction, item, quantity, instance = string.match(fingerprint, "^([a-z]+):([%w_%-]+):(%d+):([%w_%-]+)$")
				assert(direction == "deposit" or direction == "withdraw", "movimento inválido")
				local rule = rulesFor(assert(item))
				local count = integer(tonumber(quantity), 1, rule.maxQuantity, "quantidade")
				if isIndividual(rule) then
					assert(count == 1 and instance ~= "-", "recibo individual inválido")
					identifier(instance, "instanceId")
				else
					assert(instance == "-", "recibo de pilha inválido")
				end
				parsed[identifier(receipt, "requestId")] = fingerprint
			end
			moves = parsed
		end
		for id in pairs(pending) do activeIds[id] = true end
		warehouses[ownerUserId], warehouseMoves[ownerUserId] = warehouse, moves
		bags[ownerUserId] = bag
	end

	return table.freeze({
		create = create,
		hasInventory = hasInventory, storage = storage, moveStorage = moveStorage,
		storedQuantity = storedQuantity, consumeStored = consumeStored,
		marketRevision = marketRevision, exchange = exchange,
		captureFoodReceipt = captureFoodReceipt, consumeCaptureFood = consumeCaptureFood,
		add = add,
		remove = remove,
		removeIndividual = removeIndividual,
		splitStack = splitStack,
		mergeStacks = mergeStacks,
		quantity = quantity,
		has = has,
		list = list,
		getIndividual = getIndividual,
		equipHorse = equipHorse,
		unequipHorse = unequipHorse,
		getHorseEquipment = getHorseEquipment,
		equipPlayer = equipPlayer,
		unequipPlayer = unequipPlayer,
		getPlayerEquipment = getPlayerEquipment,
		snapshot = snapshot,
		restore = restore,
	})
end

return table.freeze({ new = new })
