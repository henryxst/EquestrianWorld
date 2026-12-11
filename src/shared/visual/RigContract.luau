--!strict

local VERSION = "equine_v1"
local parents: { [string]: string } = {
	pelvis = "root", lumbar = "pelvis", thorax = "lumbar", neck_base = "thorax", neck_tip = "neck_base",
	head = "neck_tip", jaw = "head", ear_L = "head", ear_R = "head", tail_base = "pelvis", tail_tip = "tail_base",
}
local semantics: { string } = { "root", "pelvis", "lumbar", "thorax", "neck_base", "neck_tip", "head",
	"jaw", "ear_L", "ear_R", "tail_base", "tail_tip" }
local chains = {
	front = { root = "thorax", joints = { "scapula", "humerus", "radius", "carpus", "metacarpus", "fetlock", "pastern", "hoof" } },
	hind = { root = "pelvis", joints = { "hip", "femur", "stifle", "tibia", "hock", "metatarsus", "fetlock", "pastern", "hoof" } },
}
for _, side in ipairs({ "L", "R" }) do
	for _, limb in ipairs({ "front", "hind" }) do
		local chain = if limb == "front" then chains.front else chains.hind
		local parent = chain.root
		for _, joint in ipairs(chain.joints) do
			local name = limb .. "_" .. joint .. "_" .. side
			parents[name] = parent
			table.insert(semantics, name)
			parent = name
		end
	end
end

local attachments: { [string]: string } = {
	mount = "thorax", rider_pose = "thorax", approach_L = "root", approach_R = "root",
	dismount_L = "root", dismount_R = "root", saddle = "thorax", saddle_pad = "thorax",
	stirrup_L = "thorax", stirrup_R = "thorax", bridle = "head", halter = "head",
	rein_L = "head", rein_R = "head", protection_front_L = "front_metacarpus_L",
	protection_front_R = "front_metacarpus_R", protection_hind_L = "hind_metatarsus_L",
	protection_hind_R = "hind_metatarsus_R", accessory = "thorax",
	hoof_front_L = "front_hoof_L", hoof_front_R = "front_hoof_R",
	hoof_hind_L = "hind_hoof_L", hoof_hind_R = "hind_hoof_R",
}

local optional: { [string]: boolean? } = {
	jaw = true, ear_L = true, ear_R = true, tail_tip = true, neck_tip = true,
	front_pastern_L = true, front_pastern_R = true, hind_pastern_L = true, hind_pastern_R = true,
}

export type Bone = { read name: string, read parent: string?, read role: "root" | "deform" | "control" }

local function validName(name: unknown): boolean
	return type(name) == "string" and #name > 0 and #name <= 90 and not string.find(name, "%c")
end

local function validate(version: string, bones: { Bone }, mapping: { [string]: string }): { [string]: string }
	assert(version == VERSION, "versão de rig incompatível")
	assert(#bones > 0 and #bones <= 400, "quantidade de ossos inválida")
	local byName: { [string]: Bone } = {}
	for _, bone in ipairs(bones) do
		assert(validName(bone.name) and not byName[bone.name], "nome de osso inválido ou duplicado")
		assert(bone.role == "root" or bone.role == "deform" or bone.role == "control", "função de osso inválida")
		byName[bone.name] = bone
	end
	assert(mapping.root and byName[mapping.root] and byName[mapping.root].role == "root", "raiz de referência ausente")
	for _, bone in ipairs(bones) do
		local visited: { [string]: boolean } = { [bone.name] = true }
		local cursor = bone.parent
		while cursor do
			assert(not visited[cursor] and byName[cursor], "hierarquia ausente ou cíclica")
			visited[cursor] = true
			cursor = byName[cursor].parent
		end
	end

	local used: { [string]: string } = {}
	for _, semantic in ipairs(semantics) do
		local actual = mapping[semantic]
		if actual == nil and optional[semantic] then continue end
		assert(actual, "osso semântico ausente: " .. semantic)
		local bone = assert(byName[actual], "osso de origem ausente")
		assert(not used[actual], "um osso mapeia dois papéis")
		assert(bone.role == (if semantic == "root" then "root" else "deform"), "controle não pode ocupar papel de deformação")
		used[actual] = semantic
	end
	for semantic in pairs(mapping) do
		assert(semantic == "root" or parents[semantic], "papel semântico desconhecido")
	end

	for child, parent in pairs(parents) do
		if not mapping[child] then continue end
		while not mapping[parent] do parent = parents[parent] end
		local cursor = byName[mapping[child]].parent
		while cursor and not used[cursor] do cursor = byName[cursor].parent end
		assert(cursor == mapping[parent], "ramo incompatível com a anatomia: " .. child)
	end
	return table.freeze(table.clone(mapping))
end

local function attachmentMap(version: string, source: { [string]: { read name: string, read parentBone: string } },
	boneMap: { [string]: string }): { [string]: string }
	assert(version == VERSION, "attachments de outro rig")
	local used: { [string]: boolean } = {}
	local result: { [string]: string } = {}
	for semantic, ownerBone in pairs(attachments) do
		local entry = assert(source[semantic], "attachment ausente: " .. semantic)
		assert(validName(entry.name) and not used[entry.name], "attachment inválido ou duplicado")
		assert(boneMap[ownerBone] and boneMap[ownerBone] == entry.parentBone, "attachment no osso errado")
		used[entry.name], result[semantic] = true, entry.name
	end
	for semantic in pairs(source) do assert(attachments[semantic], "attachment semântico desconhecido") end
	return table.freeze(result)
end

return table.freeze({
	version = VERSION, semantics = table.freeze(semantics), parents = table.freeze(parents),
	attachments = table.freeze(attachments), optional = table.freeze(optional), validate = validate, attachmentMap = attachmentMap,
})
