--!strict

local Session = require("../src/server/persistence/WorldSession")
local Schema = require("../src/server/persistence/WorldSchema")
local Memory = require("../src/server/persistence/MemoryStorage")
local Snapshots = require("../src/server/persistence/WorldSnapshots")
local Registry = require("../src/server/horses/HorseRegistry")
local Gateway = require("../src/server/runtime/RemoteGateway")
local Protocol = require("../src/shared/interface/TransportProtocol")

local passed = 0
local function check(name: string, work: () -> ())
	local ok, failure = pcall(work)
	assert(ok, name .. "\n" .. tostring(failure))
	passed += 1
	print("OK " .. name)
end

local function rejects(work: () -> ())
	assert(not pcall(work), "entrada inválida aceita")
end

local function board()
	return { clock = { now = 1_000, slept = 0 }, storage = Memory.new() }
end

local function fixture(t: typeof(board()), label: string, attempts: number?)
	local work: { [string]: number } = {}
	local grants, recovered, restored = 0, 0, 0
	local fail = { load = false, save = false, grant = false }
	local logs: { string } = {}
	local api = Session.new(t.storage, {
		restore = function(raw, _)
			assert(not fail.load)
			restored += 1
			if raw then work = table.clone(raw :: { [string]: number }) end
		end,
		snapshot = function()
			assert(not fail.save)
			return table.clone(work)
		end,
		grant = function(owner)
			assert(not fail.grant and not work[tostring(owner)])
			grants += 1
			work[tostring(owner)] = 20
		end,
		recover = function() recovered += 1 end,
	}, {
		key = "world", session = label, server = label, leaseSeconds = 20, autosaveSeconds = 6,
		attempts = attempts or 3, now = function() return t.clock.now end,
		jitter = function() return 0.4 end,
		sleep = function(seconds) t.clock.slept += seconds end,
		log = function(event, reason) table.insert(logs, event .. "_" .. reason) end,
	})
	local function apply(owner: number, token: string, expected: number, delta: number)
		return api.run(owner, token, "delta_" .. tostring(delta), expected, function()
			work[tostring(owner)] += delta
			return true, nil
		end)
	end
	return { api = api, apply = apply, work = function(owner: number) return work[tostring(owner)] end, fail = fail,
		grants = function() return grants end, recovered = function() return recovered end, restored = function() return restored end, logs = logs }
end

check("perfil novo passa por carregamento e concessão única, com reconexão da mesma sessão", function()
	local t = board()
	local s = fixture(t, "a")
	assert(s.api.phase() == "not_loaded" and s.api.playerPhase(1) == "not_loaded" and not s.api.enter(1))
	assert(s.api.start() and s.api.phase() == "ready" and s.api.enter(1) and s.api.available(1))
	assert(s.api.enter(1) and s.grants() == 1)
	assert(s.api.leave(1) and s.api.playerPhase(1) == "closed" and not s.api.available(1))
	assert(s.api.enter(1) and s.grants() == 1 and s.recovered() == 2)
end)

check("salvamento e reconexão em outro servidor preservam recursos, recibos e revisão", function()
	local t = board()
	local a = fixture(t, "a")
	assert(a.api.start() and a.api.enter(1) and a.apply(1, "buy", 1, -9).ok and a.api.shutdown())
	local saved = Schema.load(t.storage.peek("world"))
	assert(saved.lease == nil and saved.revision == 1 and saved.profiles["1"].revision == 1)
	local b = fixture(t, "b")
	assert(b.api.start() and b.api.enter(1) and b.work(1) == 11 and b.grants() == 0)
	assert(b.apply(1, "buy", 1, -9).ok and b.work(1) == 11 and b.api.revision(1) == 2)
end)

check("migração v0 é determinística e não inventa saldo ou dados de domínio", function()
	local t = board()
	t.storage.seed("world", { schemaVersion = 0, revision = 9,
		profiles = { ["1"] = { userId = 1, createdAt = 900 } }, systems = { ["1"] = 7 } })
	local s = fixture(t, "migrar")
	assert(s.api.start() and s.api.enter(1) and s.work(1) == 7 and s.grants() == 0)
	local migrated = Schema.load(t.storage.peek("world"))
	assert(migrated.schemaVersion == 1 and migrated.revision == 9 and migrated.profiles["1"].lastAccess == 900)
	assert(migrated.profiles["1"].preferences.scale == 1 and next(migrated.profiles["1"].processed) == nil)
end)

