--!strict

local tracks = table.freeze({ "breeder", "trainer", "competitor", "merchant", "manager" })
local trackSet: { [string]: boolean } = {}
for _, track in ipairs(tracks) do trackSet[track] = true end
local limit = 24

type Record = { [string]: { string } }
type Saved = { owner: number, tracks: Record }

local function validId(value: string): boolean
	return #value > 0 and #value <= 120 and value:match("^[%w_%-]+$") ~= nil
end

local function new()
	local records: { [number]: Record } = {}

	local function record(owner: number, track: string, evidence: string): boolean
		assert(owner > 0 and owner <= 9_007_199_254_740_991 and owner % 1 == 0 and trackSet[track] and validId(evidence), "progresso inválido")
		local profile: Record = records[owner] or {}
		local entries: { string } = profile[track] or {}
		if #entries >= limit or table.find(entries, evidence) then return false end
		table.insert(entries, evidence)
		profile[track], records[owner] = entries, profile
		return true
	end

	local function read(owner: number): { [string]: number }
		local output: { [string]: number } = {}
		local profile = records[owner]
		for _, track in ipairs(tracks) do
			local entries = if profile then profile[track] else nil
			output[track] = if entries then #entries else 0
		end
		return output
	end

	local function snapshot(): { version: number, entries: { Saved } }
		local entries: { Saved } = {}
		for owner, profile in pairs(records) do
			local copy: Record = {}
			for track, keys in pairs(profile) do copy[track] = table.clone(keys) end
			table.insert(entries, { owner = owner, tracks = copy })
		end
		table.sort(entries, function(a: Saved, b: Saved) return a.owner < b.owner end)
		return { version = 1, entries = entries }
	end

	local function restore(raw: unknown)
		if raw == nil then
			records = {}
			return
		end
		assert(type(raw) == "table", "progresso ausente")
		local input = raw :: { version: number, entries: { Saved } }
		assert(input.version == 1 and type(input.entries) == "table", "esquema de carreira inválido")
		local rebuilt: { [number]: Record } = {}
		for index, entry in pairs(input.entries) do
			assert(type(index) == "number" and index % 1 == 0 and index >= 1 and index <= #input.entries
				and type(entry) == "table" and type(entry.owner) == "number" and entry.owner % 1 == 0
				and entry.owner > 0 and entry.owner <= 9_007_199_254_740_991 and not rebuilt[entry.owner]
				and type(entry.tracks) == "table", "perfil de carreira inválido")
			local copy: Record = {}
			for track, keys in pairs(entry.tracks) do
				assert(trackSet[track] and type(keys) == "table" and #keys <= limit, "trilha inválida")
				local seen: { [string]: boolean } = {}
				for i, key in pairs(keys) do
					assert(type(i) == "number" and i % 1 == 0 and i >= 1 and i <= #keys
						and type(key) == "string" and validId(key) and not seen[key], "evidência inválida")
					seen[key] = true
				end
				copy[track] = table.clone(keys)
			end
			rebuilt[entry.owner] = copy
		end
		records = rebuilt
	end

	return table.freeze({ record = record, read = read, snapshot = snapshot, restore = restore })
end

return table.freeze({ new = new, tracks = tracks, limit = limit })
