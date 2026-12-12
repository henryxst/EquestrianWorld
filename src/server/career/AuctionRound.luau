--!strict

-- This quote book does not hold or move SEL or horses. Runtime commerce stays closed.
export type Bid = { read owner: number, read amount: number, read revision: number }
export type Config = {
	read seller: number, read horse: string, read opening: number, read increment: number, read ends: number,
}
local maxPrice = 1_000_000

local function whole(value: number, minimum: number, maximum: number): boolean
	return value >= minimum and value <= maximum and value % 1 == 0
end

local function new(cfg: Config, now: () -> number, eligible: (number, number) -> boolean)
	local initial = now()
	local seller, horse, opening, increment, ends = cfg.seller, cfg.horse, cfg.opening, cfg.increment, cfg.ends
	assert(whole(seller, 1, 9_007_199_254_740_991) and #horse > 0 and #horse <= 70 and horse:match("^[%w_%-]+$")
		and whole(opening, 1, maxPrice) and whole(increment, 1, maxPrice)
		and whole(ends, initial + 1, initial + 86400), "leilão inválido")

	local highest: Bid? = nil
	local observed = initial
	local revision = 0
	local closed, checking = false, false

	local function clock(): number
		local at = now()
		assert(whole(at, 0, 9_007_199_254_740_991), "relógio inválido")
		observed = math.max(observed, at)
		return observed
	end

	local function minimum(): number
		return if highest then highest.amount + increment else opening
	end

	local function bid(owner: number, amount: number, expected: number): (boolean, string)
		if checking or expected ~= revision then return false, "stale" end
		if closed or clock() >= ends then return false, "closed" end
		if not whole(owner, 1, 9_007_199_254_740_991) or owner == seller
			or (highest and highest.owner == owner) or not whole(amount, minimum(), maxPrice) then return false, "invalid_bid" end
		checking = true
		local ok, allowed = pcall(eligible, owner, amount)
		checking = false
		if not ok or not allowed then return false, "ineligible" end
		if clock() >= ends then return false, "closed" end
		revision += 1
		highest = table.freeze({ owner = owner, amount = amount, revision = revision })
		return true, "accepted"
	end

	local function close(): (boolean, Bid?)
		if checking or clock() < ends then return false, nil end
		closed = true
		return true, highest
	end

	local function read()
		return table.freeze({ horse = horse, ends = ends, revision = revision, highest = highest,
			nextMinimum = minimum(), closed = closed or clock() >= ends })
	end

	return table.freeze({ bid = bid, close = close, read = read })
end

return table.freeze({ new = new })
