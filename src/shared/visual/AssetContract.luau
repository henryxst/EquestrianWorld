--!strict

local Rig = require("./RigContract")
local Animation = require("./AnimationCatalog")
export type Kind = "horse" | "terrain" | "haras" | "stable" | "paddock" | "pasture" | "fence" | "gate"
	| "roundpen" | "track" | "arena" | "vegetation" | "rock" | "road" | "trail" | "lake" | "river" | "equipment"
type Status = "pending" | "fixture" | "review" | "approved"
type XYZ = { read x: number, read y: number, read z: number }
type License = { read origin: string, read reference: string, read commercial: boolean, read modify: boolean }
type Texture = { read path: string, read width: number, read height: number, read channel: string }
type Mesh = {
	read vertices: number, read triangles: number, read materials: { string }, read textures: { Texture },
}
type Level = { read file: string, read distance: number, read triangles: number }
type Evidence = { read reviewer: string, read reference: string }
export type Manifest = {
	read schemaVersion: number, read id: string, read version: number, read kind: Kind, read status: Status,
	read origin: string?, read license: License?, read file: string?, read dimensions: XYZ?, read unit: string?,
	read forward: string?, read up: string?, read metersPerUnit: number?, read scale: number?, read pivot: XYZ?, read mesh: Mesh?,
	read rigVersion: string?, read animations: { string }?, read attachments: { [string]: string }?, read lods: { Level }?,
	read collision: string?, read interactions: { string }?, read streaming: string?,
	read breed: string?, read sex: string?, read ageBand: string?, read gaitFocus: string?,
	read quality: { [string]: Evidence }?,
}
local kinds: { Kind } = { "horse", "terrain", "haras", "stable", "paddock", "pasture", "fence", "gate",
	"roundpen", "track", "arena", "vegetation", "rock", "road", "trail", "lake", "river", "equipment" }
local gates = { "anatomy", "topology", "rig", "skin", "animation", "marcha_picada", "export", "studio", "mount", "performance" }
local worldGates = { "topology", "export", "studio", "performance" }
local function number(value: unknown, low: number, high: number, metric: string): number
	assert(type(value) == "number" and value >= low and value <= high, metric .. " inválido")
	return value
end

