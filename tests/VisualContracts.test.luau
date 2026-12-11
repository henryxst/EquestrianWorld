--!strict

local Asset = require("../src/shared/visual/AssetContract")
local Rig = require("../src/shared/visual/RigContract")
local Animation = require("../src/shared/visual/AnimationCatalog")
local Footfall = require("../src/shared/visual/Footfall")
local Gait = require("../src/shared/visual/GaitState")
local Presentation = require("../src/shared/visual/Presentation")
local Mount = require("../src/server/mount/MountState")
local Fixture = require("./CompetitionFixture")
local Remote = require("../src/server/runtime/RemoteGateway")

local passed = 0
local function check(name: string, work: () -> ())
	local ok, problem = pcall(work)
	assert(ok, name .. "\n" .. tostring(problem))
	passed += 1
	print("OK " .. name)
end

local function reject(pattern: string, work: () -> ())
	local ok, problem = pcall(work)
	assert(not ok and string.find(tostring(problem), pattern, 1, true), tostring(problem))
end

local function near(actual: number, expected: number)
	assert(math.abs(actual - expected) < 0.00001, tostring(actual) .. " != " .. tostring(expected))
end

local function manifest(status: "fixture" | "review" | "approved"): Asset.Manifest
	local approvals: { [string]: { read reviewer: string, read reference: string } } = {}
	for _, gate in ipairs(Asset.gates) do approvals[gate] = { reviewer = "fixture", reference = "test_only" } end
	local attachments = {}
	for name in pairs(Rig.attachments) do attachments[name] = "ATT__" .. name end
	return {
		schemaVersion = 1, id = "test_asset", version = 1, kind = "horse", status = status,
		file = "test/model.fbx", origin = "fixture", breed = "mangalarga_marchador", sex = "mare", ageBand = "adult",
		license = { origin = "fixture", reference = "fixture-only", modify = true, commercial = true },
		dimensions = { x = 1, y = 2, z = 1 }, scale = 1, pivot = { x = 0, y = 0, z = 0 },
		unit = "meter", metersPerUnit = 1, forward = "+Y", up = "+Z", collision = "proxy", streaming = "atomic",
		mesh = { vertices = 90, triangles = 60, materials = {"fixture"}, textures = {} },
		rigVersion = Rig.version, animations = {"Idle"}, attachments = attachments, quality = approvals,
	}
end

check("Aurora pendente preserva raça e objetivo sem dimensões ou arquivos fictícios", function()
	local a = Asset.aurora
	assert(a.sex == "mare" and a.breed == "mangalarga_marchador" and a.gaitFocus == "MarchaPicada")
	assert(not a.dimensions and not a.file and not a.mesh)
	assert(not Asset.validate(a))
end)

check("modelos de mundo têm tipo, política de colisão e semântica de interação", function()
	local count = 0
	for kind, item in pairs(Asset.world) do
		assert(item.kind == kind and item.status == "pending" and not Asset.validate(item))
		count += 1
	end
	assert(count == 16 and Asset.world.terrain.collision == "terrain" and Asset.world.vegetation.collision == "none")
	assert(table.find(assert(Asset.world.stable.interactions), "feed"))
end)

check("fixture não aprova asset e arquivo ausente bloqueia revisão", function()
	assert(not Asset.validate(manifest("fixture"), function(name) return name == "test/model.fbx" end))
	reject("arquivo ausente", function() Asset.validate(manifest("review"), function() return false end) end)
end)

check("validação impede caminhos fora do pacote, escala NaN e eixos paralelos", function()
	local m = table.clone(manifest("review")) :: { [string]: unknown }
	m.file = "test/../outside.fbx"
	reject("caminho fora", function() Asset.validate(m :: Asset.Manifest) end)
	m.file, m.scale = "test/model.fbx", 0 / 0
	reject("escala", function() Asset.validate(m :: Asset.Manifest) end)
	m.scale, m.forward = 1, "-Z"
	reject("paralelos", function() Asset.validate(m :: Asset.Manifest) end)
end)

