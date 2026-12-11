--!strict

local Inventory = require("../src/server/inventory/Inventory")
local HorseRegistry = require("../src/server/horses/HorseRegistry")
local BreedCatalog = require("../src/shared/catalog/BreedCatalog")
local ItemCatalog = require("../src/shared/catalog/ItemCatalog")

local OWNER, OTHER = 42, 77
local BREED = "mangalarga_marchador"
local TEST_BREED = "raca_de_teste"
local HORSE, OTHER_HORSE, INCOMPATIBLE, SECOND_HORSE = "aurora", "terceiro", "incompativel", "brisa"
local HAY, APPLE = "feno", "maca"
local SADDLE, FITTED = "sela_trilha", "sela_marchador"
local HELMET, HAT, BOOTS = "capacete_trilha", "chapeu_campo", "botas_montaria"
local BRUSH = "escova_macia"

local function newService(itemIds: { string }?, catalogVersion: number?): Inventory.Service
	local horseIds = { HORSE, OTHER_HORSE, INCOMPATIBLE, SECOND_HORSE }
	local horseIndex = 0
	local horses = HorseRegistry.new({
		generateId = function(): string
			horseIndex += 1
			return horseIds[horseIndex]
		end,
		now = function(): number
			return 1_800_000_000
		end,
		hasBreed = function(breedId: string): boolean
			return BreedCatalog.get(breedId) ~= nil or breedId == TEST_BREED
		end,
	})

	local function profile(breedId: string): HorseRegistry.HorseProfile
		return {
			name = "Égua de teste", breedId = breedId, sex = "mare", bornAt = 1_700_000_000,
			coatId = "castanha", markings = {}, heightCm = 150, weightKg = 430, temperamentId = "atenta",
			attributes = { speed = 40, endurance = 45, agility = 50 },
		}
	end

	horses.create(OWNER, profile(BREED))
	horses.create(OTHER, profile(BREED))
	horses.create(OWNER, profile(TEST_BREED))
	horses.create(OWNER, profile(BREED))

	local nextItem = 0
	return Inventory.new({
		catalogVersion = catalogVersion or ItemCatalog.version,
		getItem = ItemCatalog.get,
		generateId = function(): string
			nextItem += 1
			return (itemIds and itemIds[nextItem]) or ("item_" .. nextItem)
		end,
		getHorseBreed = function(ownerUserId: number, horseId: string): string?
			local horse = horses.get(ownerUserId, horseId)
			return if horse then horse.profile.breedId else nil
		end,
	})
end

local function expectRejection(fragment: string, action: () -> ())
	local ok, message = pcall(action)
	assert(not ok, "esperava rejeição de " .. fragment)
	assert(string.find(tostring(message), fragment, 1, true), tostring(message))
end

local passed, failed = 0, 0
local function test(name: string, action: () -> ())
	local ok, message = pcall(action)
	if ok then
		passed += 1
		print("PASS " .. name)
	else
		failed += 1
		print("FAIL " .. name .. ": " .. tostring(message))
	end
end

