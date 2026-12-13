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

local function assertEmptyChannel(raw: unknown, name: string, width: number, height: number, depth: number)
	assert(type(raw) == "table" and #raw == width, "Canal de ocupação inválido: " .. name)
	local columns = raw :: { unknown }
	local invalidOccupancy = "Ocupação de voxel inválida: " .. name
	for x = 1, width do
		local column = columns[x]
		assert(type(column) == "table" and #column == height, "Coluna de voxels inválida: " .. name)
		for y = 1, height do
			local layer = (column :: { unknown })[y]
			assert(type(layer) == "table" and #layer == depth, "Camada de voxels inválida: " .. name)
			for z = 1, depth do
				local occupancy = (layer :: { unknown })[z]
				assert(type(occupancy) == "number" and occupancy >= 0 and occupancy <= 1, invalidOccupancy)
				assert(occupancy == 0, "Terreno preexistente no espaço reservado. Nenhum voxel foi escrito.")
			end
		end
	end
end

local function assertUnoccupied(raw: unknown, width: number, height: number, depth: number)
	assert(type(raw) == "table", "Resposta inválida de ReadVoxelChannels.")
	local channels = raw :: { [string]: unknown }
	assertEmptyChannel(channels.SolidOccupancy, "SolidOccupancy", width, height, depth)
	assertEmptyChannel(channels.LiquidOccupancy, "LiquidOccupancy", width, height, depth)
end

return table.freeze({ build = build, assertUnoccupied = assertUnoccupied })
