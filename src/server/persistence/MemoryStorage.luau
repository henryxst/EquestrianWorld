--!strict

local function clone(value: unknown): unknown
	if type(value) ~= "table" then return value end
	local new: { [unknown]: unknown } = {}
	for key, item in pairs(value :: { [unknown]: unknown }) do new[key] = clone(item) end
	return new
end

local function new()
	local entries: { [string]: unknown } = {}
	local calls = 0
	local faults: { string } = {}
	local enabled = true
	local function update(key: string, transform: (unknown) -> unknown): unknown
		calls += 1
		local fault = table.remove(faults, 1)
		assert(fault ~= "before" and fault ~= "throttle", "falha transitória simulada")
		local proposed = transform(clone(entries[key]))
		if fault == "replay" then proposed = transform(clone(entries[key])) end
		if proposed ~= nil then entries[key] = clone(proposed) end
		assert(fault ~= "after", "resposta ambígua simulada")
		return clone(proposed)
	end
	return {
		update = update, budget = function(): boolean return enabled end, calls = function(): number return calls end,
		seed = function(key: string, value: unknown) entries[key] = clone(value) end,
		peek = function(key: string): unknown return clone(entries[key]) end,
		inject = function(fault: string) table.insert(faults, fault) end,
		enable = function(value: boolean) enabled = value end,
	}
end

return table.freeze({ new = new })
