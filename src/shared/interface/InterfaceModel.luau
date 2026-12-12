--!strict

export type Route = "welcome" | "hud" | "horses" | "horse" | "care" | "inventory" | "gear" | "market" | "trade"
	| "genetics" | "breeding" | "training" | "property" | "exploration" | "competitions" | "mount"
	| "settings" | "help" | "credits" | "worldmap" | "territory" | "staff" | "agenda" | "activity_log" | "career"
export type Mode = "demo" | "services"
export type Status = "loading" | "ready" | "empty" | "error" | "stale" | "unavailable"
export type Field = { label: string, value: string, progress: number? }
export type ActionKind = "feed_stock" | "feed" | "water" | "groom" | "rest" | "equip" | "unequip" | "use_item" | "store"
	| "withdraw" | "buy_item" | "sell_item" | "buy_horse" | "list_horse" | "cancel_listing" | "accept_offer" | "cancel_offer"
	| "breed" | "register_birth" | "train" | "finish_training" | "cancel_training" | "build" | "upgrade" | "expand" | "allocate"
	| "observe" | "approach" | "cancel_encounter" | "enter_event" | "withdraw_event"
	| "staff_hire" | "staff_dismiss" | "staff_shift" | "staff_task" | "travel_request" | "plot_buy" | "plot_expand" | "plot_select" | "plot_access" | "estate_place" | "estate_move" | "estate_remove"
	| "avatar" | "decorate" | "remove_decor" | "purchase_prospect" | "capture_step" | "capture_finish"
export type Action = { kind: ActionKind, target: string, reference: string?, version: number?, label: string,
	confirmation: string?, blocked: string? }
export type Intent = { kind: ActionKind, target: string, reference: string?, version: number?, requestId: string }
export type Sort = "default" | "name" | "price_asc" | "price_desc"
export type Query = { route: Route, subject: string?, active: string?, search: string, filterKey: string?, filter: string?,
	sort: Sort, page: number }
export type Card = { id: string, title: string, subtitle: string?, fields: { Field }?, actions: { Action }?,
	tabs: { { title: string, fields: { Field } } }?, facets: { [string]: string }?, price: number?, link: Route?,
	linkSubject: string?, activate: boolean? }
export type Mount = { horse: string, gait: string?, speed: number?, energy: number?, canDismount: boolean }
export type Hud = { mount: Mount?, storage: ("memory" | "test")?, player: string, balance: number?, active: string?, name: string?, health: number?, energy: number?,
	trust: number?, activity: string?, interaction: string? }
export type Dataset = { summary: { Field }?, cards: { Card }?, hud: Hud?, unavailable: string?, empty: string? }
export type View = { schema: number, revision: number, route: Route, mode: Mode, status: Status,
	message: string?, summary: { Field }, cards: { Card }, hud: Hud?, page: number, pages: number,
	options: { { key: string, values: { string } } } }
type Plain = { [string]: unknown }

local ROUTES: { [Route]: string } = {
	career = "Carreira equestre", staff="Funcionários", agenda="Agenda do haras", activity_log="Diário de atividades", worldmap="Mapa do universo", territory="Território", welcome = "Início", hud = "Visão geral", horses = "Cavalos", horse = "Ficha do cavalo", care = "Saúde e cuidados",
	inventory = "Inventário", gear = "Equipamentos", market = "Mercado", trade = "Comércio", genetics = "Genética e pedigree",
	breeding = "Reprodução", training = "Treinamento", property = "Haras", exploration = "Exploração",
	competitions = "Competições", mount = "Montaria", settings = "Configurações", help = "Ajuda", credits = "Créditos",
}
table.freeze(ROUTES)
local HORSE_ROUTES: { [string]: boolean? } = {
	horse = true, care = true, genetics = true, breeding = true, training = true, gear = true,
}
table.freeze(HORSE_ROUTES)
local MADE_ACTIONS: { [ActionKind]: boolean } = {
	staff_hire=true,staff_dismiss=true,staff_shift=true,staff_task=true,travel_request=true,plot_buy=true,plot_expand=true,plot_select=true,plot_access=true,
	estate_place=true,estate_move=true,estate_remove=true,
	feed_stock = true, feed = true, water = true, groom = true, rest = true, equip = true, unequip = true, use_item = true, store = true,
	withdraw = true, buy_item = true, sell_item = true, buy_horse = true, list_horse = true, cancel_listing = true,
	accept_offer = true, cancel_offer = true, breed = true, register_birth = true, train = true, finish_training = true, cancel_training = true, build = true, upgrade = true,
	expand = true, allocate = true, observe = true, approach = true, cancel_encounter = true, enter_event = true, withdraw_event = true, avatar = true, decorate = true, remove_decor = true, purchase_prospect = true, capture_step = true, capture_finish = true,
}
table.freeze(MADE_ACTIONS)
local FILTERS: { [Route]: { string }? } = {
	horses = table.freeze({"breed", "sex", "age", "specialty", "availability", "location"}),
	inventory = table.freeze({"category", "kind"}), market = table.freeze({"category", "kind"}),
	competitions = table.freeze({"category", "mode"}),
}
table.freeze(FILTERS)

