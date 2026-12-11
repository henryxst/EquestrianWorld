--!strict

export type Hoof = "LF" | "RF" | "LH" | "RH"
export type Event = { read frame: number, read hoof: Hoof, read kind: "contact" | "lift" }
export type SwingSample = {
	read frame: number, read hoof: Hoof, read kind: "advance" | "flexion" | "extension",
	read angleDegrees: number?,
}
export type TrunkSample = { read frame: number, read height: number, read pitchDegrees: number }
export type Cycle = {
	read first: number, read stop: number, read fps: number, read source: string,
	read events: { Event }, read swing: { SwingSample }?, read trunk: { TrunkSample }?,
}
local FEET: { Hoof } = { "LF", "RF", "LH", "RH" }
table.freeze(FEET)

local function finite(n: unknown, low: number, high: number): number
	assert(type(n) == "number" and n >= low and n <= high, "medida fora do intervalo")
	return n
end

type Landing = { hoof: Hoof, phase: number, support: number, swing: number, swingSeconds: number, supportSeconds: number }
type Analysis = {
	source: string, cycleSeconds: number, cyclesPerMinute: number, contactsPerMinute: number, fourDistinct: boolean,
	landings: { Landing }, gapsSeconds: { number }, spreadSeconds: number, support: { [number]: number },
	pairs: { lateral: number, diagonal: number, front: number, hind: number }, bodySuspensionSeconds: number,
	trunkHeightRange: number?, trunkPitchRange: number?,
}

local function range(lo: number, hi: number): number return hi - lo end

