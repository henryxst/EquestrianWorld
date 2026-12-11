--!strict

export type Facility = {
	read code: string, read name: string, read category: string, read cost: number, read footprint: number,
	read slots: number, read plantel: number, read storage: number, read comfort: number,
	read environment: string, read requires: string?, read training: string?, read interaction: string,
}

local function facility(code: string, name: string, category: string, cost: number, footprint: number, slots: number,
	plantel: number, storage: number, comfort: number, environment: string, requires: string?, training: string?,
	interaction: string): Facility
	return table.freeze({
		code = code, name = name, category = category, cost = cost, footprint = footprint, slots = slots,
		plantel = plantel, storage = storage, comfort = comfort, environment = environment,
		requires = requires, training = training, interaction = interaction,
	})
end

local items: { Facility } = {
	facility("baia", "Baia", "alojamento", 240, 4, 2, 2, 0, 75, "shelter", nil, nil, "descanso"),
	facility("piquete", "Piquete", "manejo", 160, 5, 2, 2, 0, 55, "pasture", nil, nil, "descanso"),
	facility("pastagem", "Pastagem", "manejo", 220, 6, 2, 2, 0, 60, "pasture", nil, nil, "pastejo"),
	facility("redondel", "Redondel", "treinamento", 210, 4, 1, 0, 0, 50, "pasture", nil, "ground", "treinamento"),
	facility("pista_treino", "Pista de treinamento", "treinamento", 320, 6, 1, 0, 0, 55, "pasture", "redondel", "general", "treinamento"),
	facility("pista_marcha", "Pista de marcha", "treinamento", 340, 6, 1, 0, 0, 55, "pasture", "redondel", "gait", "treinamento"),
	facility("maternidade", "Maternidade", "reproducao", 300, 5, 1, 1, 0, 85, "shelter", "baia", nil, "nascimento"),
	facility("selaria", "Selaria", "estoque", 145, 2, 0, 0, 3, 0, "shelter", nil, nil, "estoque"),
	facility("deposito", "Depósito", "estoque", 180, 3, 0, 0, 8, 0, "shelter", nil, nil, "estoque"),
	facility("bebedouro", "Bebedouro", "suprimento", 85, 1, 0, 0, 0, 0, "shelter", nil, nil, "agua"),
	facility("comedouro", "Comedouro", "suprimento", 85, 1, 0, 0, 0, 0, "shelter", nil, nil, "alimentacao"),
	facility("veterinaria", "Área veterinária", "recuperacao", 300, 4, 1, 0, 0, 90, "shelter", "baia", nil, "recuperacao"),
	facility("reproducao", "Centro de reprodução", "reproducao", 430, 5, 2, 0, 0, 70, "shelter", "maternidade", nil, "reproducao"),
	facility("sede", "Casa sede", "administracao", 200, 2, 0, 0, 0, 0, "shelter", nil, nil, "administracao"),
	facility("cerca", "Cerca", "perimetro", 55, 1, 0, 0, 0, 0, "pasture", nil, nil, "limite"),
	facility("portao", "Portão", "perimetro", 65, 1, 0, 0, 0, 0, "pasture", "cerca", nil, "acesso"),
}

local facilities: { [string]: Facility? } = {}
for _, item in ipairs(items) do facilities[item.code] = item end

local PROPERTY_TYPES: { [string]: string? } = {
	sitio = "Pequeno sítio", fazenda = "Fazenda", haras = "Haras", centro_treinamento = "Centro de treinamento",
	centro_reproducao = "Centro de reprodução", centro_equestre = "Centro equestre",
}

local REGIONS: { [string]: boolean? } = { campos = true, pastagens = true, florestas = true, montanhas = true,
	vales = true, cerrado = true, planicies = true, rural = true, especial = true }

local function getFacility(code: string): Facility?
	return facilities[code]
end

local function fitsTraining(mode: string, activity: string): boolean
	if mode == "ground" then
		return activity == "doma_racional" or activity == "trabalho_chao" or activity == "caminhada"
			or activity == "circulo" or activity == "agilidade" or activity == "obediencia" or activity == "equilibrio"
	end
	if mode == "gait" then
		return activity == "marcha_picada" or activity == "marcha_batida" or activity == "transicoes"
	end
	return mode == "general" and activity ~= "marcha_picada" and activity ~= "marcha_batida"
end

return table.freeze({
	getFacility = getFacility, facilities = table.freeze(items), propertyTypes = table.freeze(PROPERTY_TYPES),
	regions = table.freeze(REGIONS), fitsTraining = fitsTraining,
})