local LIMIT = 12
local MAX_PAGE = 2000
local MAX_REVISION = 9_007_199_254_740_991

local function plain(value: unknown): Plain
	assert(type(value) == "table" and getmetatable(value) == nil, "dados de interface inválidos")
	return value :: Plain
end

local function number(value: unknown, min: number, max: number, integer: boolean?): number
	assert(type(value) == "number" and value >= min and value <= max and (not integer or value % 1 == 0), "número inválido")
	return value
end

local function text(value: unknown, size: number): string
	assert(type(value) == "string" and #value <= size and utf8.len(value) ~= nil and not string.find(value, "%c"),
		"texto inválido")
	return value
end

local function id(value: unknown): string
	local word = text(value, 80)
	assert(string.match(word, "^[%w][%w_%-]*$"), "identificador inválido")
	return word
end

local function route(value: unknown): Route
	assert(type(value) == "string" and (ROUTES :: { [string]: string? })[value], "rota inválida")
	return value :: Route
end

local function actionKind(value: unknown): ActionKind
	assert(type(value) == "string" and (MADE_ACTIONS :: { [string]: boolean? })[value], "ação inválida")
	return value :: ActionKind
end

local function array<T>(value: unknown, maximum: number, decode: (unknown) -> T): { T }
	if value == nil then return {} end
	local data = plain(value) :: { unknown }
	local size, found = #data, 0
	assert(size <= maximum, "lista longa")
	for key in pairs(data) do
		number(key, 1, size, true)
		found += 1
		assert(found <= size, "lista inválida")
	end
	assert(found == size, "lista incompleta")
	local result: { T } = {}
	for _, element in ipairs(data) do table.insert(result, decode(element)) end
	return table.freeze(result)
end

local function query(value: unknown): Query
	local raw = plain(value)
	for key in pairs(raw) do
		assert(key == "route" or key == "subject" or key == "active" or key == "search" or key == "filterKey"
			or key == "filter" or key == "sort" or key == "page", "campo de consulta não aceito")
	end
	local target = route(raw.route)
	local sorting = raw.sort or "default"
	assert(sorting == "default" or sorting == "name" or sorting == "price_asc" or sorting == "price_desc", "ordem inválida")
	assert(sorting == "default" or sorting == "name" or target == "market", "ordem de preço fora do mercado")
	local filterKey = if raw.filterKey ~= nil then id(raw.filterKey) else nil
	assert(not filterKey or table.find(FILTERS[target] or {}, filterKey), "filtro fora da rota")
	local filter = if raw.filter ~= nil then text(raw.filter, 64) else nil
	assert((filterKey == nil) == (filter == nil), "filtro incompleto")
	return {
		route = target, subject = if raw.subject ~= nil then id(raw.subject) else nil,
		active = if raw.active ~= nil then id(raw.active) else nil,
		search = text(raw.search or "", 100), filterKey = filterKey, filter = filter, sort = sorting,
		page = number(raw.page or 1, 1, MAX_PAGE, true),
	}
end

local function intent(value: unknown): Intent
	local raw = plain(value)
	for key in pairs(raw) do
		assert(key == "kind" or key == "target" or key == "reference" or key == "version" or key == "requestId",
			"campo não aceito")
	end
	local kind = actionKind(raw.kind)
	local version = if raw.version ~= nil then number(raw.version, 1, MAX_REVISION, true) else nil
	if kind == "accept_offer" or kind == "cancel_offer" then assert(version, "versão da oferta exigida") end
	return {
		kind = kind, target = id(raw.target), reference = if raw.reference ~= nil then id(raw.reference) else nil,
		version = version, requestId = id(raw.requestId),
	}
end

local function field(value: unknown): Field
	local raw = plain(value)
	return { label = text(raw.label, 72), value = text(raw.value, 420),
		progress = if raw.progress ~= nil then number(raw.progress, 0, 1) else nil }
end

local function fields(value: unknown): { Field }
	return array(value, 24, field)
end