check("licença, ordem de LOD e evidência independente são obrigatórias", function()
	local m = table.clone(manifest("approved")) :: { [string]: unknown }
	m.license = nil
	reject("licença ausente", function() Asset.validate(m :: Asset.Manifest) end)
	m.license = manifest("review").license
	m.lods = {{file = "lod1.fbx", distance = 10, triangles = 50}, {file = "lod2.fbx", distance = 10, triangles = 20}}
	reject("LOD", function() Asset.validate(m :: Asset.Manifest) end)
	m.lods = nil
	local approval = table.clone(assert(manifest("review").quality))
	approval.skin = nil
	m.quality = approval
	reject("skin", function() Asset.validate(m :: Asset.Manifest) end)
end)

check("aprovação explicitamente sintética prova validação dos vínculos sem aprovar a Aurora", function()
	assert(Asset.validate(manifest("approved")))
	local m = table.clone(manifest("approved")) :: { [string]: unknown }
	m.attachments = {}
	reject("attachment equino", function() Asset.validate(m :: Asset.Manifest) end)
end)

local function skeleton()
	local bones: { Rig.Bone } = {}
	local names: { [string]: string } = {}
	for _, name in ipairs(Rig.semantics) do names[name] = "DEF_" .. name end
	for _, name in ipairs(Rig.semantics) do
		local parent = Rig.parents[name]
		local bone: Rig.Bone = { name = names[name], parent = if parent then names[parent] else nil,
			role = if name == "root" then "root" else "deform" }
		table.insert(bones, bone)
	end
	return bones, names
end

