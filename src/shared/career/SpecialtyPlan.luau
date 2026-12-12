--!strict

export type Facility = { read id: string, read title: string, read x: number, read z: number, read w: number, read d: number }
export type Area = { read x: number, read z: number, read w: number, read d: number }
export type Plan = { read route: string, read title: string, read x: number, read z: number,
	read ground: Area, read arena: Area?, read facilities: { Facility } }

local standard = table.freeze({ x = 0, z = 0, w = 142, d = 118 })

local plans: { [string]: Plan } = {
	WORLD_BREEDING = {
		route = "breeding", title = "Manejo reprodutivo", x = 0, z = 2, ground = standard,
		facilities = {
			{ id = "reproduction", title = "Atendimento reprodutivo", x = -25, z = -20, w = 19, d = 15 },
			{ id = "maternity", title = "Maternidade", x = 23, z = -20, w = 22, d = 15 },
			{ id = "pedigree", title = "Arquivo de genealogia", x = -25, z = 22, w = 16, d = 12 },
		},
	},
	WORLD_COMPETITION = {
		route = "competitions", title = "Inscrições e resultados", x = 0, z = 2, ground = standard,
		arena = { x = 0, z = 28, w = 46, d = 30 },
		facilities = {
			{ id = "registration", title = "Secretaria", x = -25, z = -20, w = 17, d = 14 },
			{ id = "pens", title = "Baias temporárias", x = 27, z = -20, w = 22, d = 15 },
		},
	},
	WORLD_TRAINING = {
		route = "training", title = "Sessões de treinamento", x = -42, z = 82,
		ground = { x = -32, z = 54, w = 142, d = 176 }, arena = { x = -42, z = 96, w = 46, d = 30 },
		facilities = {
			{ id = "reception", title = "Recepção do centro", x = -76, z = 66, w = 15, d = 12 },
			{ id = "conditioning", title = "Apoio ao condicionamento", x = -8, z = 66, w = 15, d = 12 },
		},
	},
	WORLD_EXHIBITION = {
		route = "career", title = "Exposição e carreira", x = 0, z = 2, ground = standard,
		facilities = {
			{ id = "showroom", title = "Pavilhão de exposições", x = -26, z = -22, w = 21, d = 15 },
			{ id = "auction", title = "Leilões · em preparação", x = 26, z = -22, w = 21, d = 15 },
		},
	},
}
for _, plan in pairs(plans) do
	for _, row in ipairs(plan.facilities) do table.freeze(row) end
	table.freeze(plan.facilities)
	if not table.isfrozen(plan.ground) then table.freeze(plan.ground) end
	if plan.arena then table.freeze(plan.arena) end
	table.freeze(plan)
end

return table.freeze({ get = function(place: string): Plan? return plans[place] end })