check("progresso offline depende só do relógio de servidor", function()
	local t = board()
	local s = fixture(t, "a")
	assert(s.api.start() and s.api.enter(1) and s.api.save())
	local record = Schema.load(t.storage.peek("world"))
	assert(record.profiles["1"].createdAt == 1000)
	t.clock.now = 1005
	assert(s.api.leave(1) and s.api.enter(1) and s.api.save())
	assert(Schema.load(t.storage.peek("world")).profiles["1"].lastAccess == 1005)
	t.clock.now = 1003
	rejects(function() s.api.available(1) end)
end)

check("falha de carregamento não cria perfil vazio nem apaga o registro", function()
	local t = board()
	t.storage.seed("world", { schemaVersion = 1, revision = 2, fence = 0, profiles = {}, systems = { previous = true } })
	t.storage.inject("before")
	t.storage.inject("throttle")
	t.storage.inject("before")
	local s = fixture(t, "a")
	assert(not s.api.start() and s.api.phase() == "failed" and not s.api.enter(1) and s.grants() == 0)
	assert(Schema.load(t.storage.peek("world")).revision == 2 and t.clock.slept > 0)
end)

check("throttling, orçamento e resposta ambígua são tratados com limite", function()
	local t = board()
	t.storage.inject("throttle")
	t.storage.inject("after")
	local s = fixture(t, "a")
	assert(s.api.start() and t.storage.calls() == 3 and Schema.load(t.storage.peek("world")).fence == 1)
	assert(s.api.enter(1))
	t.storage.enable(false)
	assert(not s.api.save() and not s.api.available(1) and t.storage.calls() == 3)
	t.storage.enable(true)
	t.storage.inject("after")
	assert(s.api.save() and s.api.available(1))
	assert(Schema.load(t.storage.peek("world")).revision == 1)
end)

check("callback reexecutado não duplica gravação nem concede de novo", function()
	local t = board()
	t.storage.inject("replay")
	local s = fixture(t, "a")
	assert(s.api.start() and s.api.enter(1))
	t.storage.inject("replay")
	assert(s.api.save())
	assert(s.grants() == 1 and s.restored() == 1 and Schema.load(t.storage.peek("world")).revision == 1)
end)

check("segundo servidor fica bloqueado até expirar e fencing protege o novo estado", function()
	local t = board()
	local a, b = fixture(t, "a"), fixture(t, "b")
	assert(a.api.start() and a.api.enter(1) and a.api.save())
	assert(not b.api.start() and b.api.phase() == "locked" and not b.api.enter(1))
	assert(a.apply(1, "old", 1, 40).ok)
	t.clock.now = 1021
	assert(b.api.start() and b.api.enter(1) and b.work(1) == 20)
	assert(b.apply(1, "new", 1, 5).ok and b.api.save())
	assert(not a.api.save() and a.api.phase() == "locked" and not a.api.start())
	assert(Schema.load(t.storage.peek("world")).fence == 2 and b.work(1) == 25)
end)

check("revisão alterada no armazenamento impede sobrescrita mesmo com token válido", function()
	local t = board()
	local a = fixture(t, "a")
	assert(a.api.start() and a.api.enter(1))
	local conflict = Schema.load(t.storage.peek("world"))
	conflict.revision = 12
	t.storage.seed("world", conflict)
	assert(not a.api.save() and a.api.phase() == "locked")
	assert(Schema.load(t.storage.peek("world")).revision == 12)
end)

check("autosave agrupa alterações, renova lease limpo e não grava em cada frame", function()
	local t = board()
	local s = fixture(t, "a")
	assert(s.api.start() and s.api.enter(1))
	assert(s.apply(1, "1", 1, -1).ok and s.apply(1, "2", 2, -2).ok and not s.api.tick() and t.storage.calls() == 1)
	t.clock.now = 1006
	assert(s.api.tick() and Schema.load(t.storage.peek("world")).revision == 1)
	t.clock.now = 1012
	assert(s.api.tick() and Schema.load(t.storage.peek("world")).revision == 1)
	assert(assert(Schema.load(t.storage.peek("world")).lease).expiresAt == 1032)
end)

