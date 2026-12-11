--!strict

export type Receipt = { signature: string, revision: number }
export type Profile = {
	userId: number, createdAt: number, lastAccess: number, revision: number,
	preferences: { scale: number, largeText: boolean, reduceMotion: boolean }, processed: { [string]: Receipt },
}
export type Profiles = { [string]: Profile }
export type Lease = { session: string, server: string, expiresAt: number }
export type Record = {
	schemaVersion: number, revision: number, fence: number, lease: Lease?,
	lastWrite: string?, profiles: Profiles, systems: unknown?,
}

local MAX = 9_007_199_254_740_991
local BUDGET = 2_700_000
local VERSION = 1
type Object = { [string]: unknown }

local function integer(value: unknown, minimum: number, maximum: number?): number
	assert(type(value) == "number" and value >= minimum and value <= (maximum or MAX) and value % 1 == 0,
		"inteiro persistente inválido")
	return value
end

local function key(userId: number): string return string.format("%.0f", integer(userId, 1)) end
local function identifier(value: unknown): string
	assert(type(value) == "string" and #value <= 100 and string.match(value, "^[%w][%w_%-]*$"), "identificador persistente inválido")
	return value
end

local function object(value: unknown): Object
	assert(type(value) == "table" and getmetatable(value) == nil, "registro persistente inválido")
	return value :: Object
end

-- Conservative estimate for JSON encoding, including control escapes and repeated table references.
local function serializable(value: unknown)
	local remaining = BUDGET
	local stack: { [unknown]: boolean } = {}
	local function consume(amount: number)
		remaining -= amount
		assert(remaining >= 0, "agregado excede o orçamento de bytes")
	end
	local function check(item: unknown, depth: number)
		assert(depth <= 24, "agregado profundo demais")
		local kind = type(item)
		if kind == "string" then
			local content = item :: string
			assert(utf8.len(content) ~= nil, "UTF-8 inválido")
			consume(#content * 6 + 2)
		elseif kind == "number" then
			assert(item == item and item ~= math.huge and item ~= -math.huge, "número não finito")
			consume(32)
		elseif kind == "boolean" or kind == "nil" then
			consume(5)
		else
			local map = object(item)
			assert(not stack[map], "ciclo no agregado")
			stack[map] = true
			consume(2)
			local count, largest, numeric = 0, 0, false
			for index, member in pairs(map :: { [unknown]: unknown }) do
				consume(2)
				count += 1
				if type(index) == "string" then
					check(index, depth + 1)
				else
					largest = math.max(largest, integer(index, 1))
					numeric = true
				end
				check(member, depth + 1)
			end
			assert(not numeric or (largest == count and #(map :: { unknown }) == count), "array esparso ou misturado")
			stack[map] = nil
		end
	end
	check(value, 0)
	return BUDGET - remaining
end

local function preferences(raw: unknown): { scale: number, largeText: boolean, reduceMotion: boolean }
	local data: Object = if raw == nil then {} else object(raw)
	local scale = if data.scale == nil then 1 else data.scale
	assert(type(scale) == "number" and scale >= 0.85 and scale <= 1.2, "escala persistente inválida")
	assert(data.largeText == nil or type(data.largeText) == "boolean", "preferência inválida")
	assert(data.reduceMotion == nil or type(data.reduceMotion) == "boolean", "preferência inválida")
	return { scale = scale, largeText = data.largeText == true, reduceMotion = data.reduceMotion == true }
end

local function profile(userId: number, now: number): Profile
	return { userId = userId, createdAt = now, lastAccess = now, revision = 0, preferences = preferences(nil), processed = {} }
end

local function load(raw: unknown): Record
	if raw == nil then return { schemaVersion = VERSION, revision = 0, fence = 0, profiles = {} } end
	serializable(raw)
	local data = object(raw)
	assert(data.schemaVersion == 0 or data.schemaVersion == VERSION, "versão persistente desconhecida")
	local legacy = data.schemaVersion == 0
	for field in pairs(data) do
		assert(field == "schemaVersion" or field == "revision" or field == "fence" or field == "profiles"
			or field == "systems" or field == "lease" or field == "lastWrite", "campo persistente desconhecido")
	end
	local revision = integer(data.revision, 0)
	local fence = integer(if legacy and data.fence == nil then 0 else data.fence, 0)
	local result: Record = { schemaVersion = VERSION, revision = revision, fence = fence, profiles = {}, systems = data.systems }
	for index, rawProfile in pairs(object(data.profiles)) do
		local value = object(rawProfile)
		for field in pairs(value) do
			assert(field == "userId" or field == "createdAt" or field == "lastAccess" or field == "revision"
				or field == "preferences" or field == "processed", "campo de perfil desconhecido")
		end
		local userId = integer(value.userId, 1)
		assert(index == key(userId), "identidade incompatível no perfil")
		local created = integer(value.createdAt, 0)
		local last = integer(if legacy and value.lastAccess == nil then created else value.lastAccess, created)
		local generation = integer(if legacy and value.revision == nil then 0 else value.revision, 0)
		local processed: { [string]: Receipt } = {}
		local count = 0
		for token, rawReceipt in pairs(if legacy and value.processed == nil then {} else object(value.processed)) do
			count += 1
			assert(count <= 512, "limite de recibos por perfil")
			local receipt = object(rawReceipt)
			local signature = receipt.signature
			assert(type(signature) == "string" and #signature <= 280, "assinatura persistente inválida")
			processed[identifier(token)] = { signature = signature, revision = integer(receipt.revision, 1, generation) }
		end
		result.profiles[index] = { userId = userId, createdAt = created, lastAccess = last, revision = generation,
			preferences = preferences(value.preferences), processed = processed }
	end
	if data.lease ~= nil then
		local lease = object(data.lease)
		assert(fence > 0, "fencing inválido")
		result.lease = { session = identifier(lease.session), server = identifier(lease.server), expiresAt = integer(lease.expiresAt, 1) }
	end
	if data.lastWrite ~= nil then result.lastWrite = identifier(data.lastWrite) end
	assert(result.systems ~= nil or next(result.profiles) == nil, "perfil sem agregado de serviços")
	return result
end

return table.freeze({ load = load, profile = profile, preferences = preferences, key = key, id = identifier,
	integer = integer, serializable = serializable })
