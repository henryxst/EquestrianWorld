--!strict

export type Config = {
	initialBalance: number, balanceCap: number, transactionCap: number, horsePriceCap: number,
	historyLimit: number, feeBps: number, offerTtl: number,
}

type Item = { read tradable: boolean, read individual: boolean, read maxDurability: number?, read category: string }
type Quote = { read buy: number, read sell: number, read limit: number, read available: boolean }
type Horse = { read ownerUserId: number, read lastTrade: string? }
type Instance = { read itemId: string, read durability: number? }

export type Dependencies = {
	read now: () -> number,
	read item: (string) -> Item?,
	read price: (string) -> Quote?,
	read individual: (number, string) -> Instance?,
	read quantity: (number, string) -> number,
	read stockRevision: (number) -> number?,
	read horseTransfers: () -> { [string]: string },
	read exchange: (number?, number?, string, number, string?, number?, number?) -> { string },
	read horse: (string) -> Horse?,
	read estimateHorse: (number, string) -> number,
	read validateHorseSale: (number, string) -> (),
	read prepareHorseSale: (number, number, string, string) -> (() -> ()),
}

type Kind = "credit" | "debit" | "transfer" | "item_buy" | "item_sell" | "horse" | "offer"
type Status = "open" | "cancelled" | "sold"

type Receipt = {
	read id: string, read actor: number, read requestId: string, read kind: Kind, read at: number,
	read amount: number, read fee: number, read other: number?, read subject: string?,
	read quantity: number?, read instanceId: string?, read reason: string?, read version: number?,
}
type Listing = {
	read id: string, read seller: number, read horseId: string, read price: number,
	read estimate: number, read at: number, read status: Status, read receiptId: string?,
}
type Offer = {
	read id: string, read seller: number, read buyer: number, read itemId: string, read quantity: number,
	read instanceId: string?, read price: number, read version: number, read at: number, read expiresAt: number,
	read status: Status, read receiptId: string?,
}
type Wallet = { balance: number, history: { Receipt } }
type State = {
	at: number, wallets: { [number]: Wallet? }, receipts: { [string]: Receipt? }, journal: { Receipt },
	listings: { [string]: Listing? }, offers: { [string]: Offer? }, openHorse: { [string]: string? },
	rewards: { [string]: boolean? }, stock: { [number]: number? }, lastHorseTrade: { [string]: Receipt? },
}

type Object = { [string]: unknown }

local VERSION = 1
local CURRENCY = "SEL"
local MAX_ID = 9_007_199_254_740_991
local MAX_MONEY = 1_000_000_000
local DEFAULTS: Config = {
	initialBalance = 2000, balanceCap = 1_000_000, transactionCap = 50_000, horsePriceCap = 25_000,
	historyLimit = 24, feeBps = 400, offerTtl = 900,
}

local INCOME = {
	rural = true, training_service = true, breeding_service = true, competitions = true,
	missions = true, authorized_trade = true, competition_refund = true,
}
local EXPENSE = {
	training = true, breeding = true, transport = true, upkeep = true, improvement = true, competition_entry = true,
}

local PROPERTY_EXPENSE: { [string]: boolean? } = {
	property_acquisition = true, property_build = true, property_upkeep = true,
}

local function integer(value: unknown, min: number, max: number, field: string): number
	assert(type(value) == "number" and value >= min and value <= max and value % 1 == 0, field .. " inválido")
	return value
end

local function identifier(value: unknown, label: string, max: number?): string
	assert(type(value) == "string" and #value <= (max or 64) and string.match(value, "^[%w][%w_%-]*$") ~= nil,
		label .. " inválido")
	return value
end

local function optionalId(value: unknown, label: string): string?
	return if value == nil then nil else identifier(value, label)
end

local function object(value: unknown, label: string): Object
	assert(type(value) == "table" and getmetatable(value) == nil, label .. " deve ser uma tabela simples")
	return value :: Object
end

local function array(value: unknown): { unknown }
	assert(type(value) == "table" and getmetatable(value) == nil, "journal inválido")
	local count, last = 0, 0
	for key in pairs(value :: { [unknown]: unknown }) do
		last = math.max(last, integer(key, 1, MAX_ID, "índice"))
		count += 1
	end
	assert(last == count, "journal descontínuo")
	return value :: { unknown }
