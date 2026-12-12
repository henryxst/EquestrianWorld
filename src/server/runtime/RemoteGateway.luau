--!strict

type Bucket = { capacity: number, perSecond: number }
type Rule = { read global: Bucket, read read: Bucket, read economic: Bucket, read interaction: Bucket }
type Action = { read kind: string, read requestId: string, read target: string, read reference: string?, read version: number? }
type Request<Q> = { read id: string, read method: string, read query: Q?, read intent: Action? }
type Result = { read ok: boolean, read code: string, read revision: number?, read pending: boolean? }
type Ports<Q> = {
	read unpack: (unknown) -> Request<Q>,
	read available: (number) -> boolean,
	read unavailable: ((number) -> string)?,
	read read: (number, Q) -> (unknown?, string?),
	read run: (number, string, string, number, () -> (boolean, string?)) -> Result,
	read pilot: boolean?, read captureQA: boolean?, read universe: boolean?, read localShow: boolean?, read localHorseMarket: boolean?,
	read apply: (number, Action) -> (boolean, string?),
	read now: () -> number,
	read log: (string, string) -> (),
}
type Counter = { tokens: number, at: number, nextLog: number }

local DEFAULT = {
	global = { capacity = 20, perSecond = 6 }, read = { capacity = 12, perSecond = 4 },
	economic = { capacity = 3, perSecond = 0.5 }, interaction = { capacity = 6, perSecond = 2 },
}
local HORSE_MARKET = { list_horse = true, buy_horse = true, cancel_listing = true }
local SHOW = { enter_event = true, withdraw_event = true }
local ECONOMIC: { [string]: boolean? } = {
	buy_item = true, sell_item = true, build = true, upgrade = true, expand = true, store = true, withdraw = true,
}
local INTERACTION: { [string]: boolean? } = {
	feed = true, water = true, groom = true, rest = true, equip = true, unequip = true, allocate = true,
	breed = true, register_birth = true, train = true, cancel_training = true, finish_training = true,
}
local SAFE: { [string]: boolean? } = {
	blocked = true, unavailable = true, insufficient_funds = true, stale = true, not_owner = true,
	receipt_capacity = true, id_conflict = true, load_failed = true, rate_limited = true,
	profile_loading = true, profile_locked = true, profile_failed = true,
}

local PILOT = {feed_stock=true,avatar=true,decorate=true,remove_decor=true,purchase_prospect=true}
local CAPTURE = {observe=true,approach=true,cancel_encounter=true,capture_step=true,capture_finish=true}
local UNIVERSE = {staff_hire=true,staff_dismiss=true,staff_shift=true,staff_task=true,travel_request=true,plot_buy=true,plot_expand=true,plot_select=true,plot_access=true,
	estate_place=true,estate_move=true,estate_remove=true}
local function supports(action: string, pilot: boolean?, captureQA: boolean?, universe: boolean?, localShow: boolean?, localHorseMarket: boolean?): boolean
	return (localShow == true and SHOW[action] == true) or (localHorseMarket == true and HORSE_MARKET[action] == true) or ECONOMIC[action] == true or INTERACTION[action] == true or (universe==true and UNIVERSE[action]==true)
		or (pilot == true and PILOT[action] == true) or (captureQA == true and CAPTURE[action] == true)
end

local function new<Q>(ports: Ports<Q>, config: Rule?)
	local rules = config or DEFAULT
	local subjects: { [number]: { [string]: Counter } } = {}
	for _, limit in ipairs({rules.global, rules.read, rules.economic, rules.interaction}) do
		assert(limit.capacity >= 1 and limit.capacity <= 100 and limit.perSecond > 0 and limit.perSecond <= 30,
			"orçamento de entrada inválido")
	end

	local function take(owner: number, group: string, rule: Bucket): boolean
		local stamp = ports.now()
		local counters = subjects[owner] or {}
		subjects[owner] = counters
		local entry = counters[group] or { tokens = rule.capacity, at = stamp, nextLog = stamp }
		local at = math.max(entry.at, stamp)
		entry.tokens = math.min(rule.capacity, entry.tokens + (at - entry.at) * rule.perSecond)
		entry.at = at
		counters[group] = entry
		if entry.tokens < 1 then
			if at >= entry.nextLog then
				entry.nextLog = at + 15
				ports.log("rate_limited", group)
			end
			return false
		end
		entry.tokens -= 1
		return true
	end

	type Reply = { protocol: number, id: string, ok: boolean, code: string?, payload: unknown? }
	local function reply(id: string, ok: boolean, code: string?, payload: unknown?): Reply
		return { protocol = 1, id = id, ok = ok, code = code, payload = payload }
	end

	local function handle(owner: number, raw: unknown): Reply?
		if type(owner) ~= "number" or owner <= 0 or owner > 9_007_199_254_740_991 or owner % 1 ~= 0 then return nil end
		if not take(owner, "global", rules.global) then return nil end
		local decoded, request = pcall(ports.unpack, raw)
		if not decoded then
			ports.log("rejected", "payload")
			return nil
		end
		if not ports.available(owner) then
			local code = if ports.unavailable then ports.unavailable(owner) else "unavailable"
			return reply(request.id, false, if SAFE[code] then code else "unavailable")
		end
		if request.method == "read" then
			if not take(owner, "read", rules.read) then return reply(request.id, false, "rate_limited") end
			local ok, projected, code = pcall(ports.read, owner, assert(request.query))
			if not ok or projected == nil then return reply(request.id, false, if code and SAFE[code] then code else "load_failed") end
			return reply(request.id, true, nil, projected)
		end
		local action = assert(request.intent)
		if not supports(action.kind,ports.pilot,ports.captureQA,ports.universe,ports.localShow,ports.localHorseMarket) then return reply(request.id, false, "unavailable") end
		local economic = HORSE_MARKET[action.kind] == true or ECONOMIC[action.kind] == true or action.kind=="decorate" or action.kind=="purchase_prospect" or action.kind=="staff_hire" or action.kind=="plot_buy" or action.kind=="plot_expand" or action.kind=="estate_place"
		if not take(owner, if economic then "economic" else "interaction", if economic then rules.economic else rules.interaction) then
			return reply(request.id, false, "rate_limited")
		end
		local signature = table.concat({ action.kind, action.target, action.reference or "-", tostring(action.version) }, ":")
		local ok, result = pcall(ports.run, owner, action.requestId, signature, assert(action.version), function()
			return ports.apply(owner, action)
		end)
		if not ok then
			ports.log("request_failed", "integration")
			return reply(request.id, false, "unavailable")
		end
		if not result.ok then ports.log("rejected", if SAFE[result.code] then result.code else "blocked") end
		return reply(request.id, true, nil, { requestId = action.requestId, ok = result.ok,
			code = if SAFE[result.code] then result.code else nil, revision = result.revision, pending = result.pending })
	end

	return table.freeze({
		handle = handle, forget = function(owner: number) subjects[owner] = nil end,
	})
end

return table.freeze({ new = new, supports = supports, universe = function(kind:string): boolean return UNIVERSE[kind]==true end })