check("fechamento resolve a operação ambígua anterior antes de liberar", function()
	local t = board()
	local a = fixture(t, "a", 1)
	assert(a.api.start() and a.api.enter(1))
	t.storage.inject("after")
	assert(not a.api.save() and not a.api.available(1))
	assert(a.api.shutdown())
	assert(a.api.shutdown())
	local record = Schema.load(t.storage.peek("world"))
	assert(record.lease == nil and record.revision == 1)
end)

check("falha final conserva última revisão e recupera por expiração", function()
	local t = board()
	local a = fixture(t, "a", 1)
	assert(a.api.start() and a.api.enter(1) and a.api.save())
	assert(a.apply(1, "loss", 1, 7).ok)
	t.storage.inject("before")
	assert(not a.api.shutdown())
	local b = fixture(t, "b")
	assert(not b.api.start())
	t.clock.now = 1021
	assert(b.api.start() and b.api.enter(1) and b.work(1) == 20)
end)

check("revisão local obsoleta, duplicata e colisão de recibo não alteram dados", function()
	local t = board()
	local a = fixture(t, "a")
	assert(a.api.start() and a.api.enter(1))
	assert(a.apply(1, "one", 1, 1).ok)
	assert(a.apply(1, "one", 1, 1).ok)
	assert(a.apply(1, "one", 1, 5).code == "id_conflict")
	assert(a.apply(1, "two", 1, 5).code == "stale")
	assert(a.work(1) == 21)
end)

check("mutação rejeitada e reentrada não produzem recibo nem alteram a revisão", function()
	local t = board()
	local a = fixture(t, "a")
	assert(a.api.start() and a.api.enter(1))
	local result = a.api.run(1, "outer", "decline", 1, function()
		assert(not a.apply(1, "inner", 1, 99).ok and not a.api.save())
		return false, "blocked"
	end)
	assert(not result.ok and a.api.revision(1) == 1 and a.work(1) == 20)
end)

check("saída durante operação fecha o jogador e preserva a mutação já em curso", function()
	local t = board()
	local a = fixture(t, "a")
	assert(a.api.start() and a.api.enter(1))
	local work = coroutine.create(function()
		return a.api.run(1, "outer", "work", 1, function()
			coroutine.yield()
			return true, nil
		end)
	end)
	assert(coroutine.resume(work) and coroutine.status(work) == "suspended")
	assert(not a.api.leave(1) and a.api.playerPhase(1) == "closed")
	local ok, result = coroutine.resume(work)
	assert(ok and result.ok and not a.api.available(1) and a.api.playerPhase(1) == "closed")
	assert(a.api.enter(1) and a.recovered() == 2 and a.grants() == 1)
	assert(a.api.revision(1) == 2 and a.api.shutdown())
end)

check("saída durante concessão guarda o perfil sem reabrir a sessão", function()
	local t = board()
	local grants = 0
	local api = Session.new(t.storage, {
		restore = function() end, snapshot = function() return {} end,
		grant = function() grants += 1; coroutine.yield() end, recover = function() end,
	}, {
		key = "world", session = "loading", server = "loading", leaseSeconds = 20, autosaveSeconds = 6,
		attempts = 1, now = function() return t.clock.now end, sleep = function() end,
		jitter = function() return 0 end, log = function() end,
	})
	assert(api.start())
	local load = coroutine.create(function() return api.enter(1) end)
	assert(coroutine.resume(load) and coroutine.status(load) == "suspended")
	assert(not api.leave(1) and api.playerPhase(1) == "closed")
	local ok, entered = coroutine.resume(load)
	assert(ok and not entered and not api.available(1))
	assert(api.enter(1) and grants == 1 and api.shutdown())
	assert(Schema.load(t.storage.peek("world")).profiles["1"].revision == 0)
end)

