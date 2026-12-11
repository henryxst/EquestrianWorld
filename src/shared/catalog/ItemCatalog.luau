--!strict

export type Category = "horse_equipment" | "feed" | "care" | "rider_equipment" | "other"
export type Target = "horse" | "rider"

export type Equipment = {
	read target: Target,
	read slot: string,
	read breedId: string?,
}

export type Item = {
	read id: string,
	read name: string,
	read description: string,
	read category: Category,
	read subcategory: string,
	read rarity: "common" | "uncommon" | "rare",
	read stackLimit: number,
	read maxQuantity: number,
	read equipment: Equipment?,
	read maxDurability: number?,
	read tradable: boolean,
	read visualReference: string?,
}

local definitions: { Item } = {
	{
		id = "sela_trilha",
		name = "Sela de trilha",
		description = "Sela de passeio para uso em trilha.",
		category = "horse_equipment",
		subcategory = "selas",
		rarity = "common",
		stackLimit = 1,
		maxQuantity = 6,
		equipment = { target = "horse", slot = "saddle" },
		maxDurability = 100,
		tradable = true,
	},
	{
		id = "sela_marchador",
		name = "Sela ajustada para Marchador",
		description = "Sela com ajuste de jogo para o Mangalarga Marchador.",
		category = "horse_equipment",
		subcategory = "selas",
		rarity = "uncommon",
		stackLimit = 1,
		maxQuantity = 4,
		equipment = { target = "horse", slot = "saddle", breedId = "mangalarga_marchador" },
		maxDurability = 100,
		tradable = true,
	},
	{
		id = "cabecada_couro",
		name = "Cabeçada de couro",
		description = "Cabeçada para completar o arreio.",
		category = "horse_equipment",
		subcategory = "cabecadas",
		rarity = "common",
		stackLimit = 1,
		maxQuantity = 6,
		equipment = { target = "horse", slot = "bridle" },
		tradable = true,
	},
	{
		id = "manta_algodao",
		name = "Manta de algodão",
		description = "Manta para colocar sob a sela.",
		category = "horse_equipment",
		subcategory = "mantas",
		rarity = "common",
		stackLimit = 1,
		maxQuantity = 6,
		equipment = { target = "horse", slot = "saddle_pad" },
		tradable = true,
	},
	{
		id = "cabresto_corda",
		name = "Cabresto de corda",
		description = "Cabresto para condução em terra.",
		category = "horse_equipment",
		subcategory = "cabrestos",
		rarity = "common",
		stackLimit = 1,
		maxQuantity = 6,
		equipment = { target = "horse", slot = "halter" },
		tradable = true,
	},
	{
		id = "feno",
		name = "Feno",
		description = "Porção armazenável de forragem seca.",
		category = "feed",
		subcategory = "feno",
		rarity = "common",
		stackLimit = 10,
		maxQuantity = 30,
		tradable = true,
	},
	{
		id = "aveia",
		name = "Aveia",
		description = "Porção de aveia para o estoque do haras.",
		category = "feed",
		subcategory = "aveia",
		rarity = "common",
		stackLimit = 10,
		maxQuantity = 30,
		tradable = true,
	},
	{
		id = "maca",
		name = "Maçã",
		description = "Fruta para guardar no inventário.",
		category = "feed",
		subcategory = "maca",
		rarity = "common",
		stackLimit = 5,
		maxQuantity = 20,
		tradable = true,
	},
	{
		id = "escova_macia",
		name = "Escova macia",
		description = "Escova individual para o kit de limpeza.",
		category = "care",
		subcategory = "escovas",
		rarity = "common",
		stackLimit = 1,
		maxQuantity = 4,
		maxDurability = 50,
		tradable = true,
	},
	{
		id = "limpador_casco",
		name = "Limpador de casco",
		description = "Utensílio do kit de manejo de cascos.",
		category = "care",
		subcategory = "limpadores_casco",
		rarity = "common",
		stackLimit = 4,
		maxQuantity = 8,
		tradable = true,
	},
	{
		id = "capacete_trilha",
		name = "Capacete de trilha",
		description = "Capacete para o cavaleiro.",
		category = "rider_equipment",
		subcategory = "capacetes",
		rarity = "common",
		stackLimit = 1,
		maxQuantity = 3,
		equipment = { target = "rider", slot = "head" },
		tradable = false,
	},
	{
		id = "chapeu_campo",
		name = "Chapéu de campo",
		description = "Chapéu de uso no haras.",
		category = "rider_equipment",
		subcategory = "chapeus",
		rarity = "uncommon",
		stackLimit = 1,
		maxQuantity = 3,
		equipment = { target = "rider", slot = "head" },
		tradable = true,
	},
	{
		id = "botas_montaria",
		name = "Botas de montaria",
		description = "Par de botas para o cavaleiro.",
		category = "rider_equipment",
		subcategory = "botas",
		rarity = "common",
		stackLimit = 1,
		maxQuantity = 3,
		equipment = { target = "rider", slot = "feet" },
		tradable = true,
	},
	{
		id = "madeira",
		name = "Madeira",
		description = "Recurso do estoque do haras.",
		category = "other",
		subcategory = "recursos",
		rarity = "common",
		stackLimit = 20,
		maxQuantity = 60,
		tradable = true,
	},
	{
		id = "couro",
		name = "Couro",
		description = "Material para produção futura de equipamentos.",
		category = "other",
		subcategory = "materiais",
		rarity = "common",
		stackLimit = 10,
		maxQuantity = 30,
		tradable = true,
	},
	{
		id = "martelo",
		name = "Martelo",
		description = "Ferramenta individual do haras.",
		category = "other",
		subcategory = "ferramentas",
		rarity = "common",
		stackLimit = 1,
		maxQuantity = 3,
		maxDurability = 60,
		tradable = true,
	},
	{
		id = "pano_limpeza",
		name = "Pano de limpeza",
		description = "Consumível para o estoque de limpeza.",
		category = "other",
		subcategory = "consumiveis",
		rarity = "common",
		stackLimit = 10,
		maxQuantity = 30,
		tradable = true,
	},
}

local byId: { [string]: Item? } = {}
for _, item in ipairs(definitions) do
	assert(byId[item.id] == nil, "item duplicado no catálogo")
	if item.equipment then
		table.freeze(item.equipment)
	end
	byId[item.id] = table.freeze(item)
end

local function get(itemId: string): Item?
	return byId[itemId]
end

local function list(): { Item }
	return table.clone(definitions)
end

return table.freeze({ version = 1, get = get, list = list })
