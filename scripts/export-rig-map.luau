--!strict

local Rig = require("../src/shared/visual/RigContract")

local function object(map: { [string]: string }): string
	local keys: { string } = {}
	for key in pairs(map) do table.insert(keys, key) end
	table.sort(keys)
	local parts: { string } = {}
	-- Names in the contract are ASCII letters, digits and underscores.
	for _, key in ipairs(keys) do table.insert(parts, string.format('"%s":"%s"', key, map[key])) end
	return "{" .. table.concat(parts, ",") .. "}"
end

print(string.format('{"version":"%s","root":"root","parents":%s,"attachments":%s}',
	Rig.version, object(Rig.parents), object(Rig.attachments)))
