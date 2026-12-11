--!strict

local Interface = require("./InterfaceModel")
export type Request = { id: string, method: "read" | "act", query: Interface.Query?, intent: Interface.Intent? }

local function id(value: unknown): string
	assert(type(value) == "string" and #value <= 48 and string.match(value, "^[%w][%w_%-]*$"), "correlação inválida")
	return value
end

local function unpack(raw: unknown): Request
	assert(type(raw) == "table" and getmetatable(raw) == nil, "envelope inválido")
	local data = raw :: { [string]: unknown }
	for key in pairs(data) do
		assert(key == "protocol" or key == "id" or key == "method" or key == "payload", "campo inválido")
	end
	assert(data.protocol == 1, "protocolo inválido")
	local method, requestId = data.method, id(data.id)
	assert(method == "read" or method == "act", "método inválido")
	assert(type(data.payload) == "table" and getmetatable(data.payload) == nil, "payload inválido")
	local count, bytes = 0, 0
	for key, value in pairs(data.payload :: { [unknown]: unknown }) do
		count += 1
		assert(count <= 8 and type(key) == "string" and #key <= 32, "payload excede limite")
		local kind = type(value)
		if kind == "string" then
			bytes += #(value :: string)
			assert(bytes <= 360, "payload excede limite")
		else
			assert(kind == "number", "payload deve ser plano")
		end
	end
	if method == "read" then return { id = requestId, method = method, query = Interface.query(data.payload) } end
	local action = Interface.intent(data.payload)
	assert(#action.requestId <= 36 and action.version ~= nil, "recibo ou revisão inválida")
	return { id = requestId, method = method, intent = action }
end

return table.freeze({ unpack = unpack })