local function analyze(cycle: Cycle): Analysis
	local start = finite(cycle.first, 0, 1e9)
	local stop = finite(cycle.stop, start + 2, 1e9)
	local fps = finite(cycle.fps, 1, 1000)
	assert(start % 1 == 0 and stop % 1 == 0 and type(cycle.source) == "string" and #cycle.source > 0, "metadados inválidos")
	assert(#cycle.events == 8, "um contato e uma elevação por casco são exigidos")
	local frames = stop - start
	local contact: { [Hoof]: number } = {}
	local lift: { [Hoof]: number } = {}
	local edges = { 0, 1 }
	local last = start
	for _, event in ipairs(cycle.events) do
		local frame = finite(event.frame, start, stop - 1)
		assert(frame % 1 == 0 and frame >= last and table.find(FEET, event.hoof), "evento temporal inválido")
		last = frame
		assert(event.kind == "contact" or event.kind == "lift", "evento de casco desconhecido")
		local map = if event.kind == "contact" then contact else lift
		assert(map[event.hoof] == nil, "evento duplicado")
		map[event.hoof] = (frame - start) / frames
		table.insert(edges, map[event.hoof])
	end
	local landings: { Landing } = {}
	local duration = frames / fps
	for _, hoof in ipairs(FEET) do
		local land = assert(contact[hoof], "contato ausente")
		local up = assert(lift[hoof], "elevação ausente")
		local support = (up - land) % 1
		assert(support > 0, "fase de apoio com duração zero")
		table.insert(landings, { hoof = hoof, phase = land, support = support, swing = 1 - support,
			swingSeconds = (1 - support) * duration, supportSeconds = support * duration })
	end
	table.sort(landings, function(a: Landing, b: Landing): boolean
		return if a.phase == b.phase then a.hoof < b.hoof else a.phase < b.phase
	end)
	table.sort(edges)
	local pairTime = { lateral = 0, diagonal = 0, front = 0, hind = 0 }
	local bySupport: { [number]: number } = { [0] = 0, 0, 0, 0, 0 }
	for index = 2, #edges do
		local interval = edges[index] - edges[index - 1]
		if interval > 0 then
			local mid = edges[index - 1] + interval / 2
			local feet: { Hoof } = {}
			for _, landing in ipairs(landings) do
				if (mid - landing.phase) % 1 < landing.support then table.insert(feet, landing.hoof) end
			end
			bySupport[#feet] += interval
			if #feet == 2 then
				local a, b = feet[1], feet[2]
				if string.sub(a, 2, 2) == string.sub(b, 2, 2) then
					if string.sub(a, 2, 2) == "F" then pairTime.front += interval else pairTime.hind += interval end
				elseif string.sub(a, 1, 1) == string.sub(b, 1, 1) then pairTime.lateral += interval
				else pairTime.diagonal += interval end
			end
		end
	end
	local gaps, minGap, maxGap = {}, 1, 0
	for index, landing in ipairs(landings) do
		local nextPhase = if index == #landings then landings[1].phase + 1 else landings[index + 1].phase
		local gap = nextPhase - landing.phase
		minGap, maxGap = math.min(minGap, gap), math.max(maxGap, gap)
		table.insert(gaps, gap * duration)
	end
	local minHeight: number, maxHeight: number = math.huge, -math.huge
	local minPitch: number, maxPitch: number = math.huge, -math.huge
	local count = 0
	last = start - 1
	for _, sample in ipairs(cycle.trunk or {}) do
		local frame = finite(sample.frame, start, stop - 1)
		assert(frame % 1 == 0 and frame > last, "amostra de tronco fora de ordem")
		last = frame
		local height, pitch = finite(sample.height, -1000, 1000), finite(sample.pitchDegrees, -180, 180)
		minHeight, maxHeight = math.min(minHeight, height), math.max(maxHeight, height)
		minPitch, maxPitch = math.min(minPitch, pitch), math.max(maxPitch, pitch)
		count += 1
	end
	local sampleLast: { [Hoof]: number } = {}
	for _, sample in ipairs(cycle.swing or {}) do
		local frame = finite(sample.frame, start, stop - 1)
		assert(frame % 1 == 0 and table.find(FEET, sample.hoof) and frame >= (sampleLast[sample.hoof] or start),
			"amostra de balanço inválida")
		assert(sample.kind == "advance" or sample.kind == "flexion" or sample.kind == "extension", "fase desconhecida")
		if sample.angleDegrees ~= nil then finite(sample.angleDegrees, -180, 180) end
		local phase = (frame - start) / frames
		local down, up = assert(contact[sample.hoof]), assert(lift[sample.hoof])
		assert((phase - down) % 1 >= (up - down) % 1,
			"marca de balanço durante apoio")
		sampleLast[sample.hoof] = frame
	end
	return {
		source = cycle.source, cycleSeconds = duration, cyclesPerMinute = 60 / duration,
		contactsPerMinute = 240 / duration, fourDistinct = minGap > 0, landings = landings,
		gapsSeconds = gaps, spreadSeconds = (maxGap - minGap) * duration, support = bySupport, pairs = pairTime,
		bodySuspensionSeconds = bySupport[0] * duration,
		trunkHeightRange = if count > 0 then range(assert(minHeight), assert(maxHeight)) else nil,
		trunkPitchRange = if count > 0 then range(assert(minPitch), assert(maxPitch)) else nil,
	}
end

local function compare(clip: Cycle, reference: Cycle)
	local a, b = analyze(clip), analyze(reference)
	local deltas: { [Hoof]: { phase: number, support: number } } = {}
	local function aligned(cycle: typeof(a)): { [Hoof]: number }
		local origin = 0
		for _, sample in ipairs(cycle.landings) do if sample.hoof == "LF" then origin = sample.phase end end
		local locations: { [Hoof]: number } = {}
		for _, sample in ipairs(cycle.landings) do locations[sample.hoof] = (sample.phase - origin) % 1 end
		return locations
	end
	local phaseA, phaseB = aligned(a), aligned(b)
	for _, row in ipairs(a.landings) do
		for _, base in ipairs(b.landings) do
			if row.hoof == base.hoof then
				local raw = phaseA[row.hoof] - phaseB[row.hoof]
				deltas[row.hoof] = { phase = (raw + 0.5) % 1 - 0.5, support = row.support - base.support }
				break
			end
		end
	end
	return { perHoof = deltas, cadenceDelta = a.cyclesPerMinute - b.cyclesPerMinute,
		heightDelta = if a.trunkHeightRange and b.trunkHeightRange then a.trunkHeightRange - b.trunkHeightRange else nil,
		pitchDelta = if a.trunkPitchRange and b.trunkPitchRange then a.trunkPitchRange - b.trunkPitchRange else nil }
end

return table.freeze({ feet = FEET, analyze = analyze, compare = compare })