end

local function user(value: unknown): number
	return integer(value, 1, MAX_ID, "ownerUserId")
end

local function key(actor: number, request: string): string
	return string.format("%.0f", user(actor)) .. "_" .. identifier(request, "requestId", 42)
end

local function keyOwner(id: string, owner: number): boolean
	local prefix, request = string.match(id, "^(%d+)_(.+)$")
	return prefix == string.format("%.0f", owner) and request ~= nil and #request <= 42
end

local function empty(): State
	return {
		at = 0, wallets = {}, receipts = {}, journal = {}, listings = {}, offers = {}, openHorse = {},
		rewards = {}, stock = {}, lastHorseTrade = {},
	}
end

local function policy(options: Config?): Config
	local c = table.clone(options or DEFAULTS)
	integer(c.balanceCap, 1, MAX_MONEY, "balanceCap")
	integer(c.initialBalance, 0, c.balanceCap, "initialBalance")
	integer(c.transactionCap, 1, c.balanceCap, "transactionCap")
	integer(c.horsePriceCap, 1, c.transactionCap, "horsePriceCap")
	integer(c.historyLimit, 1, 100, "historyLimit")
	integer(c.feeBps, 0, 5000, "feeBps")
	integer(c.offerTtl, 1, 86400, "offerTtl")
	return c
end

local function status(value: unknown): Status
	assert(value == "open" or value == "cancelled" or value == "sold", "estado de negociação inválido")
	return value
end

local function kind(value: unknown): Kind
	assert(value == "credit" or value == "debit" or value == "transfer" or value == "item_buy"
		or value == "item_sell" or value == "horse" or value == "offer", "tipo de transação inválido")
	return value
end

local function wallet(s: State, owner: number): Wallet
	return assert(s.wallets[user(owner)], "carteira inexistente")
end

local function rewardKey(receipt: Receipt): string
	return string.format("%.0f", receipt.actor) .. ":" .. assert(receipt.reason) .. ":" .. assert(receipt.subject)
end

