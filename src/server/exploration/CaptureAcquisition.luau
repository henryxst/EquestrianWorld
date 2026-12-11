--!strict

type Origin = { read id: string, read region: string, read acquiredAt: number, read originalOwner: number }
type Profile = {
	read name: string, read breedId: string, read sex: "mare" | "stallion", read bornAt: number,
	read coatId: string, read markings: { string }, read heightCm: number, read weightKg: number,
	read temperamentId: string, read attributes: { read speed: number, read endurance: number, read agility: number },
	read sireId: string?, read damId: string?,
}
type Registered = {
	read id: string, read ownerUserId: number, read profile: Profile, read captureOrigin: Origin?,
}
type Animal<G> = {
	read breedId: string, read sex: "mare" | "stallion", read bornAt: number, read coatId: string,
	read temperament: string, read height: number, read weight: number, read genome: G, read health: number, read energy: number,
}
type Intent = { read owner: number, read at: number, read trust: number }
type Vitals = { read health: number, read energy: number, read trust: number }
type Entry<G> = { read genome: G }
type Dependencies<G> = {
	read get: (string) -> Registered?,
	read register: (number, Origin, Profile, Vitals) -> Registered,
	read genetics: (number, string) -> Entry<G>?,
	read enroll: (number, string, G) -> (),
	read sameGenome: (G, G) -> boolean,
	read hasCare: (number, string) -> boolean,
	read startCare: (number, string) -> (),
}

local function new<G>(deps: Dependencies<G>)
	local function acquire(id: string, region: string, animal: Animal<G>, intent: Intent)
		local owner = intent.owner
		local horse = deps.get(id)
		if not horse then
			horse = deps.register(owner, {
				id = id, region = region, acquiredAt = intent.at, originalOwner = owner,
			}, {
				name = if animal.sex == "mare" then "Égua domesticada" else "Garanhão domesticado",
				breedId = animal.breedId, sex = animal.sex, bornAt = animal.bornAt, coatId = animal.coatId,
				markings = {}, heightCm = animal.height, weightKg = animal.weight, temperamentId = animal.temperament,
				attributes = { speed = 0, endurance = 0, agility = 0 }, sireId = nil, damId = nil,
			}, { health = animal.health, energy = animal.energy, trust = intent.trust })
		end
		horse = assert(horse, "aquisição sem registro")
		local origin = assert(horse.captureOrigin, "registro sem origem")
		assert(origin.id == id and origin.originalOwner == owner and origin.region == region
			and origin.acquiredAt == intent.at, "origem de aquisição incompatível")
		local p = horse.profile
		assert(p.breedId == animal.breedId and p.sex == animal.sex and p.bornAt == animal.bornAt
			and p.coatId == animal.coatId and p.heightCm == animal.height and p.weightKg == animal.weight
			and p.temperamentId == animal.temperament, "animal de aquisição incompatível")
		if horse.ownerUserId == owner then
			local existing = deps.genetics(owner, horse.id)
			if existing then
				assert(deps.sameGenome(existing.genome, animal.genome), "genética de aquisição incompatível")
			else
				deps.enroll(owner, horse.id, animal.genome)
			end
			if not deps.hasCare(owner, horse.id) then deps.startCare(owner, horse.id) end
		end
		return { owner = owner, region = region, at = intent.at, horseId = horse.id }
	end
	return table.freeze({ acquire = acquire })
end

return table.freeze({ new = new })
