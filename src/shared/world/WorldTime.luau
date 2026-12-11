--!strict

local states = table.freeze({"sol", "parcial", "nublado", "chuva", "neblina", "tempestade"})
local weights: { [string]: { number } } = {
	campos = table.freeze({35, 29, 18, 10, 6, 2}),
	mata = table.freeze({22, 27, 23, 14, 10, 4}),
}
table.freeze(weights)
local durations = table.freeze({420, 360, 300, 240, 260, 150})
local function hour(now: number, anchor: number, seconds: number): number
	assert(seconds > 0 and seconds < math.huge, "duração de ciclo inválida")
	return ((now-anchor)%seconds)/seconds*24
end
local function climate(seed: number, period: number, region: string, previous: string?): (string, number)
	local w = weights[region] or weights.campos
	local draw = (bit32.bxor(seed % 4294967296, ((period + 1) * 1103515245) % 4294967296) % 100)
	for index, value in ipairs(w) do
		if draw < value then
			-- A tempestade tem passagem intermediária depois do céu aberto.
			local result = if index == 6 and previous == "sol" then 3 else index
			return states[result], durations[result]
		end
		draw -= value
	end
	return "sol", durations[1]
end
return table.freeze({ hour = hour, climate = climate, cycle = 3600 })