check("limite de recibos do piloto sobrevive ao restauro sem aplicar duplicatas", function()
	local t = board()
	local a = fixture(t, "a")
	assert(a.api.start() and a.api.enter(1))
	for index = 1, 512 do assert(a.apply(1, "r_" .. index, index, 1).ok) end
	assert(a.apply(1, "r_513", 513, 1).code == "receipt_capacity")
	assert(a.api.shutdown())
	local b = fixture(t, "b")
	assert(b.api.start() and b.api.enter(1) and b.work(1) == 532)
	assert(b.apply(1, "r_512", 512, 1).ok and b.work(1) == 532)
	assert(b.apply(1, "r_513", 513, 1).code == "receipt_capacity")
end)

check("falha do domínio isola mundo em memória e impede salvar mutação parcial", function()
	local t = board()
	local a = fixture(t, "a")
	assert(a.api.start() and a.api.enter(1) and a.api.save())
	local result = a.api.run(1, "unsafe", "unsafe", 1, function() error("transação parcial simulada") end)
	assert(not result.ok and a.api.phase() == "failed" and not a.api.save() and not a.api.shutdown())
	assert(Schema.load(t.storage.peek("world")).revision == 1)
end)

check("falha de concessão não concede de novo nem grava perfil parcial", function()
	local t = board()
	local a = fixture(t, "a")
	assert(a.api.start())
	a.fail.grant = true
	assert(not a.api.enter(1) and a.api.playerPhase(1) == "failed" and not a.api.save())
	assert(next(Schema.load(t.storage.peek("world")).profiles) == nil)
end)

check("versão incompatível, corrupção e erro de restauro não apagam dados", function()
	local t = board()
	t.storage.seed("world", { schemaVersion = 55, revision = 17 })
	local a = fixture(t, "a")
	assert(not a.api.start() and not a.api.enter(1))
	assert((t.storage.peek("world") :: { revision: number }).revision == 17)
	t.storage.seed("world", { schemaVersion = 1, revision = 9, fence = 0, profiles = {}, systems = { ["1"] = 18 } })
	local b = fixture(t, "b")
	b.fail.load = true
	assert(not b.api.start() and not b.api.save())
	assert(Schema.load(t.storage.peek("world")).revision == 9)
end)

check("esquema impede tamanho excessivo, NaN, profundidade, ciclos e arrays esparsos", function()
	rejects(function() Schema.serializable({ string.rep("a", 490_000) }) end)
	rejects(function() Schema.serializable({ 0 / 0 }) end)
	rejects(function() Schema.serializable({ [2] = true }) end)
	rejects(function() Schema.serializable({ math.huge }) end)
	local deep: unknown = {}
	for _ = 1, 28 do deep = { next = deep } end
	rejects(function() Schema.serializable(deep) end)
	local recursive: { next: unknown } = { next = true }
	recursive.next = recursive
	rejects(function() Schema.serializable(recursive) end)
end)

check("captura inválida do agregado nunca é escrita", function()
	local t = board()
	local a = fixture(t, "a")
	assert(a.api.start() and a.api.enter(1))
	a.fail.save = true
	assert(not a.api.save() and a.api.phase() == "failed")
	assert(Schema.load(t.storage.peek("world")).revision == 0)
end)

