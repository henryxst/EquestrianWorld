--!strict

local Catalog = require("./CompetitionCatalog")

export type Horse = Catalog.Horse
type Category = Catalog.Category
type Score = Catalog.Score
type Performance = Catalog.Performance
type Object = { [string]: unknown }
type Phase = "programada" | "inscricoes_abertas" | "inscricoes_encerradas" | "preparacao" | "em_andamento"
	| "em_avaliacao" | "finalizada" | "cancelada"
type Payment = "entry" | "refund" | "award"

export type Dependencies = {
	read now: () -> number,
	read organizer: (number) -> boolean,
	read region: (string) -> boolean,
	read breed: (string) -> boolean,
	read horse: (number, string) -> Horse?,
	read property: (number) -> string?,
	read performance: (string, number, string, string) -> Performance,
	read pay: (number, string, Payment, number) -> (),
	read receipt: (number, string, Payment, number) -> boolean,
	read effort: (number, string, string, number, number) -> (),
}

export type Definition = {
	read id: string, read name: string, read mode: string, read region: string, read category: Category,
	read organizer: number, read opens: number, read closes: number, read prepares: number, read starts: number, read ends: number,
	read minimum: number, read maximum: number, read fee: number, read payoutPercent: number,
}
type Entry = {
	read owner: number, read horse: string, read at: number, read withdrawn: number?, read connected: boolean,
	read property: string?, read breeder: number?, read horseProperty: string?, read ownership: string?,
}
type Event = {
	definition: Definition, entries: { [number]: Entry }, began: number?, evaluated: number?,
	finished: number?, cancelled: number?, scores: { [number]: Score }, exclusions: { [number]: string }, at: number,
}
export type Standing = {
	read owner: number, read horse: string, read score: Score, read place: number?,
	read award: number, read points: number, read recognition: string?,
}
type SeasonRow = { horse: string, owner: number, points: number, finals: number, qualified: boolean }
type HistoryRow = { event: string, mode: string, category: string, at: number, result: Standing }
type Title = { season: string, horse: string, owner: number, title: string }
type SavedEvent = {
	definition: Definition, entries: { [string]: Entry }, scores: { [string]: Score }, began: number?,
	evaluated: number?, finished: number?, cancelled: number?, at: number, exclusions: { [string]: string },
}
type Season = { read id: string, read label: string, read organizer: number, read stages: { string } }

local MAX = 9_007_199_254_740_991
local VERSION = 1
local DAY = 86400
local integer = Catalog.integer
local points = { 10, 6, 3 }
local recognitions = { "trofeu", "medalha", "faixa" }
local shares = { 60, 30, 10 }
local specialties = { marcha_picada = true, marcha_batida = true, enduro = true, adestramento = true,
	salto = true, tres_tambores = true }
local reasons: { [string]: boolean? } = {
	raca_ou_sexo = true, maturidade = true, treinamento = true, ocupado = true, equipamento = true,
	condicao = true, propriedade = true, desconectado = true, abandono = true, interrupcao = true, faltas = true, percurso_incompleto = true,
}