local function id(value: unknown): string
	assert(type(value) == "string" and #value <= 80 and string.match(value, "^[%w][%w_%-]*$"), "identificador inválido")
	return value
end

local function path(value: unknown): string
	assert(type(value) == "string" and #value <= 240 and string.match(value, "^[%w_][%w_./-]*$"),
		"caminho relativo inválido")
	assert(not string.find(value, "//", 1, true) and not string.match(value, "/$"), "caminho relativo inválido")
	for segment in string.gmatch(value, "[^/]+") do assert(segment ~= ".." and segment ~= ".", "caminho fora do pacote") end
	return value
end

local function validate(manifest: Manifest, exists: ((string) -> boolean)?): boolean
	assert(manifest.schemaVersion == 1 and table.find(kinds, manifest.kind), "esquema ou classe de asset inválido")
	id(manifest.id)
	assert(number(manifest.version, 1, 1e6, "versão") % 1 == 0, "versão fracionária")
	local status = manifest.status
	assert(status == "pending" or status == "fixture" or status == "review" or status == "approved", "estado inválido")
	local function requireFile(relative: string)
		path(relative)
		if exists then assert(exists(relative), "arquivo ausente: " .. relative) end
	end
	if manifest.file then requireFile(manifest.file) end
	if manifest.license then
		assert(#manifest.license.origin > 0 and #manifest.license.reference > 0
			and type(manifest.license.commercial) == "boolean" and type(manifest.license.modify) == "boolean", "licença inválida")
	end
	if manifest.dimensions then
		local minimum = if manifest.kind == "horse" then 0.00001 else 0
		number(manifest.dimensions.x, minimum, 1e5, "largura")
		number(manifest.dimensions.y, minimum, 1e5, "profundidade")
		number(manifest.dimensions.z, minimum, 1e5, "altura")
	end
	if manifest.pivot then
		number(manifest.pivot.x, -1e5, 1e5, "pivô")
		number(manifest.pivot.y, -1e5, 1e5, "pivô")
		number(manifest.pivot.z, -1e5, 1e5, "pivô")
	end
	if manifest.scale then number(manifest.scale, 0.00001, 1e4, "escala") end
	if manifest.metersPerUnit then number(manifest.metersPerUnit, 0.00001, 1e4, "unidade") end
	if manifest.unit then assert(manifest.unit == "meter" or manifest.unit == "centimeter" or manifest.unit == "stud", "unidade inválida") end
	for _, axis in ipairs({manifest.forward or "+Y", manifest.up or "+Z"}) do assert(string.match(axis, "^[+-][XYZ]$"), "eixo inválido") end
	if manifest.forward and manifest.up then
		assert(string.sub(manifest.forward, 2) ~= string.sub(manifest.up, 2), "frente e topo paralelos")
	end
	if manifest.collision then
		assert(manifest.collision == "none" or manifest.collision == "proxy" or manifest.collision == "terrain",
			"política de colisão inválida")
	end
	if manifest.streaming then assert(manifest.streaming == "atomic" or manifest.streaming == "default", "streaming inválido") end
	local mesh = manifest.mesh
	if mesh then
		assert(number(mesh.vertices, 3, 1e8, "vértices") % 1 == 0 and number(mesh.triangles, 1, 1e8, "triângulos") % 1 == 0,
			"metragem da malha inválida")
		for _, texture in ipairs(mesh.textures) do
			requireFile(texture.path)
			assert(number(texture.width, 1, 16384, "textura") % 1 == 0 and number(texture.height, 1, 16384, "textura") % 1 == 0,
				"dimensão de textura inválida")
			id(texture.channel)
		end
	end
	local distance, triangles = -1, if mesh then mesh.triangles else math.huge
	for _, lod in ipairs(manifest.lods or {}) do
		requireFile(lod.file)
		assert(number(lod.distance, 0, 1e6, "distância") > distance
			and number(lod.triangles, 1, 1e8, "triângulos do LOD") % 1 == 0 and lod.triangles <= triangles, "LOD fora de ordem")
		distance, triangles = lod.distance, lod.triangles
	end
	for _, label in ipairs(manifest.interactions or {}) do id(label) end
	local clips: { [string]: boolean } = {}
	for _, clip in ipairs(manifest.animations or {}) do
		id(clip)
		assert(not clips[clip] and (manifest.kind ~= "horse" or Animation.clips[clip]), "clipe equino ausente ou duplicado")
		clips[clip] = true
	end
	if manifest.kind == "horse" and manifest.rigVersion then assert(manifest.rigVersion == Rig.version, "rig de outra versão") end

	if status ~= "pending" then
		assert(manifest.file and manifest.mesh and manifest.dimensions and manifest.pivot and manifest.forward and manifest.up
			and manifest.unit and manifest.metersPerUnit and manifest.scale and manifest.collision and manifest.streaming,
			"medições obrigatórias ausentes")
	end
	if status == "review" or status == "approved" then
		local license = assert(manifest.license, "licença ausente")
		assert(manifest.origin and #manifest.origin > 0 and license.commercial and license.modify,
			"falta permissão comercial e de modificação")
	end
	if status == "approved" then
		for _, gate in ipairs(if manifest.kind == "horse" then gates else worldGates) do
			local approval = manifest.quality and manifest.quality[gate]
			assert(approval and #approval.reviewer > 0 and #approval.reference > 0, "portão visual pendente: " .. gate)
		end
		if manifest.kind == "horse" then
			assert(manifest.rigVersion and #(manifest.animations or {}) > 0 and manifest.attachments, "vínculos equinos ausentes")
			local found: { [string]: boolean } = {}
			for semantic in pairs(Rig.attachments) do
				local marker = assert(manifest.attachments[semantic], "attachment equino ausente")
				assert(not found[marker], "attachment duplicado")
				found[marker] = true
			end
		end
	end
	return status == "approved"
end

local aurora: Manifest = {
	schemaVersion = 1, id = "aurora", version = 1, kind = "horse", status = "pending",
	breed = "mangalarga_marchador", sex = "mare", ageBand = "adult", gaitFocus = "MarchaPicada",
	rigVersion = Rig.version, collision = "proxy", streaming = "atomic",
}
local world: { [string]: Manifest } = {}
local interactions: { [string]: { string } } = {
	terrain = { "spawn", "boundary" }, haras = { "entry", "exit" }, stable = { "entry", "feed", "rest" },
	paddock = { "entry", "rest" }, pasture = { "graze", "water" }, fence = { "boundary" }, gate = { "open", "closed" },
	roundpen = { "entry", "work" }, track = { "start", "finish" }, arena = { "entry", "start", "finish" },
	vegetation = {}, rock = {}, road = { "junction" }, trail = { "junction", "waypoint" },
	lake = { "shore" }, river = { "bank", "crossing" },
}
for _, kind in ipairs(kinds) do
	if kind ~= "horse" and kind ~= "equipment" then
		local rows = table.freeze(interactions[kind])
		local manifest: Manifest = { schemaVersion = 1, id = kind .. "_template", version = 1, kind = kind, status = "pending",
			collision = if kind == "terrain" then "terrain" elseif kind == "vegetation" then "none" else "proxy",
			streaming = if kind == "gate" or kind == "stable" then "atomic" else "default", interactions = rows }
		world[kind] = table.freeze(manifest)
	end
end

return table.freeze({ validate = validate, aurora = table.freeze(aurora), world = table.freeze(world),
	gates = table.freeze(gates), kinds = table.freeze(kinds) })
