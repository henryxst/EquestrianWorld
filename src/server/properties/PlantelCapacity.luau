--!strict

export type Reservation = { read kind: string, read reference: string }
export type Totals = { total: number, occupied: number, reserved: number, available: number, overflow: number }
local MAX = 9007199254740991
local LIMIT = 200

local function integer(value: unknown, lo: number, hi: number, field: string): number
	assert(type(value) == "number" and value >= lo and value <= hi and value % 1 == 0, field .. " inválido")
	return value
end

local function key(kind: string, reference: string): string
	assert(kind == "birth" or kind == "capture" or kind == "purchase", "tipo de reserva inválido")
	assert(type(reference) == "string" and #reference <= 64 and string.match(reference, "^[%w][%w_%-]*$"),
		"referência de reserva inválida")
	return kind .. ":" .. reference
end

local function new(fallback: number?)
	local default = integer(fallback or 8, 1, LIMIT, "capacidade padrão")
	local limits: { [number]: number? } = {}
	local byOwner: { [number]: { [string]: Reservation? }? } = {}

	local function setLimit(owner: number, capacity: number)
		limits[integer(owner, 1, MAX, "ownerUserId")] = integer(capacity, 1, LIMIT, "capacidade")
	end

	local function reservations(owner: number): { Reservation }
		local result: { Reservation } = {}
		local current = byOwner[integer(owner, 1, MAX, "ownerUserId")]
		if current then
			for _, row in pairs(current) do
				if row then table.insert(result, row) end
			end
		end
		table.sort(result, function(a: Reservation, b: Reservation): boolean
			if a.kind == b.kind then return a.reference < b.reference end
			return a.kind < b.kind
		end)
		return result
	end

	local function totals(owner: number, count: number): Totals
		integer(count, 0, MAX, "ocupação")
		local reserved = #reservations(owner)
		local size = limits[owner] or default
		return { total = size, occupied = count, reserved = reserved,
			available = math.max(0, size - count - reserved), overflow = math.max(0, count - size) }
	end

	local function available(owner: number, count: number, kind: string?, reference: string?): boolean
		local current = totals(owner, count)
		local existing = byOwner[owner]
		if kind and reference and existing and existing[key(kind, reference)] then
			return count < current.total and current.reserved <= current.total - count
		end
		return current.available > 0
	end

	local function retain(owner: number, kind: string, reference: string)
		local id = key(kind, reference)
		local set = byOwner[integer(owner, 1, MAX, "ownerUserId")] or {}
		set[id] = table.freeze({ kind = kind, reference = reference })
		byOwner[owner] = set
	end

	local function reserve(owner: number, count: number, kind: string, reference: string)
		assert(available(owner, count, kind, reference), "plantel sem capacidade")
		retain(owner, kind, reference)
	end

	local function release(owner: number, kind: string, reference: string)
		local set = byOwner[integer(owner, 1, MAX, "ownerUserId")]
		local id = key(kind, reference)
		if set then set[id] = nil end
	end

	return table.freeze({
		setLimit = setLimit, totals = totals, reservations = reservations, available = available,
		reserve = reserve, retain = retain, release = release,
	})
end

return table.freeze({ new = new })