test("catálogo piloto versionado, válido e imutável", function()
	local categories: { [string]: boolean } = {}
	local ids: { [string]: boolean } = {}
	assert(ItemCatalog.version == 1)
	local list = ItemCatalog.list()
	assert(#list == 17)
	for _, item in ipairs(list) do
		assert(not ids[item.id] and ItemCatalog.get(item.id) == item)
		assert(item.name ~= "" and item.description ~= "" and item.subcategory ~= "")
		assert(item.stackLimit >= 1 and item.maxQuantity >= item.stackLimit)
		assert(item.stackLimit % 1 == 0 and item.maxQuantity % 1 == 0)
		assert(item.visualReference == nil and table.isfrozen(item))
		if item.equipment or item.maxDurability then
			assert(item.stackLimit == 1)
		end
		if item.equipment then
			assert(table.isfrozen(item.equipment))
			if item.equipment.breedId then
				assert(BreedCatalog.get(item.equipment.breedId))
			end
		end
		categories[item.category] = true
		ids[item.id] = true
	end
	for _, category in ipairs({ "horse_equipment", "feed", "care", "rider_equipment", "other" }) do
		assert(categories[category])
	end
	table.clear(list)
	assert(#ItemCatalog.list() == 17)
end)

test("cria inventário vazio e impede inicialização duplicada", function()
	local inventory = newService()
	inventory.create(OWNER, 3)
	assert(#inventory.list(OWNER).stacks == 0 and #inventory.list(OWNER).individuals == 0)
	assert(inventory.quantity(OWNER, HAY) == 0 and not inventory.has(OWNER, HAY, 1))
	expectRejection("inventário já existe", function()
		inventory.create(OWNER, 5)
	end)
	assert(inventory.snapshot(OWNER).capacity == 3)
end)

test("valida proprietário, versão do catálogo e capacidade inicial", function()
	local inventory = newService()
	for _, value in ipairs({ 0, -1, 1.5, math.huge, 0 / 0, 201 }) do
		expectRejection("capacity", function()
			inventory.create(OWNER, value)
		end)
	end
	expectRejection("catalogVersion", function()
		newService(nil, 0)
	end)
	expectRejection("ownerUserId", function()
		inventory.create(2 ^ 53, 1)
	end)
	expectRejection("inventário inexistente", function()
		inventory.list(OWNER)
	end)
	inventory.create(OWNER, 200)
end)

test("adiciona, completa pilhas parciais e remove várias unidades", function()
	local inventory = newService()
	inventory.create(OWNER, 3)
	assert(#inventory.add(OWNER, HAY, 6) == 0)
	inventory.add(OWNER, HAY, 10)
	local stacks = inventory.list(OWNER).stacks
	assert(#stacks == 2 and stacks[1].quantity == 10 and stacks[2].quantity == 6)
	inventory.remove(OWNER, HAY, 8)
	assert(inventory.quantity(OWNER, HAY) == 8 and inventory.has(OWNER, HAY, 8))
	assert(#inventory.list(OWNER).stacks == 1)
	inventory.remove(OWNER, HAY, 8)
	assert(#inventory.list(OWNER).stacks == 0)
end)

test("separa e reúne somente pilhas do mesmo item", function()
	local inventory = newService()
	inventory.create(OWNER, 4)
	inventory.add(OWNER, HAY, 18)
	inventory.splitStack(OWNER, HAY, 1, 3)
	assert(inventory.mergeStacks(OWNER, HAY, 3, 2) == 2)
	local stacks = inventory.list(OWNER).stacks
	assert(#stacks == 3 and stacks[1].quantity == 7 and stacks[2].quantity == 10 and stacks[3].quantity == 1)
	assert(inventory.mergeStacks(OWNER, HAY, 3, 1) == 1)
	assert(inventory.quantity(OWNER, HAY) == 18 and #inventory.list(OWNER).stacks == 2)
end)

test("rejeita operações de pilha inválidas sem alterar quantidades", function()
	local inventory = newService()
	inventory.create(OWNER, 3)
	inventory.add(OWNER, HAY, 12)
	expectRejection("pilha inexistente", function()
		inventory.splitStack(OWNER, APPLE, 1, 1)
	end)
	expectRejection("stackIndex", function()
		inventory.splitStack(OWNER, HAY, 3, 1)
	end)
	expectRejection("quantity", function()
		inventory.splitStack(OWNER, HAY, 2, 2)
	end)
	expectRejection("pilhas diferentes", function()
		inventory.mergeStacks(OWNER, HAY, 2, 2)
	end)
	expectRejection("destino cheia", function()
		inventory.mergeStacks(OWNER, HAY, 2, 1)
	end)
	expectRejection("quantidade insuficiente", function()
		inventory.remove(OWNER, HAY, 13)
	end)
	assert(inventory.quantity(OWNER, HAY) == 12)
end)

test("rejeita adição parcial e divisão quando a bolsa está cheia", function()
	local inventory = newService()
	inventory.create(OWNER, 1)
	inventory.add(OWNER, HAY, 8)
	expectRejection("capacidade", function()
		inventory.add(OWNER, HAY, 3)
	end)
	expectRejection("capacidade", function()
		inventory.splitStack(OWNER, HAY, 1, 1)
	end)
	expectRejection("capacidade", function()
		inventory.add(OWNER, SADDLE, 1)
	end)
	assert(inventory.quantity(OWNER, HAY) == 8 and inventory.quantity(OWNER, SADDLE) == 0)
	inventory.add(OWNER, HAY, 2)
	assert(inventory.quantity(OWNER, HAY) == 10)
end)

test("valida quantidades e IDs antes das mutações", function()
	local inventory = newService()
	inventory.create(OWNER, 3)
	for _, amount in ipairs({ -1, 0, 1.25, math.huge, -math.huge, 0 / 0 }) do
		expectRejection("quantity", function()
			inventory.add(OWNER, HAY, amount)
		end)
		expectRejection("quantity", function()
			inventory.remove(OWNER, HAY, amount)
		end)
		expectRejection("quantity", function()
			inventory.has(OWNER, HAY, amount)
		end)
	end
	expectRejection("itemId inválido", function()
		inventory.add(OWNER, "um item", 1)
	end)
	expectRejection("item inexistente", function()
		inventory.add(OWNER, "desconhecido", 1)
	end)
	assert(inventory.quantity(OWNER, HAY) == 0)
end)

test("limite por item inclui unidades equipadas", function()
	local inventory = newService()
	inventory.create(OWNER, 10)
	local ids = inventory.add(OWNER, SADDLE, 6)
	inventory.equipHorse(OWNER, HORSE, ids[1])
	expectRejection("quantidade máxima", function()
		inventory.add(OWNER, SADDLE, 1)
	end)
	assert(inventory.quantity(OWNER, SADDLE) == 5)
end)

test("remove itens individuais por ID e preserva as demais instâncias", function()
	local inventory = newService()
	inventory.create(OWNER, 3)
	local ids = inventory.add(OWNER, BRUSH, 2)
	assert(ids[1] ~= ids[2] and inventory.list(OWNER).individuals[1].durability == 50)
	expectRejection("exige instanceId", function()
		inventory.remove(OWNER, BRUSH, 1)
	end)
	expectRejection("individual não pode ser dividido", function()
		inventory.splitStack(OWNER, BRUSH, 1, 1)
	end)
	expectRejection("individual não pode ser empilhado", function()
		inventory.mergeStacks(OWNER, BRUSH, 1, 2)
	end)
	inventory.removeIndividual(OWNER, ids[1])
	expectRejection("não possuído", function()
		inventory.removeIndividual(OWNER, ids[1])
	end)
	assert(inventory.quantity(OWNER, BRUSH) == 1 and inventory.list(OWNER).individuals[1].id == ids[2])
end)

test("gera IDs sem duplicar ou gravar parte de um lote rejeitado", function()
	local inventory = newService({ "repetido", "repetido", "repetido", "repetido", "id_ruim!" })
	inventory.create(OWNER, 3)
	inventory.create(OTHER, 3)
	expectRejection("instanceId duplicado", function()
		inventory.add(OWNER, SADDLE, 2)
	end)
	assert(inventory.quantity(OWNER, SADDLE) == 0)
	local id = inventory.add(OTHER, BRUSH, 1)[1]
	assert(id == "repetido")
	expectRejection("instanceId duplicado", function()
		inventory.add(OWNER, SADDLE, 1)
	end)
	expectRejection("instanceId inválido", function()
		inventory.add(OWNER, SADDLE, 1)
	end)
	assert(inventory.quantity(OWNER, SADDLE) == 0 and inventory.quantity(OTHER, BRUSH) == 1)
end)

test("equipa e desequipa cavalo mantendo identidade e durabilidade", function()
	local inventory = newService()
	inventory.create(OWNER, 2)
	local id = inventory.add(OWNER, FITTED, 1)[1]
	local equipped = inventory.equipHorse(OWNER, HORSE, id)
	assert(equipped.location == "horse" and equipped.horseId == HORSE and equipped.durability == 100)
	assert(assert(inventory.getHorseEquipment(OWNER, HORSE).saddle).id == id)
	assert(inventory.quantity(OWNER, FITTED) == 0 and #inventory.list(OWNER).individuals == 0)
	expectRejection("já equipado", function()
		inventory.equipHorse(OWNER, SECOND_HORSE, id)
	end)
	expectRejection("já equipado", function()
		inventory.removeIndividual(OWNER, id)
	end)
	assert(inventory.getHorseEquipment(OWNER, SECOND_HORSE).saddle == nil)
	local returned = inventory.unequipHorse(OWNER, HORSE, "saddle")
	assert(returned.id == id and returned.location == "bag" and returned.horseId == nil and returned.durability == 100)
	expectRejection("slot vazio", function()
		inventory.unequipHorse(OWNER, HORSE, "saddle")
	end)
	assert(inventory.quantity(OWNER, FITTED) == 1)
end)

test("substitui por ID no mesmo slot, mesmo com a bolsa cheia", function()
	local inventory = newService()
	inventory.create(OWNER, 1)
	local before = inventory.add(OWNER, SADDLE, 1)[1]
	inventory.equipHorse(OWNER, HORSE, before)
	local after = inventory.add(OWNER, FITTED, 1)[1]
	expectRejection("slot ocupado", function()
		inventory.equipHorse(OWNER, HORSE, after)
	end)
	assert(inventory.list(OWNER).individuals[1].id == after)
	expectRejection("replace deve ser booleano", function()
		inventory.equipHorse(OWNER, HORSE, after, "true" :: any)
	end)
	inventory.equipHorse(OWNER, HORSE, after, true)
	assert(inventory.list(OWNER).individuals[1].id == before)
	assert(assert(inventory.getHorseEquipment(OWNER, HORSE).saddle).id == after)
	assert(#inventory.snapshot(OWNER).individuals == 2)
end)

test("recusa desequipar sem espaço e permite tentar de novo", function()
	local inventory = newService()
	inventory.create(OWNER, 1)
	local worn = inventory.add(OWNER, HELMET, 1)[1]
	inventory.equipPlayer(OWNER, worn)
	inventory.add(OWNER, HAY, 1)
	expectRejection("capacidade", function()
		inventory.unequipPlayer(OWNER, "head")
	end)
	assert(assert(inventory.getPlayerEquipment(OWNER).head).id == worn and inventory.quantity(OWNER, HAY) == 1)
	inventory.remove(OWNER, HAY, 1)
	assert(inventory.unequipPlayer(OWNER, "head").id == worn)
end)

test("equipa acessórios do cavaleiro e aplica exclusividade do slot", function()
	local inventory = newService()
	inventory.create(OWNER, 3)
	local helmet = inventory.add(OWNER, HELMET, 1)[1]
	local hat = inventory.add(OWNER, HAT, 1)[1]
	local boots = inventory.add(OWNER, BOOTS, 1)[1]
	inventory.equipPlayer(OWNER, helmet)
	inventory.equipPlayer(OWNER, boots)
	inventory.equipPlayer(OWNER, hat, true)
	local worn = inventory.getPlayerEquipment(OWNER)
	assert(assert(worn.head).id == hat and assert(worn.feet).id == boots)
	assert(inventory.list(OWNER).individuals[1].id == helmet)
	assert(inventory.unequipPlayer(OWNER, "feet").id == boots)
end)

test("recusa equipamentos de destino, raça ou categoria incompatíveis", function()
	local inventory = newService()
	inventory.create(OWNER, 4)
	local fitted = inventory.add(OWNER, FITTED, 1)[1]
	local helmet = inventory.add(OWNER, HELMET, 1)[1]
	local brush = inventory.add(OWNER, BRUSH, 1)[1]
	expectRejection("incompatível com raça", function()
		inventory.equipHorse(OWNER, INCOMPATIBLE, fitted)
	end)
	expectRejection("incompatível com destino", function()
		inventory.equipHorse(OWNER, HORSE, helmet)
	end)
	expectRejection("incompatível com destino", function()
		inventory.equipPlayer(OWNER, fitted)
	end)
	expectRejection("não equipável", function()
		inventory.equipHorse(OWNER, HORSE, brush)
	end)
	assert(#inventory.list(OWNER).individuals == 3 and next(inventory.getHorseEquipment(OWNER, HORSE)) == nil)
end)

test("valida cavalo e item contra o proprietário autenticado", function()
	local inventory = newService()
	inventory.create(OWNER, 3)
	inventory.create(OTHER, 3)
	local saddle = inventory.add(OWNER, SADDLE, 1)[1]
	expectRejection("outro proprietário", function()
		inventory.equipHorse(OWNER, OTHER_HORSE, saddle)
	end)
	expectRejection("não possuído", function()
		inventory.equipHorse(OTHER, OTHER_HORSE, saddle)
	end)
	expectRejection("outro proprietário", function()
		inventory.getHorseEquipment(OTHER, HORSE)
	end)
	expectRejection("outro proprietário", function()
		inventory.unequipHorse(OTHER, HORSE, "saddle")
	end)
	expectRejection("horseId inválido", function()
		inventory.equipHorse(OWNER, nil :: any, saddle)
	end)
	assert(inventory.quantity(OWNER, SADDLE) == 1 and #inventory.list(OTHER).individuals == 0)
end)

test("mantém estoque, capacidade e espaços do cavaleiro separados por jogador", function()
	local inventory = newService()
	inventory.create(OWNER, 1)
	inventory.create(OTHER, 2)
	local firstHelmet = inventory.add(OWNER, HELMET, 1)[1]
	local secondHelmet = inventory.add(OTHER, HELMET, 1)[1]
	inventory.equipPlayer(OWNER, firstHelmet)
	inventory.equipPlayer(OTHER, secondHelmet)
	inventory.add(OWNER, HAY, 1)
	inventory.add(OTHER, HAY, 11)
	inventory.remove(OTHER, HAY, 5)
	assert(inventory.quantity(OWNER, HAY) == 1 and inventory.quantity(OTHER, HAY) == 6)
	assert(assert(inventory.getPlayerEquipment(OWNER).head).id == firstHelmet)
	assert(assert(inventory.getPlayerEquipment(OTHER).head).id == secondHelmet)
end)

test("mantém o mesmo slot independente em cavalos distintos", function()
	local inventory = newService()
	inventory.create(OWNER, 2)
	local ids = inventory.add(OWNER, SADDLE, 2)
	inventory.equipHorse(OWNER, HORSE, ids[1])
	inventory.equipHorse(OWNER, SECOND_HORSE, ids[2])
	assert(assert(inventory.getHorseEquipment(OWNER, HORSE).saddle).id == ids[1])
	assert(assert(inventory.getHorseEquipment(OWNER, SECOND_HORSE).saddle).id == ids[2])
end)

test("resultados e snapshots não permitem editar o estado interno", function()
	local inventory = newService()
	inventory.create(OWNER, 3)
	inventory.add(OWNER, HAY, 4)
	local id = inventory.add(OWNER, SADDLE, 1)[1]
	local view = inventory.list(OWNER)
	assert(table.isfrozen(view.stacks[1]) and table.isfrozen(view.individuals[1]))
	table.clear(view.stacks)
	table.clear(view.individuals)
	assert(inventory.quantity(OWNER, HAY) == 4 and inventory.quantity(OWNER, SADDLE) == 1)
	inventory.equipHorse(OWNER, HORSE, id)
	local equipment = inventory.getHorseEquipment(OWNER, HORSE)
	table.clear(equipment)
	local saved = inventory.snapshot(OWNER)
	table.clear(saved.individuals)
	table.clear(saved.stacks)
	assert(assert(inventory.getHorseEquipment(OWNER, HORSE).saddle).id == id)
	assert(#inventory.snapshot(OWNER).individuals == 1 and inventory.quantity(OWNER, HAY) == 4)
end)

test("restaura pilhas, bolsa, cavalo e cavaleiro com os mesmos IDs", function()
	local original = newService({ "s1", "h1", "b1" })
	original.create(OWNER, 5)
	original.add(OWNER, HAY, 17)
	original.splitStack(OWNER, HAY, 1, 3)
	original.equipHorse(OWNER, HORSE, original.add(OWNER, FITTED, 1)[1])
	original.equipPlayer(OWNER, original.add(OWNER, HELMET, 1)[1])
	original.add(OWNER, BRUSH, 1)
	local snapshot = original.snapshot(OWNER)
	assert(snapshot.ownerUserId == OWNER and snapshot.catalogVersion == 1 and snapshot.schemaVersion == 1)
	assert(snapshot.individuals[3].id == "s1")
	local raw: any = snapshot
	raw.individuals[3] = { id = "s1", itemId = FITTED, durability = 23, location = "horse", horseId = HORSE }

	local restored = newService()
	restored.restore(OWNER, snapshot)
	assert(restored.snapshot(OWNER).capacity == 5 and #restored.list(OWNER).stacks == 3)
	assert(restored.quantity(OWNER, HAY) == 17 and restored.quantity(OWNER, BRUSH) == 1)
	local worn = assert(restored.getHorseEquipment(OWNER, HORSE).saddle)
	assert(worn.id == "s1" and worn.durability == 23)
	assert(assert(restored.getPlayerEquipment(OWNER).head).id == "h1")
	raw.individuals[3].durability = 1
	raw.stacks[1] = { itemId = HAY, quantity = 1 }
	assert(assert(restored.getHorseEquipment(OWNER, HORSE).saddle).durability == 23)
	assert(restored.quantity(OWNER, HAY) == 17)
	expectRejection("inventário já existe", function()
		restored.restore(OWNER, snapshot)
	end)
end)

test("rejeita versões, proprietário e formas de snapshot incorretas", function()
	local dst = newService()
	local function reject(fragment: string, snapshot: any)
		expectRejection(fragment, function()
			dst.restore(OWNER, snapshot)
		end)
	end
	reject("snapshot deve ser uma tabela simples", setmetatable({}, { __index = {} }))
	reject("schemaVersion", { schemaVersion = 2 })
	reject("catalogVersion", { schemaVersion = 1, catalogVersion = 2 })
	reject("outro proprietário", { schemaVersion = 1, catalogVersion = 1, ownerUserId = OTHER })
	local invalid: any = { schemaVersion = 1, catalogVersion = 1, ownerUserId = OWNER, capacity = 3, individuals = {} }
	invalid.stacks = "inválido"
	reject("lista simples", invalid)
	invalid.stacks = { foo = {} }
	reject("chave inválida", invalid)
	invalid.stacks = { [2] = {} }
	reject("lista contínua", invalid)
	dst.create(OWNER, 3)
end)

test("rejeita pilhas inválidas, capacidades e limites agregados no snapshot", function()
	local dst = newService()
	local snapshot: any = { schemaVersion = 1, catalogVersion = 1, ownerUserId = OWNER, capacity = 4, individuals = {} }
	local function reject(fragment: string, stacks: { any })
		snapshot.stacks = stacks
		expectRejection(fragment, function()
			dst.restore(OWNER, snapshot)
		end)
	end
	reject("stack.quantity", { { itemId = HAY, quantity = 11 } })
	reject("contém item individual", { { itemId = SADDLE, quantity = 1 } })
	reject("item inexistente", { { itemId = "nao_existe", quantity = 1 } })
	local stack = { itemId = HAY, quantity = 10 }
	reject("quantidade máxima", { stack, stack, stack, stack })
	reject("capacidade", { stack, stack, stack, stack, stack })
	dst.create(OWNER, 1)
	assert(#dst.list(OWNER).stacks == 0)
end)

test("rejeita dados inválidos de durabilidade, local e tipo individual", function()
	local dst = newService()
	local snapshot: any = { schemaVersion = 1, catalogVersion = 1, ownerUserId = OWNER, capacity = 2, stacks = {} }
	local function reject(fragment: string, item: any)
		snapshot.individuals = { item }
		expectRejection(fragment, function()
			dst.restore(OWNER, snapshot)
		end)
	end
	reject("contém item empilhável", { id = "id", itemId = HAY, location = "bag" })
	reject("durability", { id = "id", itemId = SADDLE, durability = -1, location = "bag" })
	reject("durability inesperada", { id = "id", itemId = HELMET, durability = 1, location = "bag" })
	reject("location inválida", { id = "id", itemId = HELMET, location = "somewhere" })
	reject("horseId inesperado", { id = "id", itemId = HELMET, location = "rider", horseId = HORSE })
	reject("outro proprietário", { id = "id", itemId = SADDLE, durability = 1, location = "horse", horseId = OTHER_HORSE })
	reject("incompatível com raça", { id = "id", itemId = FITTED, durability = 1, location = "horse", horseId = INCOMPATIBLE })
	reject("incompatível com destino", { id = "id", itemId = HELMET, location = "horse", horseId = HORSE })
end)

test("rejeita IDs e slots duplicados, e deixa restaurar após falha", function()
	local dst = newService()
	local snapshot: any = { schemaVersion = 1, catalogVersion = 1, ownerUserId = OWNER, capacity = 1, stacks = {} }
	local first = { id = "a", itemId = HELMET, location = "rider" }
	snapshot.individuals = { first, first }
	expectRejection("instanceId duplicado", function()
		dst.restore(OWNER, snapshot)
	end)
	snapshot.individuals = { first, { id = "b", itemId = HAT, location = "rider" } }
	expectRejection("slot duplicado", function()
		dst.restore(OWNER, snapshot)
	end)
	snapshot.individuals = {
		{ id = "a", itemId = HELMET, location = "bag" },
		{ id = "b", itemId = HAT, location = "bag" },
	}
	expectRejection("capacidade", function()
		dst.restore(OWNER, snapshot)
	end)
	snapshot.individuals = { first }
	dst.restore(OWNER, snapshot)
	assert(assert(dst.getPlayerEquipment(OWNER).head).id == "a")

	snapshot.ownerUserId = OTHER
	expectRejection("instanceId duplicado", function()
		dst.restore(OTHER, snapshot)
	end)
end)

print(string.format("%d aprovados, %d reprovados", passed, failed))
assert(failed == 0, "a suíte contém falhas")
