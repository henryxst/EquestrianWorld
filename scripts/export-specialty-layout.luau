--!strict
local Plans = require("../src/shared/career/SpecialtyPlan")

print("place\ttype\tname\tx\tz\twidth\tdepth")
local function row(place: string, kind: string, name: string, x: number, z: number, width: number, depth: number)
	print(string.format("%s\t%s\t%s\t%d\t%d\t%d\t%d", place, kind, name, x, z, width, depth))
end
for _, place in ipairs({"WORLD_BREEDING","WORLD_TRAINING","WORLD_COMPETITION","WORLD_EXHIBITION"}) do
	local plan = assert(Plans.get(place))
	local ground, arena = plan.ground, plan.arena
	row(place, "ground", "Área do piloto", ground.x, ground.z, ground.w, ground.d)
	if arena then row(place, "arena", "Arena", arena.x, arena.z, arena.w, arena.d) end
	row(place, "arrival", "Chegada", plan.x, plan.z-9, 0, 0)
	row(place, "interaction", "Painel", plan.x+4, plan.z, 0, 0)
	for _, facility in ipairs(plan.facilities) do
		row(place, "facility", facility.title, facility.x, facility.z, facility.w, facility.d)
	end
end