local function identifier(raw: unknown, label: string, size: number?): string
	assert(type(raw) == "string" and #raw <= (size or 64) and string.match(raw, "^[%w][%w_%-]*$"), label .. " inválido")
	return raw
end

local function label(raw: unknown): string
	assert(type(raw) == "string" and #raw <= 80 and utf8.len(raw) ~= nil and string.find(raw, "%S")
		and not string.find(raw, "%c"), "nome inválido")
	return raw
end

local function user(raw: unknown): number return integer(raw, 1, MAX, "jogador") end
local function object(raw: unknown): Object
	assert(type(raw) == "table" and getmetatable(raw) == nil, "tabela simples exigida")
	return raw :: Object
end
local function list(raw: unknown, maximum: number): { unknown }
	local data = object(raw) :: { unknown }
	local length = #data
	assert(length <= maximum, "lista excede limite")
	local count = 0
	for key in pairs(data) do integer(key, 1, length, "índice"); count += 1 end
	assert(count == length, "lista descontínua")
	return data
end

local function active(e: Event): { Entry }
	local rows: { Entry } = {}
	for _, entry in pairs(e.entries) do if not entry.withdrawn then table.insert(rows, entry) end end
	table.sort(rows, function(a: Entry, b: Entry) return a.owner < b.owner end)
	return rows
end

local function phase(e: Event, now: number): Phase
	local d = e.definition
	if e.cancelled then return "cancelada" end
	if e.finished then return "finalizada" end
	if e.evaluated or (e.began and now >= d.ends) then return "em_avaliacao" end
	if e.began then return "em_andamento" end
	if now >= d.prepares then return "preparacao" end
	if now >= d.closes then return "inscricoes_encerradas" end
	if now >= d.opens then return "inscricoes_abertas" end
	return "programada"
end

local function key(event: string, kind: Payment): string
	local prefixes: { [Payment]: string } = { entry = "ce_", refund = "cr_", award = "ca_" }
	return prefixes[kind] .. event
end

local function ordered(e: Event): { Standing }
	local mode = Catalog.modes[e.definition.mode]
	local entries = active(e)
	table.sort(entries, function(a: Entry, b: Entry)
		local first, second = e.scores[a.owner], e.scores[b.owner]
		if (first.reason ~= nil) ~= (second.reason ~= nil) then return first.reason == nil end
		if first.total ~= second.total then return first.total > second.total end
		if first.penalty ~= second.penalty then return first.penalty < second.penalty end
		for _, metric in ipairs(mode.order) do
			local x, y = first.criteria[metric] or 0, second.criteria[metric] or 0
			if x ~= y then return x > y end
		end
		if a.at ~= b.at then return a.at < b.at end
		return a.horse < b.horse
	end)
	local qualified = 0
	for _, entry in ipairs(entries) do if not e.scores[entry.owner].reason then qualified += 1 end end
	local competitive = qualified >= e.definition.minimum
	local pool = math.floor(#entries * e.definition.fee * e.definition.payoutPercent / 100)
	local result: { Standing } = {}
	for i, entry in ipairs(entries) do
		local score = e.scores[entry.owner]
		local place = if score.reason then nil else i
		table.insert(result, table.freeze({
			owner = entry.owner, horse = entry.horse, score = score, place = place,
			award = if competitive and place then math.floor(pool * (shares[place] or 0) / 100) else 0,
			points = if competitive and place then points[place] or 1 else 0,
			recognition = if competitive and place then recognitions[place] else nil,
		}))
	end
	return result
end

local function new(deps: Dependencies)
	local events: { [string]: Event } = {}
	local seasons: { [string]: Season } = {}
	local observed = 0
	local busy = false

	local function now(): number
		return integer(deps.now(), observed, MAX, "relógio regressivo")
	end

	local function exclusive<T>(operation: (number) -> T): T
		assert(not busy, "operação de competição em andamento")
		busy = true
		local ok, result = pcall(function()
			local stamp = now()
			observed = stamp
			return operation(stamp)
		end)
		busy = false
		if not ok then error(result, 0) end
		return result
	end

	local function event(id: string): Event
		return assert(events[identifier(id, "evento", 28)], "evento inexistente")
	end

	local function admin(actor: number, e: Event?)
		assert(deps.organizer(user(actor)) and (not e or e.definition.organizer == actor), "organizador não autorizado")
	end

	local function category(raw: unknown): Category
		local item = object(raw)
		local tier, sex = item.tier, item.sex
		assert(tier == "iniciante" or tier == "aberta", "categoria inválida")
		assert(sex == nil or sex == "mare" or sex == "stallion", "sexo inválido")
		local breed = if item.breed == nil then nil else identifier(item.breed, "raça")
		assert(not breed or deps.breed(breed), "raça inválida")
		local minAge = integer(item.minAge or 0, 0, MAX, "idade mínima")
		local minLevel = integer(item.minLevel or 1, 1, 20, "nível mínimo")
		local specialization = if item.specialization == nil then nil else identifier(item.specialization, "especialização")
		assert(not specialization or specialties[specialization], "especialização inválida")
		local maxLevel = if item.maxLevel == nil then nil else integer(item.maxLevel, minLevel, 20, "nível máximo")
		assert((tier == "iniciante" and minLevel <= 3) or (tier == "aberta" and (not maxLevel or maxLevel >= 4)),
			"nível incompatível com a categoria")
		return table.freeze({ tier = tier, sex = sex, breed = breed, specialization = specialization, minAge = minAge,
			maxAge = if item.maxAge == nil then nil else integer(item.maxAge, minAge, MAX, "idade máxima"),
			minLevel = minLevel, maxLevel = maxLevel })
	end

	local function definition(raw: unknown, organizer: number, earliest: number): Definition
		local data = object(raw)
		local mode = identifier(data.mode, "modalidade")
		assert(Catalog.modes[mode] and Catalog.modes[mode].pilot, "modalidade ainda indisponível")
		local region = identifier(data.region, "região")
		assert(deps.region(region), "região desconhecida")
		local opens = integer(data.opens, earliest, MAX - 4, "abertura")
		local closes = integer(data.closes, opens + 1, MAX - 3, "encerramento")
		local prepares = integer(data.prepares, closes + 1, MAX - 2, "preparação")
		local starts = integer(data.starts, prepares + 1, MAX - 1, "início")
		local ends = integer(data.ends, starts + 1, MAX, "fim")
		local minimum = integer(data.minimum, 2, 24, "mínimo")
		return table.freeze({
			id = identifier(data.id, "evento", 28), name = label(data.name), mode = mode, region = region,
			category = category(data.category), organizer = organizer, opens = opens, closes = closes, prepares = prepares,
			starts = starts, ends = ends, minimum = minimum, maximum = integer(data.maximum, minimum, 24, "máximo"),
			fee = integer(data.fee, 0, 500, "taxa"),
			payoutPercent = integer(data.payoutPercent, 0, 75, "percentual de prêmio"),
		})
	end

	local function create(actor: number, raw: unknown): Definition
		return exclusive(function(stamp)
			admin(actor)
			local d = definition(raw, actor, stamp)
			assert(not events[d.id], "evento duplicado")
			events[d.id] = { definition = d, entries = {}, scores = {}, exclusions = {}, at = stamp }
			return d
		end)
	end

	local function payment(e: Event, owner: number, action: Payment, value: number)
		if value == 0 then return end
		local request = key(e.definition.id, action)
		local ok, problem = pcall(deps.pay, owner, request, action, value)
		if not ok and not deps.receipt(owner, request, action, value) then error(problem, 0) end
	end

	local function eligibility(actor: number, id: string, horse: string): string?
		local d = event(id).definition
		local sample = deps.horse(user(actor), identifier(horse, "cavalo"))
		return if sample then Catalog.eligibility(Catalog.modes[d.mode], d.category, sample) else "propriedade"
	end

	local function enter(actor: number, id: string, horse: string): Entry
		return exclusive(function(stamp): Entry
			user(actor)
			identifier(horse, "cavalo")
			local e = event(id)
			local existing, d = e.entries[actor], e.definition
			if existing then
				assert(existing.horse == horse and not existing.withdrawn, "inscrição duplicada ou cancelada")
				return existing
			end
			assert(phase(e, stamp) == "inscricoes_abertas" and stamp < d.closes, "inscrições encerradas")
			assert(#active(e) < d.maximum, "evento lotado")
			for otherId, other in pairs(events) do
				local interval = other.definition
				if otherId ~= id and not other.cancelled and (other.began or stamp < interval.ends)
					and d.starts - interval.ends < DAY / 24 and interval.starts - d.ends < DAY / 24 then
					for _, listed in pairs(other.entries) do
						assert(listed.withdrawn or (listed.owner ~= actor and listed.horse ~= horse),
							"participação simultânea ou em recuperação")
					end
				end
			end
			local sample = assert(deps.horse(actor, horse), "propriedade")
			local rejected = Catalog.eligibility(Catalog.modes[d.mode], d.category, sample)
			assert(not rejected, rejected)
			local entry: Entry = table.freeze({ owner = actor, horse = horse, at = stamp, connected = true, withdrawn = nil,
				property = deps.property(actor), breeder = sample.breeder, horseProperty = sample.horseProperty,
				ownership = sample.ownership })
			payment(e, actor, "entry", d.fee)
			e.entries[actor], e.at = entry, stamp
			return entry
		end)
	end

	local function withdraw(actor: number, id: string): boolean
		return exclusive(function(stamp)
			local e = event(id)
			local entry = assert(e.entries[user(actor)], "inscrição inexistente")
			if entry.withdrawn then return true end
			assert(not e.cancelled and stamp < e.definition.closes, "prazo de cancelamento encerrado")
			local nextEntry = { owner = entry.owner, horse = entry.horse, at = entry.at, connected = entry.connected,
				withdrawn = stamp, property = entry.property, breeder = entry.breeder, horseProperty = entry.horseProperty,
				ownership = entry.ownership }
			payment(e, actor, "refund", e.definition.fee)
			e.entries[actor], e.at = table.freeze(nextEntry), stamp
			return true
		end)
	end

	local function connected(actor: number, id: string, online: boolean): boolean
		return exclusive(function(stamp)
			assert(type(online) == "boolean", "presença inválida")
			local e = event(id)
			local entry = assert(e.entries[user(actor)], "inscrição inexistente")
			assert(not entry.withdrawn and not e.cancelled and not e.evaluated and stamp < e.definition.ends,
				"participação encerrada")
			local nextEntry = { owner = entry.owner, horse = entry.horse, at = entry.at, connected = online,
				withdrawn = entry.withdrawn, property = entry.property, breeder = entry.breeder, horseProperty = entry.horseProperty,
				ownership = entry.ownership }
			e.entries[actor], e.at = table.freeze(nextEntry), stamp
			return online
		end)
	end

	local function refund(e: Event)
		for _, entry in ipairs(active(e)) do payment(e, entry.owner, "refund", e.definition.fee) end
	end

	local function cancel(actor: number, id: string): boolean
		return exclusive(function(stamp)
			local e = event(id)
			admin(actor, e)
			assert(not e.began, "prova já iniciada")
			e.cancelled, e.at = e.cancelled or stamp, stamp
			refund(e)
			return true
		end)
	end

	local function checkEntry(e: Event, entry: Entry): (string?, Horse?)
		local horse = deps.horse(entry.owner, entry.horse)
		if not horse or horse.ownership ~= entry.ownership then return "propriedade", nil end
		return Catalog.eligibility(Catalog.modes[e.definition.mode], e.definition.category, horse), horse
	end

	local function begin(actor: number, id: string): Phase
		return exclusive(function(stamp)
			local e = event(id)
			admin(actor, e)
			local d = e.definition
			assert(stamp >= d.starts, "início antecipado")
			if e.began then return phase(e, stamp) end
			if e.cancelled or stamp >= d.ends or #active(e) < d.minimum then
				e.cancelled, e.at = e.cancelled or stamp, stamp
				refund(e)
				return "cancelada"
			end
			local exclusions: { [number]: string } = {}
			for _, entry in ipairs(active(e)) do
				local excluded = checkEntry(e, entry)
				if excluded then exclusions[entry.owner] = excluded end
			end
			e.exclusions, e.began, e.at = exclusions, stamp, stamp
			return "em_andamento"
		end)
	end

	local function stop(actor: number, id: string, participant: number?): boolean
		return exclusive(function(stamp)
			local e = event(id)
			local owner = user(participant or actor)
			user(actor)
			if owner ~= actor then admin(actor, e) end
			assert(e.began and not e.evaluated and stamp < e.definition.ends, "prova fora de andamento")
			local entry = assert(e.entries[owner], "inscrição inexistente")
			assert(not entry.withdrawn, "participação encerrada")
			e.exclusions[owner] = e.exclusions[owner] or (if owner == actor then "abandono" else "interrupcao")
			e.at = stamp
			return true
		end)
	end

	local function assess(actor: number, id: string): { Standing }
		return exclusive(function(stamp)
			local e = event(id)
			admin(actor, e)
			local d = e.definition
			assert(e.began and stamp >= d.ends and not e.cancelled, "avaliação antecipada")
			if not e.evaluated then
				local mode = Catalog.modes[d.mode]
				local scores: { [number]: Score } = {}
				for _, entry in ipairs(active(e)) do
					local reason, horse = checkEntry(e, entry)
					local rejected = e.exclusions[entry.owner] or (if not entry.connected then "desconectado" else reason)
					if rejected or not horse then
						scores[entry.owner] = Catalog.marker(rejected or "propriedade")
					else
						scores[entry.owner] = Catalog.evaluate(mode, horse, deps.performance(id, entry.owner, entry.horse, d.mode))
					end
				end
				e.scores, e.evaluated, e.at = scores, stamp, stamp
			end
			return ordered(e)
		end)
	end

	local function settleResults(e: Event, rows: { Standing })
		local mode = Catalog.modes[e.definition.mode]
		for _, row in ipairs(rows) do
			if row.place then
				if mode.mounted then
					deps.effort(row.owner, row.horse, e.definition.id, if mode.endurance then 22 else 10,
						if mode.endurance then 18 else 8)
				end
				payment(e, row.owner, "award", row.award)
			end
		end
	end

	local function finalize(actor: number, id: string): { Standing }
		return exclusive(function(stamp)
			local e = event(id)
			admin(actor, e)
			assert(e.evaluated and not e.cancelled, "avaliação pendente")
			local rows = ordered(e)
			settleResults(e, rows)
			e.finished, e.at = e.finished or stamp, stamp
			return rows
		end)
	end

	local function view(id: string)
		local e = event(id)
		return { definition = e.definition, state = phase(e, now()), entrants = #active(e),
			startedAt = e.began, resultAt = e.finished, cancelledAt = e.cancelled,
			results = if e.finished then ordered(e) else ({} :: { Standing }) }
	end

	type View = typeof(view(""))
	local function registered(actor: number, id: string): boolean
		local entry = event(id).entries[user(actor)]
		return entry ~= nil and entry.withdrawn == nil
	end

	local function browse(mode: string?, tier: string?)
		local result: { View } = {}
		for id, e in pairs(events) do
			local d = e.definition
			if (not mode or d.mode == mode) and (not tier or d.category.tier == tier) then table.insert(result, view(id)) end
		end
		table.sort(result, function(a: View, b: View)
			return if a.definition.starts == b.definition.starts then a.definition.id < b.definition.id
				else a.definition.starts < b.definition.starts
		end)
		return result
	end

	local function history(subject: string?, player: number?)
		local result: { HistoryRow } = {}
		for id, e in pairs(events) do
			if e.finished then
				for _, row in ipairs(ordered(e)) do
					if (subject and row.horse == subject) or (player and row.owner == player) then
						table.insert(result, { event = id, mode = e.definition.mode, category = e.definition.category.tier,
							at = e.definition.ends, result = row })
					end
				end
			end
		end
		table.sort(result, function(a: HistoryRow, b: HistoryRow) return if a.at == b.at then a.event < b.event else a.at < b.at end)
		return result
	end

	local function seasonDefinition(raw: unknown, actor: number, source: { [string]: Event }): Season
		local data = object(raw)
		local stages: { string } = {}
		local previous: Definition? = nil
		local lead: Definition? = nil
		for _, value in ipairs(list(data.stages, 10)) do
			local id = identifier(value, "etapa", 28)
			local d = assert(source[id], "etapa inexistente").definition
			assert(d.organizer == actor and (not previous or previous.ends < d.opens), "etapas incompatíveis")
			if lead then
				local a, b = lead.category, d.category
				assert(d.mode == lead.mode and a.tier == b.tier and a.breed == b.breed and a.sex == b.sex
					and a.minAge == b.minAge and a.maxAge == b.maxAge and a.minLevel == b.minLevel
					and a.maxLevel == b.maxLevel and a.specialization == b.specialization, "categorias diferentes na temporada")
			end
			lead, previous = lead or d, d
			table.insert(stages, id)
		end
		assert(#stages >= 2, "campeonato exige seletiva e final")
		return table.freeze({ id = identifier(data.id, "temporada", 28), label = label(data.label), organizer = actor,
			stages = table.freeze(stages) })
	end

	local function oneSeason(candidate: Season, source: { [string]: Season })
		assert(not source[candidate.id], "temporada duplicada")
		for _, season in pairs(source) do
			for _, id in ipairs(candidate.stages) do
				assert(not table.find(season.stages, id), "etapa já vinculada")
			end
		end
	end

	local function createSeason(actor: number, raw: unknown): Season
		return exclusive(function(stamp)
			admin(actor)
			local definition = seasonDefinition(raw, actor, events)
			assert(stamp < event(definition.stages[1]).definition.opens, "temporada já aberta")
			oneSeason(definition, seasons)
			seasons[definition.id] = definition
			return definition
		end)
	end

	local function championship(id: string)
		local season = assert(seasons[identifier(id, "temporada", 28)], "temporada inexistente")
		local seasonPoints: { [string]: SeasonRow } = {}
		local complete = true
		local finalId = season.stages[#season.stages]
		for _, stage in ipairs(season.stages) do
			local e = event(stage)
			if not e.finished and not e.cancelled then complete = false end
			if e.finished then
				for _, row in ipairs(ordered(e)) do
					if row.points > 0 then
						local keyForHorse = string.format("%.0f_%s", row.owner, row.horse)
						local result = seasonPoints[keyForHorse] or { horse = row.horse, owner = row.owner,
							points = 0, finals = MAX, qualified = false }
						result.points += row.points
						if stage == finalId then result.finals = assert(row.place) else result.qualified = true end
						seasonPoints[keyForHorse] = result
					end
				end
			end
		end
		local ranked: { SeasonRow } = {}
		for _, row in pairs(seasonPoints) do table.insert(ranked, row) end
		table.sort(ranked, function(a: SeasonRow, b: SeasonRow)
			local eligibleA, eligibleB = a.qualified and a.finals < MAX, b.qualified and b.finals < MAX
			if complete and eligibleA ~= eligibleB then return eligibleA end
			if a.points ~= b.points then return a.points > b.points end
			if a.finals ~= b.finals then return a.finals < b.finals end
			if a.owner ~= b.owner then return a.owner < b.owner end
			return a.horse < b.horse
		end)
		local champion, reserve = ranked[1], ranked[2]
		return { definition = season, rows = ranked, complete = complete,
			champion = if complete and champion and champion.qualified and champion.finals < MAX then champion else nil,
			reserve = if complete and reserve and reserve.qualified and reserve.finals < MAX then reserve else nil }
	end

	local function titles(horse: string?, owner: number?)
		local result: { Title } = {}
		for id in pairs(seasons) do
			local ranking = championship(id)
			for _, designation in ipairs({ "champion", "reserve" }) do
				local row = if designation == "champion" then ranking.champion else ranking.reserve
				if row and ((horse and row.horse == horse) or (owner and row.owner == owner)) then
					table.insert(result, { season = id, horse = row.horse, owner = row.owner, title = designation })
				end
			end
		end
		table.sort(result, function(a: Title, b: Title) return a.season < b.season end)
		return result
	end

	local function reputation(property: string): number
		identifier(property, "propriedade")
		local earned: { [number]: number } = {}
		for _, e in pairs(events) do
			if e.finished then
				local day = math.floor(e.definition.ends / DAY)
				for _, row in ipairs(ordered(e)) do
					local entry = e.entries[row.owner]
					if row.points > 0 then
						local current = if entry.property == property then (if row.place == 1 then 4 else 2) else 0
						local origin = if entry.horseProperty == property then 1 else 0
						earned[day] = math.min(6, (earned[day] or 0) + current + origin)
					end
				end
			end
		end
		for id in pairs(seasons) do
			local result = championship(id)
			if result.champion then
				local finalEvent = event(result.definition.stages[#result.definition.stages])
				local day = math.floor(finalEvent.definition.ends / DAY)
				if finalEvent.entries[result.champion.owner].property == property then
					earned[day] = math.min(6, (earned[day] or 0) + 2)
				end
			end
		end
		local total = 0
		for _, value in pairs(earned) do total += value end
		return math.min(total, 100)
	end

	local function ranking(mode: string?, tier: string?)
		if mode then assert(Catalog.modes[identifier(mode, "modalidade")], "modalidade inexistente") end
		assert(tier == nil or tier == "iniciante" or tier == "aberta", "categoria inválida")
		type RankingRow = { horse: string, points: number, wins: number }
		local byHorse: { [string]: RankingRow } = {}
		local counted: { [string]: { [number]: Standing } } = {}
		for _, e in pairs(events) do
			local d = e.definition
			if e.finished and (not mode or mode == d.mode) and (not tier or tier == d.category.tier) then
				local day = math.floor(d.ends / DAY)
				for _, row in ipairs(ordered(e)) do
					if row.points > 0 then
						local previous = counted[row.horse] or {}
						local best = previous[day]
						if not best or best.points < row.points then previous[day] = row end
						counted[row.horse] = previous
					end
				end
			end
		end
		for horse, entries in pairs(counted) do
			local total, wins = 0, 0
			for _, row in pairs(entries) do
				total += row.points
				if row.place == 1 then wins += 1 end
			end
			byHorse[horse] = { horse = horse, points = total, wins = wins }
		end
		local result: { RankingRow } = {}
		for _, row in pairs(byHorse) do table.insert(result, row) end
		table.sort(result, function(a: RankingRow, b: RankingRow)
			if a.points ~= b.points then return a.points > b.points end
			if a.wins ~= b.wins then return a.wins > b.wins end
			return a.horse < b.horse
		end)
		return result
	end

	local function valueBonus(horse: string): number
		local days: { [number]: number } = {}
		for _, item in ipairs(history(identifier(horse, "cavalo"), nil)) do
			if item.result.points > 0 then
				local day = math.floor(item.at / DAY)
				days[day] = math.max(days[day] or 0, if item.result.place == 1 then 135 else 45)
			end
		end
		local amount = 0
		for _, value in pairs(days) do amount += value end
		return math.min(800, amount + #titles(horse, nil) * 100)
	end

	local function snapshot()
		local rows: { SavedEvent } = {}
		local competitions: { Season } = {}
		for _, e in pairs(events) do
			local entrants, scores, exclusions = {}, {}, {}
			for owner, entry in pairs(e.entries) do
				local ownerKey = string.format("%.0f", owner)
				entrants[ownerKey], scores[ownerKey], exclusions[ownerKey] = entry, e.scores[owner], e.exclusions[owner]
			end
			table.insert(rows, {
				definition = e.definition, entries = entrants, scores = scores, began = e.began, evaluated = e.evaluated,
				finished = e.finished, cancelled = e.cancelled, at = e.at, exclusions = exclusions,
			})
		end
		for _, season in pairs(seasons) do table.insert(competitions, season) end
		table.sort(rows, function(a: SavedEvent, b: SavedEvent) return a.definition.id < b.definition.id end)
		table.sort(competitions, function(a: Season, b: Season) return a.id < b.id end)
		return { schemaVersion = VERSION, observed = now(), events = rows, seasons = competitions }
	end

	local function decodedScore(raw: unknown, mode: Catalog.Mode): Score
		local row = object(raw)
		local metrics = object(row.criteria)
		if row.reason ~= nil then
			local reason = identifier(row.reason, "desclassificação")
			assert(reasons[reason] and row.total == 0 and row.raw == 0 and row.penalty == 0 and next(metrics) == nil
				and row.simulatedMs == nil, "desclassificação inválida")
			return Catalog.marker(reason)
		end
		local criteria: { [string]: number } = {}
		local sum = 0
		for name, weight in pairs(mode.weights) do
			local metric = integer(metrics[name], 0, 10000, "nota")
			sum += metric * weight
			criteria[name] = metric
		end
		for name in pairs(metrics) do assert(mode.weights[name], "critério desconhecido") end
		local step = if mode.id == "tres_tambores" then 500 else 200
		local penalty = integer(row.penalty, 0, 4 * step, "penalidade")
		assert(penalty % step == 0, "penalidade incompatível")
		local base = math.round(sum / 100)
		assert(row.raw == base and row.total == math.max(0, base - penalty), "pontuação incompatível")
		assert(mode.id == "tres_tambores" or row.simulatedMs == nil, "tempo incompatível")
		return table.freeze({ raw = base, total = math.max(0, base - penalty), penalty = penalty, criteria = table.freeze(criteria), reason = nil,
			simulatedMs = if mode.id == "tres_tambores" then integer(row.simulatedMs, 10000, 120000, "tempo simulado") else nil })
	end

	local function restore(raw: unknown): boolean
		return exclusive(function(nowAt)
			assert(next(events) == nil and next(seasons) == nil, "competições já inicializadas")
			local root = object(raw)
			assert(root.schemaVersion == VERSION, "versão de competição inválida")
			local last = integer(root.observed, 0, nowAt, "data do snapshot")
			local staged: { [string]: Event } = {}
			local planned: { [string]: Season } = {}
			for _, rawEvent in ipairs(list(root.events, MAX)) do
				local data = object(rawEvent)
				local body = object(data.definition)
				local d = definition(body, user(body.organizer), 0)
				assert(not staged[d.id], "evento duplicado no snapshot")
				local at = integer(data.at, 0, last, "data do evento")
				local began = if data.began == nil then nil else integer(data.began, d.starts, math.min(d.ends - 1, at), "início")
				local evaluated = if data.evaluated == nil then nil else integer(data.evaluated, d.ends, at, "avaliação")
				local finished = if data.finished == nil then nil else integer(data.finished, evaluated or MAX, at, "finalização")
				local cancelled = if data.cancelled == nil then nil else integer(data.cancelled, 0, at, "cancelamento")
				assert((not evaluated or began) and (not cancelled or not began), "estado incompatível")
				local e: Event = { definition = d, entries = {}, scores = {}, exclusions = {}, at = at, began = began,
					evaluated = evaluated, finished = finished, cancelled = cancelled }
				local horses: { [string]: boolean } = {}
				for index, rawEntry in pairs(object(data.entries)) do
					local item = object(rawEntry)
					local owner = user(item.owner)
					assert(index == string.format("%.0f", owner) and not e.entries[owner], "inscrição inválida")
					local horse = identifier(item.horse, "cavalo")
					local entered = integer(item.at, d.opens, math.min(d.closes - 1, at, cancelled or MAX), "inscrição")
					local withdrawn = if item.withdrawn == nil then nil else integer(item.withdrawn, entered,
						math.min(d.closes - 1, at, cancelled or MAX), "desistência")
					assert(type(item.connected) == "boolean", "presença inválida")
					if not cancelled and not withdrawn and d.fee > 0 and deps.receipt(owner, key(d.id, "refund"), "refund", d.fee) then
						assert(not began, "reembolso incompatível com o resultado")
						withdrawn = entered
					end
					assert(withdrawn or not horses[horse], "cavalo duplicado no evento")
					if not withdrawn then horses[horse] = true end
					assert(d.fee == 0 or deps.receipt(owner, key(d.id, "entry"), "entry", d.fee), "recibo de inscrição ausente")
					e.entries[owner] = table.freeze({
						owner = owner, horse = horse, at = entered, withdrawn = withdrawn, connected = item.connected,
						property = if item.property == nil then nil else identifier(item.property, "propriedade"),
						breeder = if item.breeder == nil then nil else user(item.breeder),
						horseProperty = if item.horseProperty == nil then nil else identifier(item.horseProperty, "origem"),
						ownership = if item.ownership == nil then nil else identifier(item.ownership, "posse"),
					})
				end
				local entrants = active(e)
				assert(#entrants <= d.maximum and (not began or #entrants >= d.minimum), "lotação inválida")
				for index, reason in pairs(object(data.exclusions)) do
					local owner = user(tonumber(index))
					local entry = e.entries[owner]
					local excluded = identifier(reason, "impedimento")
					assert(began and index == string.format("%.0f", owner) and entry and not entry.withdrawn
						and reasons[excluded], "impedimento inválido")
					e.exclusions[owner] = excluded
				end
				local scores = object(data.scores)
				local count = 0
				for index, rawScore in pairs(scores) do
					local owner = user(tonumber(index))
					local entry = e.entries[owner]
					assert(evaluated and index == string.format("%.0f", owner) and entry and not entry.withdrawn, "resultado inválido")
					local score = decodedScore(rawScore, Catalog.modes[d.mode])
					assert(not e.exclusions[owner] or score.reason == e.exclusions[owner],
						"resultado incompatível com impedimento")
					e.scores[owner] = score
					count += 1
				end
				assert(not evaluated or count == #entrants, "resultado incompleto")
				staged[d.id] = e
			end
			for _, rawSeason in ipairs(list(root.seasons, MAX)) do
				local item = object(rawSeason)
				local candidate = seasonDefinition(item, user(item.organizer), staged)
				oneSeason(candidate, planned)
				planned[candidate.id] = candidate
			end
			events, seasons = staged, planned
			return true
		end)
	end

	local function reconcile(actor: number, id: string): boolean
		return exclusive(function(stamp)
			local e = event(id)
			admin(actor, e)
			for _, listed in pairs(e.entries) do
				if (listed.withdrawn or e.cancelled) then payment(e, listed.owner, "refund", e.definition.fee) end
			end
			if e.finished then settleResults(e, ordered(e)) end
			e.at = stamp
			return true
		end)
	end

	local function hasActiveEntrant(owner: number, horse: string): boolean
		user(owner)
		identifier(horse, "cavalo")
		local stamp = now()
		for _, event in pairs(events) do
			local entry = event.entries[owner]
			if entry and entry.horse == horse and not entry.withdrawn and entry.connected
				and not event.exclusions[owner] and phase(event, stamp) == "em_andamento" then
				return true
			end
		end
		return false
	end

	return table.freeze({
		create = create, eligibility = eligibility, enter = enter, withdraw = withdraw, connected = connected,
		cancel = cancel, begin = begin, stop = stop, assess = assess, finalize = finalize, view = view, registered = registered, browse = browse, ranking = ranking, hasActiveEntrant = hasActiveEntrant,
		historyHorse = function(horse: string) return history(identifier(horse, "cavalo"), nil) end,
		historyPlayer = function(owner: number) return history(nil, user(owner)) end,
		horseTitles = function(horse: string) return titles(identifier(horse, "cavalo"), nil) end,
		playerTitles = function(owner: number) return titles(nil, user(owner)) end,
		createSeason = createSeason, championship = championship, valueBonus = valueBonus, reputation = reputation,
		snapshot = snapshot, restore = restore, reconcile = reconcile,
	})
end

return table.freeze({ new = new })
