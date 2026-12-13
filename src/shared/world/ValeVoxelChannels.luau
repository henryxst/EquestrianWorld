--!strict

export type Sample<T> = { read height: number, read water: number?, read material: T }

local function build<T>(width: number, height: number, depth: number, cell: number, deep: T, air: T,
	sample: (number, number) -> Sample<T>)
	local materials: { { { T } } } = {}
	local solids: { { { number } } } = {}
	local liquids: { { { number } } } = {}
	for x = 1, width do
		materials[x], solids[x], liquids[x] = {}, {}, {}
		for y = 1, height do
			materials[x][y], solids[x][y], liquids[x][y] = {}, {}, {}
		end
		for z = 1, depth do
			local terrain = sample(x, z)
			for y = 1, height do
				local base = (y - 1) * cell
				local solid = math.clamp((terrain.height - base) / cell, 0, 1)
				local water = if terrain.water then math.clamp((terrain.water - base) / cell, 0, 1) else 0
				materials[x][y][z] = if solid == 0 then air elseif not terrain.water and terrain.height - base > 9 then deep else terrain.material
				solids[x][y][z] = solid
				liquids[x][y][z] = math.max(0, water - solid)
			end
		end
	end
	return { SolidMaterial = materials, SolidOccupancy = solids, LiquidOccupancy = liquids }
end

return table.freeze({ build = build })