check("restore do registro de cavalos é atômico contra ID duplicado", function()
	local serial = 0
	local function new()
		return Registry.new({ now = function() return 100 end, hasBreed = function() return true end,
			generateId = function() serial += 1; return "horse_" .. serial end })
	end
	local src, restored = new(), new()
	local horse = src.create(1, { name = "Lua", breedId = "a", sex = "mare", bornAt = 10, coatId = "castanho",
		markings = {}, heightCm = 140, weightKg = 430, temperamentId = "calmo",
		attributes = { speed = 29, agility = 35, endurance = 41 } })
	rejects(function() restored.restore({ schemaVersion = 1, horses = { horse, horse } }) end)
	assert(#restored.list(1) == 0)
	restored.restore(src.snapshot())
	assert(restored.find(horse.id) ~= nil and #restored.list(1) == 1)
end)

check("agregado restaura registro, estoque, cuidados, reprodução, treino, transações e projeções na ordem", function()
	local timeline: { string } = {}
	local function write(label: string): unknown return { label = label } end
	local function load(raw: unknown)
		local data = raw :: { label: string }
		table.insert(timeline, data.label)
	end
	local docs = Snapshots.new({
		registry = function() return write("registry") end, loadRegistry = load,
		horses = function() return { { id = "lua", owner = 1 } } end,
		inventory = function() return write("inventory") end, loadInventory = function(_, raw) load(raw) end,
		breeding = function() return write("breeding") end, loadBreeding = function(_, raw) load(raw) end,
		care = function() return write("care") end, loadCare = function(_, _, raw) load(raw) end,
		training = function() return write("training") end, loadTraining = function(_, _, raw) load(raw) end,
		economy = function() return write("economy") end, loadEconomy = load,
		capture = function() return write("capture") end, loadCapture = load,
		property = function() return write("property") end, loadProperty = function(_, raw) load(raw) end,
		competitions = function() return write("competitions") end, loadCompetitions = load,
	})
	local profiles = { ["1"] = Schema.profile(1, 0) }
	local payload = docs.snapshot(profiles)
	docs.restore(payload, profiles)
	assert(table.concat(timeline, ",") == "registry,inventory,care,breeding,training,economy,capture,property,competitions")
	rejects(function() docs.restore(payload, {}) end)
end)

local function wire(method: string, data: unknown): unknown return { protocol = 1, id = "correlation", method = method, payload = data } end
local function sale(kind: string?, id: string?, target: string?, revision: number?)
	return { kind = kind or "buy_item", requestId = id or "req1", target = target or "feno", version = revision or 1 }
end
local function gateway()
	local t = board()
	local f = fixture(t, "a")
	assert(f.api.start() and f.api.enter(1) and f.api.enter(2))
	local calls = { read = 0, apply = 0 }
	local gate = Gateway.new({
		unpack = Protocol.unpack, available = f.api.available,
		now = function() return t.clock.now end, log = function() end, run = f.api.run,
		read = function(owner, q)
			calls.read += 1
			if q.subject and q.subject ~= tostring(owner) then return nil, "unavailable" end
			return { player = owner, money = f.work(owner) }, nil
		end,
		apply = function(owner, action)
			calls.apply += 1
			if action.target ~= ("cavalo_" .. owner) then return false, "not_owner" end
			return true, nil
		end,
	})
	return t, f, gate, calls
end

check("remotes rejeitam identidade declarada e só projetam a conta autenticada", function()
	local _, _, gate, calls = gateway()
	assert(gate.handle(1, wire("read", { route = "horses", owner = 2 })) == nil)
	local denied = assert(gate.handle(1, wire("read", { route = "horse", subject = "2" })))
	assert(not denied.ok and denied.code == "unavailable")
	local one = assert(gate.handle(1, wire("read", { route = "horse", subject = "1" })))
	local two = assert(gate.handle(2, wire("read", { route = "horse", subject = "2" })))
	assert((one.payload :: { player: number }).player == 1 and (two.payload :: { player: number }).player == 2 and calls.read == 3)
end)

check("remotes negam campos de preço, saldo, propriedade, pontuação e quantidade", function()
	local _, f, gate, calls = gateway()
	for _, name in ipairs({ "price", "quantity", "userId", "balance", "health", "owner", "score" }) do
		local payload: { [string]: unknown } = sale() :: { [string]: unknown }
		payload[name] = 100
		assert(gate.handle(1, wire("act", payload)) == nil)
	end
	assert(calls.apply == 0 and f.work(1) == 20)
end)

check("conjunto de defesa remota valida tamanho, estrutura, NaN, versão e método", function()
	local _, _, gate, calls = gateway()
	assert(gate.handle(1, wire("read", { route = "horses", subject = string.rep("a", 500) })) == nil)
	assert(gate.handle(1, wire("read", { route = "horses", search = { a = true } })) == nil)
	assert(gate.handle(1, wire("read", { route = "horses", page = 0 / 0 })) == nil)
	assert(gate.handle(1, wire("act", sale(nil, nil, nil, math.huge))) == nil)
	assert(gate.handle(1, wire("host", {})) == nil)
	assert(gate.handle(1, { protocol = 2, id = "a", method = "read", payload = {} }) == nil)
	assert(gate.handle(1, wire("act", {kind = "buy_item", requestId = "x", target = "coat"})) == nil)
	assert(calls.read == 0 and calls.apply == 0)
end)

check("controle de frequência é isolado e a saída limpa contadores", function()
	local t, _, gate, calls = gateway()
	for _ = 1, 30 do gate.handle(1, wire("read", { route = "horses" })) end
	assert(calls.read == 12)
	assert(assert(gate.handle(2, wire("read", { route = "horses" }))).ok)
	t.clock.now += 2
	assert(assert(gate.handle(1, wire("read", { route = "horses" }))).ok)
	gate.forget(1)
	assert(assert(gate.handle(1, wire("read", { route = "horses" }))).ok)
	assert(calls.read == 15)
end)

check("posse, revisionamento e idempotência chegam ao gateway sem permitir comércio bilateral", function()
	local t, f, gate, calls = gateway()
	for _, operation in ipairs({ "buy_horse", "accept_offer", "cancel_listing", "enter_event", "approach" }) do
		assert(assert(gate.handle(1, wire("act", sale(operation)))).code == "unavailable")
	end
	local denied = assert(gate.handle(1, wire("act", sale("feed", "f", "cavalo_2"))))
	assert((denied.payload :: { code: string }).code == "not_owner")
	local accepted = assert(gate.handle(1, wire("act", sale("feed", "ok", "cavalo_1"))))
	assert((accepted.payload :: { ok: boolean }).ok)
	gate.handle(1, wire("act", sale("feed", "ok", "cavalo_1")))
	local stale = assert(gate.handle(1, wire("act", sale("feed", "other", "cavalo_1"))))
	assert((stale.payload :: { code: string }).code == "stale")
	assert(calls.apply == 2 and f.api.revision(1) == 2)
	t.clock.now += 2
end)

check("cota financeira é independente da cota de interação", function()
	local _, _, gate, calls = gateway()
	for i = 1, 4 do
		local result = assert(gate.handle(1, wire("act", sale("buy_item", "purchase_" .. i, "cavalo_1", i))))
		if i == 4 then assert(result.code == "rate_limited") end
	end
	assert(calls.apply == 3)
	assert(assert(gate.handle(1, wire("read", { route = "market" }))).ok)
end)

check("expiração durante uma ação impede confirmação e bloqueia novas gravações", function()
	local t = board()
	local a = fixture(t, "a")
	assert(a.api.start() and a.api.enter(1) and a.api.save())
	local action = a.api.run(1, "overdue", "overdue", 1, function()
		t.clock.now += 21
		return true, nil
	end)
	assert(not action.ok and a.api.phase() == "locked" and not a.api.save())
	assert(Schema.load(t.storage.peek("world")).revision == 1)
end)

check("estado indisponível do perfil é sinalizado sem consultar projeções", function()
	local gate = Gateway.new({
		unpack = Protocol.unpack,
		available = function() return false end,
		unavailable = function() return "profile_locked" end,
		read = function() error("consulta prematura") end,
		run = function() error("mutação prematura") end,
		apply = function() error("mutação prematura") end,
		now = function() return 0 end,
		log = function() end,
	})
	local rejected = assert(gate.handle(1, wire("read", { route = "horses" })))
	assert(not rejected.ok and rejected.code == "profile_locked")
end)

check("Haras, Território e Mapa aguardam admissão em memória antes da projeção", function()
	local t = board()
	local s = fixture(t, "hotfix")
	local gate = Gateway.new({
		unpack = Protocol.unpack, available = s.api.available,
		unavailable = function() return "profile_loading" end,
		now = function() return t.clock.now end, log = function() end, run = s.api.run,
		read = function(owner, query)
			return { route = query.route, balance = s.work(owner) }, nil
		end,
		apply = function() error("consulta não deve mutar o perfil") end,
	})
	for _, route in ipairs({"property", "territory", "worldmap"}) do
		local result = assert(gate.handle(1, wire("read", { route = route })))
		assert(not result.ok and result.code == "profile_loading")
	end
	assert(t.storage.calls() == 0)
	assert(s.api.start() and s.api.enter(1))
	for _, route in ipairs({"property", "territory", "worldmap"}) do
		local result = assert(gate.handle(1, wire("read", { route = route })))
		local payload = result.payload :: { route: string, balance: number }
		assert(result.ok and payload.route == route and payload.balance == 20)
	end
	assert(s.grants() == 1)
end)

print(passed .. " testes de persistência e segurança aprovados")
