--!strict

export type Extension = "E" | "e"
export type Agouti = "A" | "a"
export type Pair<T> = { read paternal: T, read maternal: T }
export type Genome = {
	read extension: Pair<Extension>,
	read agouti: Pair<Agouti>,
	read potential: { [string]: number },
}

local dimensions: { [string]: { min: number, max: number } } = {
	heightCm = { min = 110, max = 180 },
	weightKg = { min = 250, max = 650 },
	conformation = { min = 0, max = 100 },
	bone = { min = 0, max = 100 },
	aptitude = { min = 0, max = 100 },
	endurance = { min = 0, max = 100 },
	speed = { min = 0, max = 100 },
	agility = { min = 0, max = 100 },
	temperament = { min = 0, max = 100 },
	marchaPicada = { min = 0, max = 100 },
	marchaBatida = { min = 0, max = 100 },
}

local keys = {
	"heightCm", "weightKg", "conformation", "bone", "aptitude", "endurance", "speed",
	"agility", "temperament", "marchaPicada", "marchaBatida",
}

local function object(value: unknown): { [string]: unknown }
	assert(type(value) == "table" and getmetatable(value) == nil, "genótipo inválido")
	return value :: { [string]: unknown }
end

local function extension(value: unknown): Extension
	assert(value == "E" or value == "e", "alelo Extension inválido")
	return value
end

local function agouti(value: unknown): Agouti
	assert(value == "A" or value == "a", "alelo Agouti inválido")
	return value
end

local function validate(value: unknown): Genome
	local input = object(value)
	local e, a, p = object(input.extension), object(input.agouti), object(input.potential)
	local potential: { [string]: number } = {}
	for _, key in ipairs(keys) do
		local metric = p[key]
		local range = dimensions[key]
		assert(type(metric) == "number" and metric >= range.min and metric <= range.max and metric % 1 == 0,
			"potencial inválido: " .. key)
		potential[key] = metric
	end
	return table.freeze({
		extension = table.freeze({ paternal = extension(e.paternal), maternal = extension(e.maternal) }),
		agouti = table.freeze({ paternal = agouti(a.paternal), maternal = agouti(a.maternal) }),
		potential = table.freeze(potential),
	})
end

local function phenotype(genome: Genome): string
	if genome.extension.paternal == "e" and genome.extension.maternal == "e" then
		return "alazao"
	end
	if genome.agouti.paternal == "A" or genome.agouti.maternal == "A" then
		return "castanho"
	end
	return "preto"
end

local function founder(coat: string, height: number, weight: number): Genome
	assert(coat == "alazao" or coat == "preto" or coat == "castanho", "pelagem legada sem genótipo do piloto")
	local p: { [string]: number } = {}
	for _, key in ipairs(keys) do
		p[key] = 50
	end
	p.heightCm = math.clamp(height, dimensions.heightCm.min, dimensions.heightCm.max)
	p.weightKg = math.clamp(weight, dimensions.weightKg.min, dimensions.weightKg.max)
	return validate({
		extension = { paternal = if coat == "alazao" then "e" else "E", maternal = "e" },
		agouti = { paternal = if coat == "castanho" then "A" else "a", maternal = "a" },
		potential = p,
	})
end

local function roll(random: () -> number): number
	local value = random()
	assert(type(value) == "number" and value >= 0 and value < 1, "aleatoriedade inválida")
	return value
end

local function inherit<T>(pair: Pair<T>, random: () -> number): T
	return if roll(random) < 0.5 then pair.paternal else pair.maternal
end

local function mid(sire: Genome, dam: Genome, key: string): number
	return math.floor((sire.potential[key] + dam.potential[key]) / 2 + 0.5)
end

local function cross(sire: Genome, dam: Genome, random: () -> number, spread: number): Genome
	assert(spread >= 0 and spread <= 20 and spread % 1 == 0, "variabilidade inválida")
	local e = { paternal = inherit(sire.extension, random), maternal = inherit(dam.extension, random) }
	local a = { paternal = inherit(sire.agouti, random), maternal = inherit(dam.agouti, random) }
	local p: { [string]: number } = {}
	for _, key in ipairs(keys) do
		local range = dimensions[key]
		local offset = math.floor(roll(random) * (spread * 2 + 1)) - spread
		p[key] = math.clamp(mid(sire, dam, key) + offset, range.min, range.max)
	end
	return validate({ extension = e, agouti = a, potential = p })
end

local function has<T>(pair: Pair<T>, allele: T): boolean
	return pair.paternal == allele or pair.maternal == allele
end

local function canInherit(child: Genome, sire: Genome, dam: Genome, spread: number): boolean
	if not (has(sire.extension, child.extension.paternal) and has(dam.extension, child.extension.maternal)
		and has(sire.agouti, child.agouti.paternal) and has(dam.agouti, child.agouti.maternal)) then
		return false
	end
	for _, key in ipairs(keys) do
		local range = dimensions[key]
		local mean = mid(sire, dam, key)
		if child.potential[key] < math.max(range.min, mean - spread)
			or child.potential[key] > math.min(range.max, mean + spread) then
			return false
		end
	end
	return true
end

local function same(first: Genome, second: Genome): boolean
	if first.extension.paternal ~= second.extension.paternal or first.extension.maternal ~= second.extension.maternal
		or first.agouti.paternal ~= second.agouti.paternal or first.agouti.maternal ~= second.agouti.maternal then
		return false
	end
	for _, key in ipairs(keys) do
		if first.potential[key] ~= second.potential[key] then return false end
	end
	return true
end

local function size(genome: Genome): (number, number)
	return genome.potential.heightCm, genome.potential.weightKg
end

return table.freeze({
	validate = validate, phenotype = phenotype, founder = founder, cross = cross, canInherit = canInherit,
	size = size, roll = roll, same = same,
})
