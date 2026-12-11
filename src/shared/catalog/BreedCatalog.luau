--!strict

export type Breed = {
	read id: string,
	read name: string,
}

local MANGALARGA_MARCHADOR = table.freeze({
	id = "mangalarga_marchador",
	name = "Mangalarga Marchador",
})

local breeds: { [string]: Breed? } = {
	[MANGALARGA_MARCHADOR.id] = MANGALARGA_MARCHADOR,
}

local function get(breedId: string): Breed?
	return breeds[breedId]
end

local supportedBaseCoats: { [string]: { [string]: boolean? }? } = {
	mangalarga_marchador = { alazao = true, preto = true, castanho = true },
}

local function allowsBreedingCoat(breedId: string, coatId: string): boolean
	local allowed = supportedBaseCoats[breedId]
	return allowed ~= nil and allowed[coatId] == true
end

return table.freeze({ get = get, allowsBreedingCoat = allowsBreedingCoat })
