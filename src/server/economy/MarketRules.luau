--!strict

type Prices = { buy: number, limit: number, available: boolean? }

local prices: { [string]: Prices? } = {
	feno = { buy = 12, limit = 15 }, capim = { buy = 8, limit = 15 }, racao = { buy = 25, limit = 10 },
	aveia = { buy = 18, limit = 10 }, cenoura = { buy = 10, limit = 10 }, maca = { buy = 10, limit = 10 },
	suplemento = { buy = 30, limit = 5 }, porcao_agua = { buy = 6, limit = 15 }, kit_veterinario = { buy = 60, limit = 4 },
	sela_trilha = { buy = 270, limit = 2 }, sela_marchador = { buy = 420, limit = 1 },
	cabecada_couro = { buy = 90, limit = 2 }, cabresto_corda = { buy = 45, limit = 2 },
	manta_algodao = { buy = 65, limit = 2 }, escova_macia = { buy = 45, limit = 2 },
	limpador_casco = { buy = 25, limit = 3 }, capacete_trilha = { buy = 85, limit = 1 },
	chapeu_campo = { buy = 65, limit = 2 }, botas_montaria = { buy = 120, limit = 2 },
	madeira = { buy = 15, limit = 15 }, couro = { buy = 35, limit = 10 },
	martelo = { buy = 55, limit = 2, available = false }, pano_limpeza = { buy = 9, limit = 12 },
}

local function price(itemId: string): { buy: number, sell: number, limit: number, available: boolean }?
	local rule = prices[itemId]
	if rule then
		return { buy = rule.buy, sell = math.floor(rule.buy / 2), limit = rule.limit, available = rule.available ~= false }
	end
	return nil
end

export type Valuation = {
	breedId: string, stage: string, coatId: string, health: number, bodyCondition: number,
	fitness: number, trust: number, experience: number, level: number, gait: number, specialty: number,
	potential: number, knownAncestors: number, temperamentId: string, reproductive: boolean, competitionBonus: number?,
}

export type ValuationConfig = {
	base: number, minimum: number, maximum: number,
	competitionCap: number?, breedBonus: { [string]: number }, stagePercent: { [string]: number }, cosmetics: { [string]: number },
}

local defaults: ValuationConfig = {
	base = 750, minimum = 100, maximum = 6000,
	breedBonus = { mangalarga_marchador = 250 },
	stagePercent = { newborn = 45, foal = 60, young = 80, adult = 100, senior = 65 },
	cosmetics = { alazao = 20, preto = 15, castanho = 0 },
}

local function estimate(v: Valuation, options: ValuationConfig?): number
	local cfg = options or defaults
	local foundation = cfg.base + (cfg.breedBonus[v.breedId] or 0)
	local growth = (cfg.stagePercent[v.stage] or 70) / 100
	local welfare = 0.45 + 0.40 * math.clamp(v.health, 0, 100) / 100 + 0.15 * math.clamp(v.bodyCondition, 0, 100) / 100
	local work = math.min(570, math.clamp(v.level, 1, 20) * 9 + math.sqrt(math.clamp(v.experience, 0, 21660))
		+ 2 * math.clamp(v.specialty, 0, 100) + 2 * math.clamp(v.gait, 0, 100))
	local traits = 2 * math.clamp(v.potential, 0, 100) + 2 * math.clamp(v.trust, 0, 100)
		+ math.clamp(v.fitness, 0, 100) + 15 * math.clamp(v.knownAncestors, 0, 6)
	local other = (cfg.cosmetics[v.coatId] or 0) + (if v.temperamentId == "calmo" then 30 else 0)
		+ (if v.reproductive then 70 else 0)
	local sports = math.clamp(v.competitionBonus or 0, 0, cfg.competitionCap or 800)
	return math.clamp(math.floor((foundation + work + traits + other + sports) * growth * welfare), cfg.minimum, cfg.maximum)
end

local function canSellCapture(acquiredAt: number, now: number, waitSeconds: number?): boolean
	return now - acquiredAt >= (waitSeconds or 86400)
end

return table.freeze({ price = price, estimate = estimate, canSellCapture = canSellCapture })