check("rig mapeia nomes de origem, quatro ramos e attachments sem renomear fonte", function()
	local bones, names = skeleton()
	assert(#bones == 46 and Rig.validate(Rig.version, bones, names).front_carpus_L == "DEF_front_carpus_L")
	assert(bones[1].name == "DEF_root")
	local markers: { [string]: { read name: string, read parentBone: string } } = {}
	for label, parent in pairs(Rig.attachments) do markers[label] = { name = "ATT__" .. label, parentBone = names[parent] } end
	assert(Rig.attachmentMap(Rig.version, markers, names).saddle == "ATT__saddle")
	markers.saddle = { name = "ATT__saddle", parentBone = names.head }
	reject("osso errado", function() Rig.attachmentMap(Rig.version, markers, names) end)
end)

check("rig rejeita versão, duplicação semântica, ciclo e rama trocada", function()
	local bones, names = skeleton()
	reject("versão", function() Rig.validate("other", bones, names) end)
	names.front_hoof_L = names.front_hoof_R
	reject("dois papéis", function() Rig.validate(Rig.version, bones, names) end)
	bones, names = skeleton()
	bones[2] = { name = names.pelvis, parent = names.tail_base, role = "deform" }
	reject("cíclica", function() Rig.validate(Rig.version, bones, names) end)
	bones, names = skeleton()
	for index, bone in ipairs(bones) do
		if bone.name == names.front_carpus_L then bones[index] = { name = bone.name, parent = names.front_radius_R, role = "deform" } end
	end
	reject("ramo incompatível", function() Rig.validate(Rig.version, bones, names) end)
end)

check("rig aproveita cadeia funcional sem ossos opcionais e preserva os pontos essenciais", function()
	local bones, names = skeleton()
	local jaw, pastern = names.jaw, names.front_pastern_L
	local reduced: { Rig.Bone } = {}
	for _, bone in ipairs(bones) do
		if bone.name ~= jaw and bone.name ~= pastern then
			local entry: Rig.Bone = {
				name = bone.name, parent = if bone.parent == pastern then names.front_fetlock_L else bone.parent, role = bone.role,
			}
			table.insert(reduced, entry)
		end
	end
	names.jaw, names.front_pastern_L = nil, nil
	assert(Rig.validate(Rig.version, reduced, names).front_hoof_L == names.front_hoof_L)
	names.front_hoof_L = nil
	reject("semântico ausente", function() Rig.validate(Rig.version, reduced, names) end)
end)

check("manifesto de cavalo exige medidas físicas positivas e clipes conhecidos", function()
	local m = table.clone(manifest("approved")) :: { [string]: unknown }
	m.animations = {"ClipAusente"}
	reject("clipe equino", function() Asset.validate(m :: Asset.Manifest) end)
	m.animations, m.dimensions = {"Idle"}, {x = 0, y = 1, z = 1}
	reject("largura", function() Asset.validate(m :: Asset.Manifest) end)
end)

check("controle do rig não substitui deformador", function()
	local bones, names = skeleton()
	local control: Rig.Bone = { name = "IK_left", parent = names.front_pastern_L, role = "control" }
	table.insert(bones, control)
	assert(Rig.validate(Rig.version, bones, names).front_hoof_L ~= "IK_left")
	names.front_hoof_L = "IK_left"
	reject("controle", function() Rig.validate(Rig.version, bones, names) end)
end)

local function cycle(shift: number?, diagonal: boolean?, synchronized: boolean?): Footfall.Cycle
	local bounds: { [Footfall.Hoof]: number } =
		{ LF = 0, RF = 50, LH = if diagonal then 35 else 15, RH = if diagonal then 85 else 65 }
	if synchronized then bounds.LH = 0 end
	local events: { Footfall.Event } = {}
	for _, foot in ipairs(Footfall.feet) do
		local phase = bounds[foot]
		local land: Footfall.Event = { frame = (phase + (shift or 0)) % 100, hoof = foot, kind = "contact" }
		local lift: Footfall.Event = { frame = (phase + (shift or 0) + 66) % 100, hoof = foot, kind = "lift" }
		table.insert(events, land)
		table.insert(events, lift)
	end
	table.sort(events, function(a: Footfall.Event, b: Footfall.Event) return a.frame < b.frame end)
	return {
		first = 0, stop = 100, fps = 100, source = "synthetic_test_only", events = events,
		trunk = {{ frame = 1, height = 2, pitchDegrees = -4 }, { frame = 12, height = 2.04, pitchDegrees = 2 }},
	}
end

check("planilha independente integra apoios, cadência, suspensão e oscilação do tronco", function()
	local stats = Footfall.analyze(cycle())
	assert(stats.fourDistinct and #stats.landings == 4 and #stats.gapsSeconds == 4)
	near(stats.cyclesPerMinute, 60)
	near(stats.contactsPerMinute, 240)
	near(stats.landings[1].supportSeconds, 0.66)
	near(stats.landings[1].swingSeconds, 0.34)
	near(stats.bodySuspensionSeconds, 0)
	near(assert(stats.trunkHeightRange), 0.04)
	near(assert(stats.trunkPitchRange), 6)
	local total = 0
	for _, value in pairs(stats.support) do total += value end
	near(total, 1)
end)

check("predomínio lateral e diagonal pode ser comparado em ciclos sintéticos separados", function()
	local lateral, diagonal = Footfall.analyze(cycle(nil, false)), Footfall.analyze(cycle(nil, true))
	assert(lateral.pairs.lateral > lateral.pairs.diagonal and diagonal.pairs.diagonal > diagonal.pairs.lateral)
	local diff = Footfall.compare(cycle(22), cycle())
	for _, row in pairs(diff.perHoof) do near(row.phase, 0); near(row.support, 0) end
	near(diff.cadenceDelta, 0)
	assert(math.abs(Footfall.compare(cycle(nil, true), cycle()).perHoof.LH.phase) > 0.1)
end)

check("eventos truncados, fora de ordem e balanço dentro do apoio são rejeitados", function()
	local view = cycle()
	local events = table.clone(view.events)
	table.remove(events)
	local changed = table.clone(view) :: { [string]: unknown }
	changed.events = events
	reject("um contato", function() Footfall.analyze(changed :: Footfall.Cycle) end)
	events = table.clone(view.events)
	events[1], events[2] = events[2], events[1]
	changed.events = events
	reject("evento temporal", function() Footfall.analyze(changed :: Footfall.Cycle) end)
	changed.events = view.events
	changed.swing = {{ frame = 12, hoof = "LF", kind = "advance" }}
	reject("durante apoio", function() Footfall.analyze(changed :: Footfall.Cycle) end)
	changed.swing = {{ frame = 71, hoof = "LF", kind = "flexion", angleDegrees = 55 }}
	assert(Footfall.analyze(changed :: Footfall.Cycle).fourDistinct)
end)

check("catálogo tem vinte clipes pendentes, todos sem duração ou IDs inventados", function()
	assert(#Animation.names == 20)
	for _, name in ipairs(Animation.names) do
		local value = Animation.clips[name]
		assert(value.rigVersion == Rig.version and value.status == "pending" and not value.robloxId and not value.duration)
		assert(Animation.validate(value) == nil)
	end
end)

check("clipes de marcha exigem contatos distintos e duração consistente", function()
	local c = table.clone(Animation.clips.MarchaPicada) :: { [string]: unknown }
	c.duration, c.contacts = 1, cycle(nil, nil, true)
	reject("quatro contatos", function() Animation.validate(c :: Animation.Clip) end)
	c.duration, c.contacts = 3, cycle()
	reject("fora da duração", function() Animation.validate(c :: Animation.Clip) end)
	c.duration, c.contacts, c.referenceSpeed, c.status = 1, cycle(), 4, "approved"
	assert(Animation.validate(c :: Animation.Clip) == nil)
end)

check("clipe rejeita ID inválido, rig diferente e marcador obrigatório ausente", function()
	local c = table.clone(Animation.clips.Mount) :: { [string]: unknown }
	c.duration, c.status = 1, "approved"
	reject("marcador de montaria", function() Animation.validate(c :: Animation.Clip) end)
	c.markers = {{ time = 0.7, name = "rider_seated" }}
	c.robloxId = "rbxassetid://testing"
	reject("ID de animação", function() Animation.validate(c :: Animation.Clip) end)
	c.robloxId = nil
	c.rigVersion = "rig_other"
	reject("outro rig", function() Animation.validate(c :: Animation.Clip) end)
end)

local STATES: { Gait.State } = {"Idle", "Walk", "Trot", "MarchaPicada", "MarchaBatida", "Canter", "Gallop",
	"Backward", "Jump", "Stop", "Mount", "Dismount", "FearReaction"}
local function gait()
	local config: { [Gait.State]: Gait.Rule } = {}
	for _, state in ipairs(STATES) do
		local stationary = table.find({"Idle", "Stop", "Mount", "Dismount", "FearReaction"}, state)
		config[state] = { minimum = 0, maximum = if stationary then 0 else 8, reference = if stationary then nil else 4,
			acceleration = 4, braking = 5, blend = 0.15 }
	end
	return Gait.new(config, 19)
end

local function conditions(): Gait.Conditions
	return { grounded = true, mounted = false, canWork = true, saddled = true, allowsPicada = true,
		allowsBatida = true, slopeDegrees = 0 }
end

check("transições respeitam cadeia, fase carregada, aceleração e parada", function()
	local g, c = gait(), conditions()
	assert(not g.transition("Gallop", c, 0, 0))
	assert(g.transition("Walk", c, 0, 0))
	near(g.step(0.25, 8, 0).speed, 1)
	assert(g.transition("MarchaPicada", c, 3, 0.6) == true)
	local result = g.step(0.25, 8, 3)
	near(result.carriedPhase, 0.6)
	near(result.speed, 4)
	assert(result.motionOwner == "server" and result.rate == 0.75)
	assert(not g.transition("MarchaBatida", c, 3, 0))
	assert(g.transition("Stop", c, 2, 0))
	assert(not g.transition("Idle", c, 2, 0))
	near(g.step(0.25, 8, 2).speed, 0.75)
	assert(g.transition("Idle", c, 0.03, 0))
end)

check("solo, inclinação, aptidão, velocidade e aptidão racial são validados", function()
	local g, c = gait(), table.clone(conditions()) :: { [string]: unknown }
	c.grounded = false
	local ok, why = g.transition("Walk", c :: Gait.Conditions, 0, 0)
	assert(not ok and why == "ground")
	c.grounded, c.slopeDegrees = true, 30
	ok, why = g.transition("Walk", c :: Gait.Conditions, 0, 0)
	assert(not ok and why == "condition")
	c.slopeDegrees, c.allowsPicada = 0, false
	assert(g.transition("Walk", c :: Gait.Conditions, 0, 0))
	ok, why = g.transition("MarchaPicada", c :: Gait.Conditions, 0, 0)
	assert(not ok and why == "gait")
	reject("cinemático", function() g.step(0.1, math.huge, 0) end)
end)

local function mount()
	local sample = {
		exists = true, allowed = true, mature = true, canWork = true, hasSaddle = true,
		alive = true, visualReady = true, health = 100, energy = 90, trust = 65, distance = 3 :: number?,
	}
	local scene = { stamp = 1, attached = false, safe = false, detached = false, cleanup = true, cleared = 0,
		inspectHook = nil :: (() -> ())? }
	local service = Mount.new({
		now = function() return scene.stamp end,
		inspect = function()
			if scene.inspectHook then scene.inspectHook() end
			return sample
		end,
		attached = function() return scene.attached end, safeExit = function() return scene.safe end,
		detached = function() return scene.detached end,
		cleanup = function()
			scene.cleared += 1
			return scene.cleanup
		end,
	})
	return service, sample, scene
end

check("montaria exige modelo, posse, maturidade, saúde, confiança, equipamento e proximidade", function()
	local api, sample = mount()
	assert(api.requestMount(1, "horse") ~= nil)
	api.invalidateRider(1, "disconnected")
	local fields = { {"exists", "horse_missing"}, {"allowed", "permission"}, {"visualReady", "asset_unavailable"},
		{"alive", "rider_unavailable"}, {"mature", "maturity"}, {"canWork", "condition"}, {"hasSaddle", "equipment"} }
	for _, pair in ipairs(fields) do
		local data = sample :: { [string]: unknown }
		data[pair[1]] = false
		local entry, why = api.requestMount(1, "horse")
		assert(entry == nil and why == pair[2])
		data[pair[1]] = true
	end
	sample.distance = nil
	local _, why = api.requestMount(1, "horse")
	assert(why == "proximity")
	sample.distance, sample.trust = 3, 12
	local _, rejected = api.requestMount(1, "horse")
	assert(rejected == "trust")
	sample.trust, sample.health = 80, 4
	local _, injured = api.requestMount(1, "horse")
	assert(injured == "condition")
end)

check("reserva por cavalo e por cavaleiro impede dupla ocupação e atestado é obrigatório", function()
	local api, _, scene = mount()
	local token = assert(api.requestMount(1, "horse")).token
	assert(not api.requestMount(2, "horse") and not api.requestMount(1, "other"))
	assert(not api.confirmMount(1, token + 1) and not api.confirmMount(1, token))
	scene.attached = true
	assert(api.confirmMount(1, token))
	assert(assert(api.occupant("horse")).phase == "mounted")
end)

check("desmontagem aguarda local seguro e confirmação de desvinculação", function()
	local api, _, scene = mount()
	local token = assert(api.requestMount(1, "horse")).token
	scene.attached = true
	assert(api.confirmMount(1, token) and not api.requestDismount(1, token))
	scene.safe = true
	assert(api.requestDismount(1, token) and not api.confirmDismount(1, token))
	scene.detached, scene.safe = true, false
	assert(not api.confirmDismount(1, token))
	scene.safe = true
	assert(api.confirmDismount(1, token) and not api.occupant("horse"))
end)

check("morte, respawn, desconexão e remoção invalidam tokens antigos", function()
	local api, _, scene = mount()
	scene.attached = true
	local old = assert(api.requestMount(1, "horse")).token
	assert(api.confirmMount(1, old) and api.invalidateRider(1, "death"))
	local current = assert(api.requestMount(1, "horse")).token
	assert(current > old and not api.confirmMount(1, old))
	assert(api.invalidateRider(1, "respawn") and api.invalidateHorse("horse", "horse_removed"))
	assert(api.requestMount(2, "horse") and api.invalidateRider(2, "disconnected"))
end)

check("timeout e revalidação impedem reutilizar reserva com saúde alterada", function()
	local api, a, scene = mount()
	scene.attached = true
	local stale = assert(api.requestMount(1, "horse")).token
	scene.stamp += 9
	assert(not api.confirmMount(1, stale) and not api.rider(1))
	local current = assert(api.requestMount(1, "horse")).token
	a.energy = 5
	assert(not api.confirmMount(1, current) and not api.occupant("horse"))
	a.energy = 70
	local mounted = assert(api.requestMount(1, "horse")).token
	assert(api.confirmMount(1, mounted))
	a.hasSaddle = false
	assert(api.tick() == 1 and not api.occupant("horse"))
end)

check("falha de limpeza entra em recuperação sem liberar vaga ocupada", function()
	local api, _, scene = mount()
	assert(api.requestMount(1, "horse"))
	scene.cleanup = false
	assert(not api.invalidateHorse("horse", "horse_removed"))
	assert(assert(api.occupant("horse")).phase == "recovery" and not api.requestMount(2, "horse"))
	scene.cleanup = true
	assert(api.tick() == 1 and not api.occupant("horse"))
end)

check("montaria protege contra reentrada dos adaptadores e relógio regressivo", function()
	local api, _, scene = mount()
	scene.inspectHook = function()
		reject("transição de montaria em curso", function() api.requestMount(2, "horse") end)
	end
	assert(api.requestMount(1, "horse"))
	scene.stamp = 0
	reject("falha na transição", function() api.tick() end)
	scene.stamp = 2
	assert(api.invalidateRider(1, "shutdown"))
end)

local function projected(coat: string, stage: Presentation.Stage, kind: Presentation.Kind, manifestValue: Asset.Manifest?)
	local gear: Presentation.Loadout = {
		saddle = { id = "equip_one", itemId = "sela_trilha" },
		accessory = { id = "equip_one", itemId = "sela_trilha" },
	}
	return Presentation.project({
		horseId = "aurora_registry", breed = "mangalarga_marchador", sex = "mare", stage = stage,
		coat = coat, markings = {"estrela"}, health = 87, trust = 64, fear = if kind == "wild" then 38 else nil,
		kind = kind, equipment = gear, asset = manifestValue,
	})
end

check("aparência usa pelagens suportadas, marcações e slots sem duplicar instâncias", function()
	for _, coat in ipairs({"alazao", "preto", "castanho"}) do
		local view = projected(coat, "adult", "pasture", Asset.aurora)
		assert(assert(view.appearance).coat == coat and assert(view.appearance).markings[1] == "estrela")
		assert(#view.equipment == 1 and view.equipment[1].attachment == "saddle" and #view.equipment[1].supportPoints == 3)
	end
	assert(not projected("pelagem_nao_catalogada", "adult", "domesticated", nil).appearance)
	local wild = projected("alazao", "adult", "wild", nil)
	assert(#wild.equipment == 0 and wild.fear == 38 and wild.suggestedClips[2] == "FearReaction")
end)

check("cinco fases têm proporções próprias e ativo adulto não serve ao potro", function()
	local unique = {}
	local stages: { Presentation.Stage } = {"newborn", "foal", "young", "adult", "senior"}
	for _, stage in ipairs(stages) do
		local view = projected("castanho", stage, "stable", manifest("approved"))
		assert(not unique[view.shape])
		unique[view.shape] = true
		assert(view.modelStatus == (if stage == "adult" then "ready" else "unavailable"))
	end
	assert(projected("castanho", "adult", "training", Asset.aurora).assetId == nil)
end)

check("integra perfil, genética, crescimento, equipamento, prova e gateway sem entregar montaria física", function()
	local t = Fixture.new()
	local f = t.f
	local owner, id = f.seller, f.mare
	local horse = assert(f.registry.get(owner, id))
	local genetic = assert(f.breeding.getGenetics(owner, id))
	assert(genetic.genome and f.breeding.growth(owner, id).stage == "adult")
	local load: Presentation.Loadout = {}
	for slot, entry in pairs(f.inventory.getHorseEquipment(owner, id)) do
		if entry then load[slot] = { id = entry.id, itemId = entry.itemId } end
	end
	local event = t.api.create(t.admin, t.draft("vis_competition"))
	t.participants(event.id)
	assert(not t.api.hasActiveEntrant(owner, id))
	f.clock.at = event.starts
	t.api.begin(t.admin, event.id)
	assert(t.api.hasActiveEntrant(owner, id) and not t.api.hasActiveEntrant(f.buyer, id))
	local view = Presentation.project({
		horseId = horse.id, breed = horse.profile.breedId, sex = horse.profile.sex, stage = "adult",
		coat = horse.profile.coatId, markings = horse.profile.markings, health = horse.state.health, trust = horse.state.trust,
		kind = "competition", equipment = load, asset = Asset.aurora,
	})
	assert(view.horseId == id and #view.equipment == 1 and view.modelStatus == "unavailable")
	f.clock.at = event.ends
	assert(not t.api.hasActiveEntrant(owner, id))
	assert(not Remote.supports("mount") and not Remote.supports("move_horse") and not Remote.supports("dismount"))
end)

print(passed .. " testes de contratos 3D e montaria aprovados")
