--!strict

export type Region = {
	read id: string, read name: string, read biome: string, read environment: string, read breedId: string,
	read capacity: number, read interval: number, read lifetime: number, read sensitivity: number, read gated: boolean,
	read weights: { number },
}

local function region(
	id: string, name: string, biome: string, environment: string, capacity: number, interval: number,
	sensitivity: number, gated: boolean, weights: { number }
): Region
	return table.freeze({
		id = id, name = name, biome = biome, environment = environment, breedId = "mangalarga_marchador",
		capacity = capacity, interval = interval, lifetime = 600, sensitivity = sensitivity, gated = gated,
		weights = table.freeze(weights),
	})
end

local regions: { Region } = {
	region("campos", "Campos do Horizonte", "campo", "Área aberta com vento moderado.", 3, 90, 0, false, {70,20,8,1,1}),
	region("pastagens", "Pastagens da Colina", "pastagem", "Área aberta com pouca cobertura.", 3, 100, 0, false, {73,19,6,1,1}),
	region("florestas", "Mata das Nascentes", "floresta", "Cobertura densa e visibilidade variável.", 2, 130, 5, false, {64,23,10,2,1}),
	region("montanhas", "Serra da Neblina", "montanha", "Relevo recortado com pouco abrigo.", 2, 160, 8, true, {58,25,12,4,1}),
	region("vales", "Vale das Águas", "vale", "Abrigo e vento mais fraco.", 2, 120, 1, false, {69,21,8,1,1}),
	region("cerrado", "Chapada do Capim Dourado", "cerrado", "Cobertura irregular e solo aberto.", 2, 150, 4, false, {61,24,11,3,1}),
	region("planicies", "Planície do Sol", "planície", "Terreno aberto e boa visibilidade.", 3, 100, 2, false, {72,19,7,1,1}),
	region("rural", "Vargem Rural", "rural", "Trilhas cercadas e ruído distante.", 2, 130, 3, false, {75,17,6,1,1}),
	region("especial", "Refúgio das Pedras Claras", "especial", "Refúgio de acesso controlado.", 1, 240, 10, true, {50,27,16,5,2}),
}

local byId: { [string]: Region? } = {}
for _, item in ipairs(regions) do byId[item.id] = item end

local function get(id: string): Region?
	return byId[id]
end

local function list(): { Region }
	return table.clone(regions)
end

return table.freeze({ get = get, list = list })