local function action(value: unknown): Action
	local raw = plain(value)
	local safe = intent({ kind = raw.kind, target = raw.target, reference = raw.reference, version = raw.version,
		requestId = "view" })
	return {
		kind = safe.kind, target = safe.target, reference = safe.reference, version = safe.version,
		label = text(raw.label, 70), confirmation = if raw.confirmation ~= nil then text(raw.confirmation, 240) else nil,
		blocked = if raw.blocked ~= nil then text(raw.blocked, 180) else nil,
	}
end

local function card(value: unknown): Card
	local raw = plain(value)
	return {
		id = id(raw.id), title = text(raw.title, 100), subtitle = if raw.subtitle ~= nil then text(raw.subtitle, 220) else nil,
		fields = fields(raw.fields), actions = array(raw.actions, 12, action),
		tabs = array(raw.tabs, 6, function(tab)
			local item = plain(tab)
			return { title = text(item.title, 40), fields = fields(item.fields) }
		end),
		price = if raw.price ~= nil then number(raw.price, 0, 1e9, true) else nil,
		link = if raw.link ~= nil then route(raw.link) else nil,
		linkSubject = if raw.linkSubject ~= nil then id(raw.linkSubject) else nil, activate = raw.activate == true,
	}
end

local function mount(value: unknown): Mount?
	if value == nil then return nil end
	local raw = plain(value)
	assert(type(raw.canDismount) == "boolean", "estado de montaria inválido")
	return {
		horse = id(raw.horse), gait = if raw.gait ~= nil then text(raw.gait, 64) else nil,
		speed = if raw.speed ~= nil then number(raw.speed, 0, 120) else nil,
		energy = if raw.energy ~= nil then number(raw.energy, 0, 100) else nil,
		canDismount = raw.canDismount,
	}
end

local function hud(value: unknown): Hud?
	if value == nil then return nil end
	local raw = plain(value)
	local storage = raw.storage
	assert(storage == nil or storage == "memory" or storage == "test", "ambiente de armazenamento inválido")
	return {
		mount = mount(raw.mount), storage = storage, player = text(raw.player, 72), balance = if raw.balance ~= nil then number(raw.balance, 0, 1e9, true) else nil,
		active = if raw.active ~= nil then id(raw.active) else nil, name = if raw.name ~= nil then text(raw.name, 100) else nil,
		health = if raw.health ~= nil then number(raw.health, 0, 100) else nil,
		energy = if raw.energy ~= nil then number(raw.energy, 0, 100) else nil,
		trust = if raw.trust ~= nil then number(raw.trust, 0, 100) else nil,
		activity = if raw.activity ~= nil then text(raw.activity, 100) else nil,
		interaction = if raw.interaction ~= nil then text(raw.interaction, 100) else nil,
	}
end