local function new(deps: Dependencies, options: Config?)
	local cfg = policy(options)
	local state = empty()
	local busy = false

	local function exclusive<T>(operation: () -> T): T
		assert(not busy, "transação em andamento")
		busy = true
		local ok, result = pcall(operation)
		busy = false
		if not ok then error(result, 0) end
		return result
	end

	local function clock(): number
		return integer(deps.now(), state.at, MAX_ID, "relógio regressivo ou inválido")
	end

	local function addWallet(s: State, owner: number)
		assert(not s.wallets[user(owner)], "carteira já criada")
		s.wallets[owner] = { balance = cfg.initialBalance, history = {} }
	end

	local function fee(amount: number): number
		return math.floor(amount * cfg.feeBps / 10000)
	end

	local function payments(s: State, tx: Receipt): { [number]: number }
		local buyer = wallet(s, tx.actor)
		local positive = tx.kind == "credit" or tx.kind == "item_sell"
		local balances = { [tx.actor] = integer(buyer.balance + (if positive then tx.amount else -tx.amount),
			0, cfg.balanceCap, "saldo insuficiente ou limite da carteira") }
		if tx.other then
			assert(tx.other ~= tx.actor, "negociação consigo mesmo")
			local other = wallet(s, tx.other)
			balances[tx.other] = integer(other.balance + tx.amount - tx.fee, 0, cfg.balanceCap, "limite da carteira receptora")
		end
		return balances
	end

	local function stockOwners(s: State, tx: Receipt): (number?, number?)
		if tx.kind == "item_buy" then return nil, tx.actor end
		if tx.kind == "item_sell" then return tx.actor, nil end
		if tx.kind == "offer" then return assert(s.offers[assert(tx.subject)]).seller, tx.actor end
		return nil, nil
	end

	local function accept(s: State, tx: Receipt, balances: { [number]: number })
		for owner, amount in pairs(balances) do
			local w = assert(s.wallets[owner])
			w.balance = amount
			table.insert(w.history, tx)
			if #w.history > cfg.historyLimit then table.remove(w.history, 1) end
		end
		local from, to = stockOwners(s, tx)
		if from then s.stock[from] = (s.stock[from] or 0) + 1 end
		if to then s.stock[to] = (s.stock[to] or 0) + 1 end
		if tx.kind == "credit" then s.rewards[rewardKey(tx)] = true end
		if tx.kind == "horse" then
			local listing = assert(s.listings[assert(tx.subject)])
			s.lastHorseTrade[listing.horseId] = tx
		end
		s.receipts[tx.id] = tx
		table.insert(s.journal, tx)
		s.at = tx.at
	end

	local function previous(
		actor: number, request: string, operation: Kind, subject: string?, amount: number?, other: number?,
		count: number?, instance: string?, reason: string?, version: number?
	): Receipt?
		local receipt = state.receipts[key(actor, request)]
		if receipt then
			assert(receipt.kind == operation and receipt.subject == subject and (amount == nil or receipt.amount == amount)
				and (other == nil or receipt.other == other) and receipt.quantity == count and receipt.instanceId == instance
				and receipt.reason == reason and receipt.version == version, "requestId reutilizado com dados diferentes")
		end
		return receipt
	end

	local function transaction(
		actor: number, request: string, operation: Kind, amount: number, other: number?, subject: string?,
		count: number?, instance: string?, reason: string?, version: number?
	): Receipt
		integer(amount, 1, cfg.transactionCap, "valor")
		return table.freeze({
			id = key(actor, request), actor = actor, requestId = request, kind = operation, at = clock(),
			amount = amount, other = other, subject = subject, quantity = count, instanceId = instance,
			reason = reason, version = version, fee = if operation == "horse" or operation == "offer" then fee(amount) else 0,
		})
	end

	local function createWallet(owner: number)
		exclusive(function()
			local at = clock()
			addWallet(state, owner)
			state.at = at
			return true
		end)
	end

	local function balance(owner: number): number
		return wallet(state, owner).balance
	end

	local function canAfford(owner: number, amount: number): boolean
		return balance(owner) >= integer(amount, 1, cfg.transactionCap, "valor")
	end

	local function history(owner: number): { Receipt }
		return table.clone(wallet(state, owner).history)
	end

	local function credit(owner: number, request: string, source: string, eventId: string, amount: number): Receipt
		return exclusive(function()
			assert(INCOME[identifier(source, "fonte")], "fonte de receita inválida")
			identifier(eventId, "eventId")
			local existing = previous(owner, request, "credit", eventId, amount, nil, nil, nil, source, nil)
			if existing then return existing end
			local tx = transaction(owner, request, "credit", amount, nil, eventId, nil, nil, source, nil)
			assert(not state.rewards[rewardKey(tx)], "recompensa já concedida")
			accept(state, tx, payments(state, tx))
			return tx
		end)
	end

	local function debit(owner: number, request: string, purpose: string, amount: number, reference: string?): Receipt
		return exclusive(function()
			identifier(purpose, "despesa")
			assert(EXPENSE[purpose] or PROPERTY_EXPENSE[purpose], "despesa inválida")
			if PROPERTY_EXPENSE[purpose] then identifier(reference, "referência da propriedade")
			else assert(reference == nil, "referência de despesa inesperada") end
			local existing = previous(owner, request, "debit", reference, amount, nil, nil, nil, purpose, nil)
			if existing then return existing end
			local tx = transaction(owner, request, "debit", amount, nil, reference, nil, nil, purpose, nil)
			accept(state, tx, payments(state, tx))
			return tx
		end)
	end

	local function hasCompetitionPayment(owner: number, request: string, action: string, amount: number): boolean
		local receipt = state.receipts[key(owner, request)]
		if not receipt or receipt.amount ~= amount then return false end
		if action == "entry" then return receipt.kind == "debit" and receipt.reason == "competition_entry" end
		local source = if action == "refund" then "competition_refund" elseif action == "award" then "competitions" else nil
		return source ~= nil and receipt.kind == "credit" and receipt.reason == source and receipt.subject == request
	end

	local function propertyPayments(owner: number): { [string]: Receipt }
		user(owner)
		local result: { [string]: Receipt } = {}
		for _, tx in ipairs(state.journal) do
			if tx.actor == owner and tx.kind == "debit" and tx.reason and PROPERTY_EXPENSE[tx.reason] then
				result[tx.requestId] = tx
			end
		end
		return result
	end

	local function transfer(owner: number, request: string, other: number, amount: number): Receipt
		return exclusive(function()
			local existing = previous(owner, request, "transfer", nil, amount, user(other), nil, nil, nil, nil)
			if existing then return existing end
			local tx = transaction(owner, request, "transfer", amount, other, nil, nil, nil, nil, nil)
			accept(state, tx, payments(state, tx))
			return tx
		end)
	end

	local function quote(itemId: string)
		local item = assert(deps.item(identifier(itemId, "itemId")), "item inexistente")
		local price = assert(deps.price(itemId), "item sem preço")
		return { buy = price.buy, sell = if item.tradable then price.sell else 0, limit = price.limit,
			available = price.available, individual = item.individual, category = item.category }
	end

	local function requireStock(owner: number, itemId: string, count: number, instanceId: string?): number?
		local item = assert(deps.item(identifier(itemId, "itemId")), "item inexistente")
		assert(item.tradable, "item não comercializável")
		integer(count, 1, 200, "quantity")
		if item.individual then
			assert(count == 1, "venda individual exige uma unidade")
			local instance = assert(deps.individual(owner, identifier(instanceId, "instanceId")), "item ausente ou equipado")
			assert(instance.itemId == itemId, "instância incompatível")
			if item.maxDurability then
				return integer(instance.durability, 0, item.maxDurability, "durabilidade") / item.maxDurability
			end
		else
			assert(instanceId == nil and deps.quantity(owner, itemId) >= count, "estoque insuficiente")
		end
		return nil
	end

	local function moveStock(s: State, tx: Receipt, itemId: string, count: number, instanceId: string?)
		local from, to = stockOwners(s, tx)
		deps.exchange(from, to, itemId, count, instanceId,
			if from then s.stock[from] or 0 else nil, if to then s.stock[to] or 0 else nil)
	end

	local function buyItem(owner: number, request: string, itemId: string, count: number): Receipt
		return exclusive(function()
			integer(count, 1, 200, "quantity")
			identifier(itemId, "itemId")
			local old = previous(owner, request, "item_buy", itemId, nil, nil, count, nil, nil, nil)
			if old then return old end
			local q = quote(itemId)
			assert(q.available and count <= q.limit, "disponibilidade ou limite de compra")
			local tx = transaction(owner, request, "item_buy", q.buy * count, nil, itemId, count, nil, nil, nil)
			local staged = payments(state, tx)
			moveStock(state, tx, itemId, count, nil)
			accept(state, tx, staged)
			return tx
		end)
	end

	local function sellItem(owner: number, request: string, itemId: string, count: number, instanceId: string?): Receipt
		return exclusive(function()
			integer(count, 1, 200, "quantity")
			identifier(itemId, "itemId")
			local old = previous(owner, request, "item_sell", itemId, nil, nil, count, instanceId, nil, nil)
			if old then return old end
			local q = quote(itemId)
			local condition = requireStock(owner, itemId, count, instanceId)
			local price = if condition then math.max(1, math.floor(q.sell * (0.1 + 0.9 * condition))) else q.sell
			local tx = transaction(owner, request, "item_sell", price * count, nil, itemId, count, instanceId, nil, nil)
			local staged = payments(state, tx)
			moveStock(state, tx, itemId, count, instanceId)
			accept(state, tx, staged)
			return tx
		end)
	end

	local function ownedHorse(owner: number, horseId: string)
		local horse = deps.horse(identifier(horseId, "horseId"))
		assert(horse and horse.ownerUserId == owner, "cavalo fora do plantel")
		return horse
	end

	local function estimate(owner: number, horseId: string): number
		wallet(state, owner)
		ownedHorse(owner, horseId)
		return integer(deps.estimateHorse(owner, horseId), 1, MAX_MONEY, "avaliação")
	end

	local function listHorse(owner: number, request: string, horseId: string, asking: number): Listing
		return exclusive(function()
			local id = key(owner, request)
			local existing = state.listings[id]
			if existing then
				assert(existing.horseId == horseId and existing.price == asking, "ID de anúncio reutilizado")
				return existing
			end
			integer(asking, 1, cfg.horsePriceCap, "preço")
			assert(not state.openHorse[horseId], "cavalo já anunciado")
			local value = estimate(owner, horseId)
			deps.validateHorseSale(owner, horseId)
			local listing: Listing = table.freeze({
				id = id, seller = owner, horseId = horseId, price = asking, estimate = value, at = clock(),
				status = "open" :: "open", receiptId = nil :: string?,
			})
			state.listings[id], state.openHorse[horseId], state.at = listing, id, listing.at
			return listing
		end)
	end

	local function listingWith(l: Listing, nextStatus: Status, receipt: string?): Listing
		return table.freeze({ id = l.id, seller = l.seller, horseId = l.horseId, price = l.price,
			estimate = l.estimate, at = l.at, status = nextStatus, receiptId = receipt })
	end

	local function cancelListing(owner: number, id: string): Listing
		return exclusive(function()
			local listing = assert(state.listings[identifier(id, "listingId")], "anúncio inexistente")
			assert(listing.seller == user(owner) and listing.status == "open", "cancelamento de anúncio inválido")
			local at = clock()
			local cancelled = listingWith(listing, "cancelled", nil)
			state.listings[id], state.openHorse[listing.horseId], state.at = cancelled, nil, at
			return cancelled
		end)
	end

	local function listings(): { Listing }
		local result: { Listing } = {}
		for _, item in pairs(state.listings) do
			if item and item.status == "open" then table.insert(result, item) end
		end
		table.sort(result, function(a: Listing, b: Listing) return a.id < b.id end)
		return result
	end

	local function buyHorse(owner: number, request: string, id: string): Receipt
		return exclusive(function()
			identifier(id, "listingId")
			local old = previous(owner, request, "horse", id, nil, nil, nil, nil, nil, nil)
			if old then return old end
			local listing = assert(state.listings[id], "anúncio inexistente")
			assert(listing.status == "open", "anúncio indisponível")
			assert(owner ~= listing.seller, "compra do próprio anúncio")
			ownedHorse(listing.seller, listing.horseId)
			local tx = transaction(owner, request, "horse", listing.price, listing.seller, id, nil, nil, nil, nil)
			local staged, sold = payments(state, tx), listingWith(listing, "sold", tx.id)
			local publish = deps.prepareHorseSale(listing.seller, owner, listing.horseId, tx.id)
			publish()
			accept(state, tx, staged)
			state.listings[id], state.openHorse[listing.horseId] = sold, nil
			return tx
		end)
	end

	local function makeOffer(seller: number, buyer: number, id: string, itemId: string, count: number,
		instanceId: string?, amount: number, version: number): Offer
		assert(seller ~= buyer, "negociação consigo mesmo")
		wallet(state, seller)
		wallet(state, buyer)
		integer(amount, 1, cfg.transactionCap, "preço")
		integer(version, 1, MAX_ID, "versão")
		requireStock(seller, itemId, count, instanceId)
		local at = clock()
		return table.freeze({
			id = id, seller = seller, buyer = buyer, itemId = itemId, quantity = count, instanceId = instanceId,
			price = amount, version = version, at = at, expiresAt = integer(at + cfg.offerTtl, at, MAX_ID, "expiração"),
			status = "open" :: "open", receiptId = nil :: string?,
		})
	end

	local function offer(seller: number, request: string, buyer: number, itemId: string, count: number,
		instanceId: string?, amount: number): Offer
		return exclusive(function()
			local id = key(seller, request)
			local old = state.offers[id]
			if old then
				assert(old.version == 1 and old.buyer == buyer and old.itemId == itemId and old.quantity == count
					and old.instanceId == instanceId and old.price == amount, "ID de oferta reutilizado")
				return old
			end
			local created = makeOffer(seller, buyer, id, itemId, count, instanceId, amount, 1)
			state.offers[id], state.at = created, created.at
			return created
		end)
	end

	local function reviseOffer(seller: number, id: string, expected: number, itemId: string, count: number,
		instanceId: string?, amount: number): Offer
		return exclusive(function()
			local old = assert(state.offers[identifier(id, "offerId")], "oferta inexistente")
			assert(old.seller == user(seller) and old.status == "open" and old.version == expected
				and clock() < old.expiresAt, "versão ou estado da oferta inválido")
			local next = makeOffer(seller, old.buyer, id, itemId, count, instanceId, amount, old.version + 1)
			state.offers[id], state.at = next, next.at
			return next
		end)
	end

	local function closeOffer(item: Offer, nextStatus: Status, receipt: string?): Offer
		return table.freeze({
			id = item.id, seller = item.seller, buyer = item.buyer, itemId = item.itemId, quantity = item.quantity,
			instanceId = item.instanceId, price = item.price, version = item.version, at = item.at, expiresAt = item.expiresAt,
			status = nextStatus, receiptId = receipt,
		})
	end

	local function getOffer(actor: number, id: string): (Offer, boolean)
		local item = assert(state.offers[identifier(id, "offerId")], "oferta inexistente")
		assert(item.seller == user(actor) or item.buyer == actor, "participante não autorizado")
		return item, item.status == "open" and clock() >= item.expiresAt
	end

	local function cancelOffer(actor: number, id: string, version: number): Offer
		return exclusive(function()
			local item = getOffer(actor, id)
			assert(item.status == "open" and item.version == version, "versão ou estado da oferta inválido")
			local at = clock()
			local closed = closeOffer(item, "cancelled", nil)
			state.offers[id], state.at = closed, at
			return closed
		end)
	end

	local function acceptOffer(buyer: number, request: string, id: string, version: number): Receipt
		return exclusive(function()
			identifier(id, "offerId")
			integer(version, 1, MAX_ID, "versão")
			local old = previous(buyer, request, "offer", id, nil, nil, nil, nil, nil, version)
			if old then return old end
			local item, expired = getOffer(buyer, id)
			assert(item.buyer == buyer, "somente o comprador confirma")
			assert(item.status == "open" and not expired and item.version == version, "versão ou estado da oferta inválido")
			requireStock(item.seller, item.itemId, item.quantity, item.instanceId)
			local tx = transaction(buyer, request, "offer", item.price, item.seller, id, nil, nil, nil, version)
			local staged, sold = payments(state, tx), closeOffer(item, "sold", tx.id)
			moveStock(state, tx, item.itemId, item.quantity, item.instanceId)
			accept(state, tx, staged)
			state.offers[id] = sold
			return tx
		end)
	end

	local function reconcile(s: State)
		for owner in pairs(s.wallets) do
			assert((deps.stockRevision(owner) or 0) == (s.stock[owner] or 0), "estoque fora da revisão econômica")
		end
		for horseId, tradeId in pairs(deps.horseTransfers()) do
			local trade = s.lastHorseTrade[horseId]
			assert(trade and trade.id == tradeId, "cavalo fora da revisão econômica")
		end
		for horseId, trade in pairs(s.lastHorseTrade) do
			if trade then
				local horse = deps.horse(horseId)
				assert(horse and horse.ownerUserId == trade.actor and horse.lastTrade == trade.id,
					"cavalo fora da revisão econômica")
			end
		end
		for id, listingId in pairs(s.openHorse) do
			if listingId then
				local listing = assert(s.listings[listingId])
				ownedHorse(listing.seller, id)
			end
		end
	end

	local function snapshot()
		local balances: { [string]: number } = {}
		for owner, w in pairs(state.wallets) do
			if w then balances[string.format("%.0f", owner)] = w.balance end
		end
		return { schemaVersion = VERSION, currency = CURRENCY, observedAt = clock(), initialBalance = cfg.initialBalance,
			wallets = balances, journal = table.clone(state.journal),
			listings = table.clone(state.listings), offers = table.clone(state.offers) }
	end

	local function restore(value: unknown)
		exclusive(function()
			assert(next(state.wallets) == nil, "economia já inicializada")
			local raw = object(value, "snapshot")
			assert(raw.schemaVersion == VERSION and raw.currency == CURRENCY and raw.initialBalance == cfg.initialBalance,
				"versão ou política monetária incompatível")
			local observed = integer(raw.observedAt, 0, clock(), "observedAt")
			local staged = empty()
			local savedBalances: { [number]: number } = {}
			for id, amount in pairs(object(raw.wallets, "wallets")) do
				assert(type(id) == "string", "chave de carteira inválida")
				local owner = user(tonumber(id))
				assert(id == string.format("%.0f", owner), "chave de carteira inválida")
				addWallet(staged, owner)
				savedBalances[owner] = integer(amount, 0, cfg.balanceCap, "saldo")
			end

			for id, value in pairs(object(raw.listings, "listings")) do
				identifier(id, "listingId")
				local row = object(value, "listing")
				local seller = user(row.seller)
				wallet(staged, seller)
				assert(keyOwner(id, seller) and row.id == id, "identidade de anúncio incompatível")
				local horseId = identifier(row.horseId, "horseId")
				local phase, receipt = status(row.status), optionalId(row.receiptId, "receiptId")
				assert((phase == "sold") == (receipt ~= nil), "recibo de anúncio incompatível")
				if phase == "open" then
					assert(not staged.openHorse[horseId], "anúncio ativo duplicado")
					staged.openHorse[horseId] = id
				end
				staged.listings[id] = table.freeze({
					id = id, seller = seller, horseId = horseId, price = integer(row.price, 1, cfg.horsePriceCap, "preço"),
					estimate = integer(row.estimate, 1, MAX_MONEY, "avaliação"), at = integer(row.at, 0, observed, "data"),
					status = phase, receiptId = receipt,
				})
			end

			for id, value in pairs(object(raw.offers, "offers")) do
				identifier(id, "offerId")
				local row = object(value, "offer")
				local seller, buyer = user(row.seller), user(row.buyer)
				wallet(staged, seller)
				wallet(staged, buyer)
				assert(seller ~= buyer and keyOwner(id, seller) and row.id == id, "identidade de oferta incompatível")
				local phase, receipt = status(row.status), optionalId(row.receiptId, "receiptId")
				assert((phase == "sold") == (receipt ~= nil), "recibo de oferta incompatível")
				local started = integer(row.at, 0, observed, "data")
				local itemId = identifier(row.itemId, "itemId")
				local def = assert(deps.item(itemId), "item inexistente")
				local count, instance = integer(row.quantity, 1, 200, "quantity"), optionalId(row.instanceId, "instanceId")
				assert(def.tradable and (if def.individual then count == 1 and instance ~= nil else instance == nil),
					"item de oferta incompatível")
				staged.offers[id] = table.freeze({
					id = id, seller = seller, buyer = buyer, itemId = itemId, quantity = count, instanceId = instance,
					price = integer(row.price, 1, cfg.transactionCap, "preço"), version = integer(row.version, 1, MAX_ID, "versão"),
					at = started, expiresAt = integer(row.expiresAt, started + cfg.offerTtl, started + cfg.offerTtl, "expiração"),
					status = phase, receiptId = receipt,
				})
			end

			for _, value in ipairs(array(raw.journal)) do
				local row = object(value, "transação")
				local actor, request = user(row.actor), identifier(row.requestId, "requestId", 42)
				local id = key(actor, request)
				assert(row.id == id and not staged.receipts[id], "ID de transação duplicado ou incompatível")
				local operation = kind(row.kind)
				local amount = integer(row.amount, 1, cfg.transactionCap, "valor")
				local subject, reason = optionalId(row.subject, "subject"), optionalId(row.reason, "reason")
				local other = if row.other == nil then nil else user(row.other)
				local version = if row.version == nil then nil else integer(row.version, 1, MAX_ID, "versão")
				local count = if row.quantity == nil then nil else integer(row.quantity, 1, 200, "quantity")
				local instance = optionalId(row.instanceId, "instanceId")
				local bilateral = operation == "transfer" or operation == "horse" or operation == "offer"
				local itemTransaction = operation == "item_buy" or operation == "item_sell"
				local reasoned = operation == "credit" or operation == "debit"
				assert((other ~= nil) == bilateral and (count ~= nil) == itemTransaction
					and (instance == nil or operation == "item_sell") and (version ~= nil) == (operation == "offer")
					and (reason ~= nil) == reasoned and (subject ~= nil) == (operation ~= "transfer" and
						(operation ~= "debit" or (reason ~= nil and PROPERTY_EXPENSE[reason] == true))),
					"campos de transação incompatíveis")
				local expectedFee = if operation == "horse" or operation == "offer" then fee(amount) else 0
				assert(row.fee == expectedFee, "taxa incompatível")
				local at = integer(row.at, staged.at, observed, "data da transação")
				if operation == "horse" then
					local listing = assert(staged.listings[assert(subject, "anúncio ausente")], "anúncio inexistente")
					assert(at >= listing.at and listing.seller == other and listing.price == amount
						and listing.receiptId == id, "venda incompatível com anúncio")
					local prior = staged.lastHorseTrade[listing.horseId]
					assert(not prior or prior.actor == listing.seller, "histórico de propriedade incompatível")
				elseif operation == "offer" then
					local item = assert(staged.offers[assert(subject, "oferta ausente")], "oferta inexistente")
					assert(at >= item.at and at < item.expiresAt and item.seller == other and item.buyer == actor
						and item.price == amount and item.version == version and item.receiptId == id, "confirmação incompatível com oferta")
				elseif operation == "item_buy" or operation == "item_sell" then
					assert(other == nil and subject and count and deps.item(subject), "transação de item inválida")
					local def = assert(deps.item(subject))
					local rule = assert(deps.price(subject), "item sem preço")
					if operation == "item_buy" then
						assert(instance == nil and rule.available and count <= rule.limit and amount == rule.buy * count,
							"compra de estoque incompatível")
					else
						assert(def.tradable and (if def.individual then instance ~= nil and count == 1 else instance == nil),
							"instância de transação incompatível")
						local low = if def.maxDurability then math.max(1, math.floor(rule.sell / 10)) else rule.sell * count
						assert(amount >= low and amount <= rule.sell * count, "revenda de estoque incompatível")
					end
				elseif operation == "credit" then
					assert(other == nil and subject and reason and INCOME[reason], "origem de crédito inválida")
				elseif operation == "debit" then
					assert(other == nil and reason and (EXPENSE[reason] or PROPERTY_EXPENSE[reason]), "origem de débito inválida")
				else
					assert(other, "destino da transferência ausente")
				end
				local tx: Receipt = table.freeze({
					id = id, actor = actor, requestId = request, kind = operation, amount = amount, at = at,
					other = other, subject = subject, fee = expectedFee, version = version,
					quantity = count, instanceId = instance, reason = reason,
				})
				if operation == "credit" then assert(not staged.rewards[rewardKey(tx)], "recompensa duplicada") end
				accept(staged, tx, payments(staged, tx))
			end

			for owner, saved in pairs(savedBalances) do
				assert(wallet(staged, owner).balance == saved, "saldo incompatível com journal")
			end
			for _, listing in pairs(staged.listings) do
				if listing and listing.receiptId then
					local tx = staged.receipts[listing.receiptId]
					assert(tx and tx.kind == "horse" and tx.subject == listing.id, "recibo de anúncio ausente")
				end
			end
			for _, item in pairs(staged.offers) do
				if item and item.receiptId then
					local tx = staged.receipts[item.receiptId]
					assert(tx and tx.kind == "offer" and tx.subject == item.id, "recibo de oferta ausente")
				end
			end
			reconcile(staged)
			staged.at, state = observed, staged
			return true
		end)
	end

	return table.freeze({
		currency = CURRENCY, createWallet = createWallet,
		hasWallet = function(owner: number): boolean return state.wallets[user(owner)] ~= nil end, balance = balance, canAfford = canAfford, history = history,
		credit = credit, debit = debit, transfer = transfer, hasCompetitionPayment = hasCompetitionPayment, propertyPayments = propertyPayments, quote = quote, buyItem = buyItem, sellItem = sellItem,
		estimateHorse = estimate, listHorse = listHorse, listings = listings, cancelListing = cancelListing, buyHorse = buyHorse,
		offer = offer, getOffer = getOffer, reviseOffer = reviseOffer, cancelOffer = cancelOffer, acceptOffer = acceptOffer,
		snapshot = snapshot, restore = restore, reconcile = function() reconcile(state) end,
	})
end

return table.freeze({ new = new })
