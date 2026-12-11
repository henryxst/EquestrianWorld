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

return table.freeze({ get = get })