local function response(value: unknown, expectedRoute: Route, mode: Mode): View
	local raw = plain(value)
	assert(raw.schema == 1 and raw.route == expectedRoute and raw.mode == mode, "resposta incompatível")
	local status = raw.status
	assert(status == "ready" or status == "empty" or status == "unavailable", "estado de resposta inválido")
	local cards = array(raw.cards, LIMIT, card)
	local seen: { [string]: boolean } = {}
	for _, row in ipairs(cards) do
		assert(not seen[row.id], "identificador duplicado")
		seen[row.id] = true
	end
	assert(status == "ready" or #cards == 0, "estado incompatível com lista")
	local pages = number(raw.pages, 1, MAX_PAGE, true)
	return {
		schema = 1, route = expectedRoute, mode = mode, status = status, message = if raw.message then text(raw.message, 240) else nil,
		revision = number(raw.revision, 0, MAX_REVISION, true), summary = fields(raw.summary), cards = cards, hud = hud(raw.hud),
		page = number(raw.page, 1, pages, true), pages = pages,
		options = array(raw.options, 5, function(entry)
			local option = plain(entry)
			local key = id(option.key)
			assert(table.find(FILTERS[expectedRoute] or {}, key), "opção fora da rota")
			return { key = key, values = array(option.values, 24, function(token) return text(token, 64) end) }
		end),
	}
end

local ACCENTS = { ["á"] = "a", ["à"] = "a", ["ã"] = "a", ["â"] = "a", ["ä"] = "a", ["é"] = "e",
	["ê"] = "e", ["í"] = "i", ["ó"] = "o", ["ô"] = "o", ["õ"] = "o", ["ú"] = "u", ["ç"] = "c",
	["Á"] = "a", ["À"] = "a", ["Ã"] = "a", ["Â"] = "a", ["É"] = "e", ["Ê"] = "e", ["Í"] = "i",
	["Ó"] = "o", ["Ô"] = "o", ["Õ"] = "o", ["Ú"] = "u", ["Ç"] = "c" }
local function fold(value: string): string
	return (string.gsub(string.lower(value), "[\194-\244][\128-\191]+", ACCENTS))
end

local function project(data: Dataset, request: Query, mode: Mode, revision: number): View
	local matched: { Card } = {}
	local term = fold(request.search)
	if not data.unavailable then
		for _, item in ipairs(data.cards or {}) do
			local searchable = fold(item.title .. " " .. (item.subtitle or ""))
			local facet = if request.filterKey and item.facets then item.facets[request.filterKey] else nil
			if string.find(searchable, term, 1, true) and (not request.filter or (facet and fold(facet) == fold(request.filter))) then
				table.insert(matched, item)
			end
		end
	end
	if request.sort ~= "default" then
		table.sort(matched, function(a: Card, b: Card)
			if request.sort == "price_asc" or request.sort == "price_desc" then
				if a.price == nil and b.price ~= nil then return false end
				if b.price == nil and a.price ~= nil then return true end
				if a.price and b.price and a.price ~= b.price then
					return if request.sort == "price_asc" then a.price < b.price else a.price > b.price
				end
			end
			local x, y = fold(a.title), fold(b.title)
			return if x == y then a.id < b.id else x < y
		end)
	end
	local pages = math.min(MAX_PAGE, math.max(1, math.ceil(#matched / LIMIT)))
	local page = math.min(request.page, pages)
	local visible: { Card } = {}
	for i = (page - 1) * LIMIT + 1, math.min(#matched, page * LIMIT) do table.insert(visible, matched[i]) end
	local options: { { key: string, values: { string } } } = {}
	for _, key in ipairs(FILTERS[request.route] or {}) do
		local seen: { [string]: boolean } = {}
		local values: { string } = {}
		for _, item in ipairs(data.cards or {}) do
			local value = if item.facets then item.facets[key] else nil
			if value and not seen[value] then
				seen[value] = true
				table.insert(values, value)
				if #values >= 24 then break end
			end
		end
		table.sort(values)
		if #values > 0 then table.insert(options, { key = key, values = values }) end
	end
	local filtered = request.search ~= "" or request.filterKey ~= nil
	local status = if data.unavailable then "unavailable"
		elseif #visible == 0 then "empty" else "ready"
	return response({
		schema = 1, route = request.route, mode = mode, revision = revision,
		status = status, message = data.unavailable or (if status == "empty" then (if filtered then "Nenhum resultado para estes filtros." else data.empty) else nil),
		hud = data.hud, summary = if data.unavailable then nil else data.summary, cards = visible, page = page, pages = pages, options = options,
	}, request.route, mode)
end

local function currency(value: unknown): string
	if value == nil then return "Saldo indisponível" end
	local n = number(value, 0, 1e9, true)
	local digits = string.format("%.0f", n)
	local separated = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1.")))
	return (string.gsub(separated, "^%.", "")) .. " SEL"
end

local function attribute(value: unknown): string
	return if value == nil then "—" else tostring(math.round(number(value, 0, 100))) .. "%"
end

local function meter(label: string, value: number?): Field
	return { label = label, value = attribute(value), progress = if value then math.clamp(value / 100, 0, 1) else nil }
end

local function layout(width: number, height: number, scale: number)
	number(width, 1, 20000)
	number(height, 1, 20000)
	number(scale, 0.85, 1.2)
	local available = width / scale
	local compact = available < 820
	return { compact = compact, short = height / scale < 540, gutter = if compact then 12 else 22,
		sidebar = if compact then 0 else 206, columns = if available < 440 then 1 elseif available < 900 then 2 else 3,
		touchTarget = 44 }
end

export type Actor = { read userId: number, read displayName: string }

local function authorizedRead(
	actor: Actor, raw: unknown, provider: (Actor, Query) -> Dataset, freshness: number
): View
	local safeActor: Actor = { userId = number(actor.userId, 1, MAX_REVISION, true), displayName = text(actor.displayName, 72) }
	local request = query(raw)
	return project(provider(safeActor, request), request, "services", freshness)
end

return table.freeze({
	routes = ROUTES, horseRoutes = HORSE_ROUTES, filters = FILTERS, pageSize = LIMIT,
	query = query, intent = intent, response = response, project = project, currency = currency,
	attribute = attribute, meter = meter, layout = layout, authorizedRead = authorizedRead, number = number,
})
