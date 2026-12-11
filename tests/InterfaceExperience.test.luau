--!strict

local Model = require("../src/shared/interface/InterfaceModel")
local Controller = require("../src/shared/interface/InterfaceController")
local Demo = require("../src/shared/interface/DemoData")
local RealFixture = require("./PropertyFixture")

type Callback = (unknown, string?) -> ()
type Read = { query: Model.Query, done: Callback, cancelled: boolean }
type Write = { request: Model.Intent, done: Callback, cancelled: boolean }

local passed = 0
local function test(name: string, run: () -> ())
	local ok, problem = pcall(run)
	assert(ok, name .. "\n" .. tostring(problem))
	passed += 1
	print("OK " .. name)
end
local function reject(run: () -> ())
	assert(not pcall(run), "operação inválida aceita")
end
local function purchase(): Model.Dataset
	return { cards = { { id = "oferta", title = "Aurora", subtitle = "Anúncio",
		actions = { { kind = "buy_horse", target = "oferta", label = "Comprar", confirmation = "Comprar por 300 SEL?" } } } } }
end

local function fixture(mode: Model.Mode?)
	local selectedMode = mode or "services"
	local reads: { Read } = {}
	local writes: { Write } = {}
	local minSequence = 0
	local controller = Controller.new({
		mode = selectedMode,
		read = function(q, delivered)
			local request = { query = q, done = delivered, cancelled = false }
			table.insert(reads, request)
			return function() request.cancelled = true end
		end,
		act = function(intent, delivered)
			local request = { request = intent, done = delivered, cancelled = false }
			table.insert(writes, request)
			return function() request.cancelled = true end
		end,
	}, function()
		minSequence += 1
		return "ui_" .. minSequence
	end)
	local function complete(index: number, data: Model.Dataset?, revision: number?)
		local entry = assert(reads[index])
		entry.done(Model.project(data or {}, entry.query, selectedMode, revision or index), nil)
	end
	return { api = controller, reads = reads, writes = writes, complete = complete }
end

test("navegação, fechar HUD e continuar a última consulta", function()
	local f = fixture()
	f.api.go("welcome")
	f.complete(1)
	assert(f.api.state().panel and not f.api.state().started)
	f.api.start(false)
	f.complete(2)
	assert(not f.api.state().panel and f.api.state().query.route == "hud")
	f.api.open()
	f.complete(3)
	assert(f.api.state().query.route == "horses")
	f.api.go("market")
	f.complete(4, purchase())
	f.api.close()
	f.complete(5)
	f.api.go("welcome")
	f.complete(6)
	f.api.start(true)
	assert(f.api.state().query.route == "market")
end)

test("carregamento, falha segura, retry e recuperação", function()
	local f = fixture()
	f.api.go("horses")
	assert(f.api.state().status == "loading")
	f.reads[1].done(nil, "informação privada de depuração")
	assert(f.api.state().status == "error" and f.api.state().error == "Não foi possível carregar esta área.")
	f.api.refresh()
	f.complete(2, { empty = "Plantel vazio." })
	assert(f.api.state().status == "empty" and assert(f.api.state().data).message == "Plantel vazio.")
end)

test("estado vazio mantém indicadores de capacidade", function()
	local result = Model.project({ summary = { { label = "Capacidade", value = "0 de 12" } }, empty = "Sem itens." },
		Model.query({ route = "inventory" }), "services", 5)
	assert(result.status == "empty" and #result.summary == 1 and result.message == "Sem itens.")
end)

test("estado indisponível mantém HUD seguro", function()
	local f = fixture()
	f.api.go("care")
	f.complete(1, { unavailable = "Escolha um cavalo", hud = { player = "Rita", balance = 10 } })
	local s = f.api.state()
	assert(s.status == "unavailable" and assert(s.hud).balance == 10 and #assert(s.data).cards == 0)
end)

test("refresh falho preserva a última projeção e bloqueia ações", function()
	local f = fixture()
	f.api.go("market")
	f.complete(1, purchase())
	f.api.refresh()
	f.reads[2].done(nil, "timeout")
	assert(f.api.state().status == "stale" and #assert(f.api.state().data).cards == 1)
	assert(not f.api.choose("oferta", 1) and #f.writes == 0)
end)

test("resposta de rota antiga e entrega duplicada não escrevem o estado", function()
	local f = fixture()
	f.api.go("horses")
	f.api.go("market")
	assert(f.reads[1].cancelled)
	f.complete(2, purchase())
	f.complete(1, { cards = { { id = "antiga", title = "Antiga" } } }, 7)
	f.reads[2].done(nil, "load_failed")
	local current = f.api.state()
	assert(current.status == "ready" and assert(current.data).cards[1].id == "oferta")
end)

test("revisão anterior à exibição conserva os dados recentes", function()
	local f = fixture()
	f.api.go("market")
	f.complete(1, purchase(), 50)
	f.api.refresh()
	f.complete(2, { cards = { { id = "old", title = "Atrasada" } } }, 49)
	assert(f.api.state().status == "stale" and assert(f.api.state().data).cards[1].id == "oferta")
end)

test("lida com resposta inválida em vez de apresentar saldo ou atributos adulterados", function()
	local f = fixture()
	f.api.go("hud")
	f.reads[1].done({ schema = 1, route = "hud", mode = "services", status = "ready", revision = 10,
		page = 1, pages = 1, hud = { player = "Rita", balance = -1, energy = math.huge } }, nil)
	assert(f.api.state().status == "error" and f.api.state().hud == nil)
end)

test("projeção limita e limpa campos internos de registros e ações", function()
	local raw = {
		schema = 1, route = "market", mode = "services", status = "ready", revision = 4, page = 1, pages = 1,
		cards = {{ id = "x", title = "Válido", genome = { internal = true },
			actions = {{ kind = "buy_horse", target = "x", label = "Comprar", balance = 4000 }} }},
		privateState = { hidden = true },
	}
	local safe = Model.response(raw, "market", "services")
	local root = safe :: { [string]: unknown }
	local card = safe.cards[1] :: { [string]: unknown }
	local action = assert(safe.cards[1].actions)[1] :: { [string]: unknown }
	assert(root.privateState == nil and card.genome == nil and action.balance == nil)
end)

test("duas respostas com a mesma identidade em lista são rejeitadas", function()
	local q = Model.query({ route = "horses" })
	reject(function()
		Model.project({ cards = { { id = "a", title = "A" }, { id = "a", title = "Outro" } } }, q, "demo", 1)
	end)
	reject(function() Model.query({ route = "público", page = 1 }) end)
end)

test("filtro seletivo de raça, sexo, fase, especialização e disponibilidade", function()
	for _, pair in ipairs({
		{ "breed", "Mangalarga Marchador", 3 }, { "sex", "Égua", 2 }, { "age", "Jovem", 1 },
		{ "specialty", "Marcha picada", 1 }, { "availability", "Disponível", 2 },
	}) do
		local q = Model.query({ route = "horses", filterKey = pair[1], filter = pair[2] })
		local result = Model.project(Demo.sample(q, "Rita"), q, "demo", 2)
		assert(#result.cards == pair[3] and #result.options == 5)
	end
	reject(function() Model.query({ route = "horses", filterKey = "saldo", filter = "200" }) end)
end)

test("pesquisa sem acento e índice de opções ficam disponíveis sem resultados", function()
	local q = Model.query({ route = "horses", search = "EGUA" })
	assert(#Model.project(Demo.sample(q, "Rita"), q, "demo", 2).cards == 2)
	q.search = "estrela-do-mar"
	local result = Model.project(Demo.sample(q, "Rita"), q, "demo", 3)
	assert(result.status == "empty" and #result.options == 5 and result.message == "Nenhum resultado para estes filtros.")
end)

test("ordenação monetária determinística preserva os valores", function()
	local q = Model.query({ route = "market", sort = "price_desc" })
	local source = Demo.sample(q, "Rita")
	local result = Model.project(source, q, "demo", 1)
	assert(result.cards[1].price == 1480 and result.cards[3].price == 12)
	q.sort = "price_asc"
	assert(Model.project(source, q, "demo", 2).cards[1].price == 12)
	q.sort = "name"
	assert(Model.project(source, q, "demo", 3).cards[1].title == "Aveia")
end)

test("paginação limita a página e reajusta a última após filtro", function()
	local items: { Model.Card } = {}
	for index = 1, 26 do table.insert(items, { id = "item_" .. index, title = "Loja " .. index }) end
	local q = Model.query({ route = "market", page = 999 })
	local result = Model.project({ cards = items }, q, "services", 2)
	assert(result.page == 3 and result.pages == 3 and #result.cards == 2)
	q.page = 1
	assert(#Model.project({ cards = items }, q, "services", 2).cards == Model.pageSize)
	q.search, q.page = "Loja 19", 3
	assert(Model.project({ cards = items }, q, "services", 2).page == 1)
	reject(function() Model.query({ route = "market", page = -1 }) end)
end)

test("nova pesquisa reinicia página e não reutiliza confirmação", function()
	local f = fixture()
	f.api.go("market")
	f.complete(1, purchase())
	assert(f.api.choose("oferta", 1))
	f.api.search("Feno", nil, nil, "name")
	assert(f.reads[2].query.search == "Feno" and f.reads[2].query.page == 1 and f.api.state().modal == nil)
end)

test("formatação SEL e atributos aceita zero e rejeita números inválidos", function()
	assert(Model.currency(0) == "0 SEL" and Model.currency(2000000) == "2.000.000 SEL")
	assert(Model.currency(1450) == "1.450 SEL" and Model.currency(nil) == "Saldo indisponível")
	assert(Model.attribute(82.4) == "82%" and Model.attribute(nil) == "—")
	assert(Model.meter("Saúde", 0).progress == 0 and Model.meter("Confiança", 100).progress == 1)
	reject(function() Model.currency(2.4) end)
	reject(function() Model.attribute(0 / 0) end)
	reject(function() Model.currency(-1) end)
end)

test("todos os exemplos navegam e a demonstração é marcada em todas as rotas", function()
	for screen in pairs(Model.routes) do
		local q = Model.query({ route = screen, active = "demo_aurora" })
		local result = Model.project(Demo.sample(q, "Rita"), q, "demo", 1)
		assert(result.mode == "demo" and result.route == screen and assert(result.hud).active == "demo_aurora")
		for _, row in ipairs(result.cards) do
			for _, entry in ipairs(row.actions or {}) do assert(entry.blocked) end
		end
	end
	local q = Model.query({ route = "genetics", active = "demo_aurora" })
	local data = Model.project(Demo.sample(q, "Rita"), q, "demo", 1).cards[1]
	assert(assert(data.tabs)[1].fields[2].value == "Sem genótipo confirmado")
end)

test("seleção de cavalo usa somente cartão vigente e atualiza HUD e ficha", function()
	local f = fixture("demo")
	f.api.go("horses")
	f.complete(1, Demo.sample(f.reads[1].query, "Rita"))
	assert(not f.api.selectHorse("inexistente"))
	assert(f.api.selectHorse("demo_aurora"))
	assert(f.reads[2].query.subject == "demo_aurora")
	f.complete(2, Demo.sample(f.reads[2].query, "Rita"))
	assert(f.api.state().active == "demo_aurora" and assert(f.api.state().hud).name == "Aurora")
	f.api.go("care")
	assert(f.reads[3].query.subject == "demo_aurora")
	f.complete(3, { unavailable = "Sem permissão", hud = { player = "Rita" } })
	assert(f.api.state().active == nil)
end)

test("modo demonstração recusa respostas reais e não chama adaptador de escrita", function()
	local f = fixture("demo")
	f.api.go("market")
	f.reads[1].done(Model.project(purchase(), f.reads[1].query, "services", 1), nil)
	assert(f.api.state().status == "error")
	f.api.refresh()
	f.complete(2, purchase())
	assert(not f.api.choose("oferta", 1) and #f.writes == 0 and f.api.state().notifications[1].code == "demo")
end)

test("confirmação dispensa ação cancelada e impede envios duplicados", function()
	local f = fixture()
	f.api.go("market")
	f.complete(1, purchase())
	assert(f.api.choose("oferta", 1) and #f.writes == 0)
	assert(not f.api.choose("oferta", 1))
	f.api.confirm(false)
	assert(#f.writes == 0)
	f.api.choose("oferta", 1)
	assert(f.api.confirm(true) and not f.api.confirm(true))
	assert(not f.api.choose("oferta", 1) and #f.writes == 1)
	assert(f.writes[1].request.requestId == "ui_1")
end)

test("falha de entrega usa a mesma chave ao consultar e ignora respostas antigas", function()
	local f = fixture()
	f.api.go("market")
	f.complete(1, purchase())
	f.api.choose("oferta", 1)
	f.api.confirm(true)
	f.writes[1].done(nil, "timeout")
	assert(f.api.state().retryable and not f.api.choose("oferta", 1))
	assert(f.api.retry() and f.writes[1].request.requestId == f.writes[2].request.requestId)
	f.writes[1].done({ requestId = "ui_1", ok = true }, nil)
	assert(f.api.state().processing)
	f.writes[2].done({ requestId = "ui_1", ok = true }, nil)
	f.writes[2].done({ requestId = "ui_1", ok = true }, nil)
	assert(f.api.state().notifications[1].code == "done" and #f.reads == 3)
end)

test("indisponibilidade temporária na consulta conserva recibo de ação com resultado incerto", function()
	local f = fixture()
	f.api.go("market")
	f.complete(1, purchase())
	assert(f.api.choose("oferta", 1) and f.api.confirm(true))
	f.writes[1].done(nil, "timeout")
	for index, code in ipairs({ "profile_loading", "rate_limited", "unavailable" }) do
		assert(f.api.retry())
		local nextWrite = f.writes[index + 1]
		assert(nextWrite.request.requestId == "ui_1")
		nextWrite.done({ requestId = "ui_1", ok = false, code = code }, nil)
		assert(f.api.state().retryable and not f.api.choose("oferta", 1))
	end
	assert(f.api.retry() and f.writes[5].request.requestId == "ui_1")
	f.writes[5].done({ requestId = "ui_1", ok = true }, nil)
	assert(not f.api.state().retryable and f.api.state().notifications[1].code == "done")
end)

test("resposta a ação fechada não abre menu antigo e preserva aviso", function()
	local f = fixture()
	f.api.start()
	f.complete(1)
	f.api.go("market")
	f.complete(2, purchase())
	f.api.choose("oferta", 1)
	f.api.confirm(true)
	f.api.close()
	f.complete(3)
	f.writes[1].done({ requestId = "ui_1", ok = false, code = "listing_changed" }, nil)
	assert(f.api.state().query.route == "hud" and not f.api.state().panel)
	assert(#f.reads == 3 and f.api.state().notifications[1].code == "listing_changed")
end)

test("resposta de outra ação não confirma a solicitação pendente", function()
	local f = fixture()
	f.api.go("market")
	f.complete(1, purchase())
	f.api.choose("oferta", 1)
	f.api.confirm(true)
	f.writes[1].done({ requestId = "ui_outra", ok = true }, nil)
	assert(f.api.state().retryable and f.api.state().notifications[1].code == "unknown_result")
	f.api.clearRetry()
	assert(not f.api.state().retryable)
end)

test("mensagens repetidas são agrupadas e podem ser dispensadas", function()
	local f = fixture("demo")
	f.api.go("market")
	f.complete(1, purchase())
	f.api.choose("oferta", 1)
	f.api.choose("oferta", 1)
	local notes = f.api.state().notifications
	assert(#notes == 1 and notes[1].count == 2)
	f.api.dismiss("demo")
	assert(#f.api.state().notifications == 0)
end)

test("limpeza cancela leituras, ações e observadores", function()
	local f = fixture()
	local calls = 0
	local remove = f.api.observe(function() calls += 1 end)
	f.api.go("market")
	f.complete(1, purchase())
	f.api.choose("oferta", 1)
	f.api.confirm(true)
	remove()
	f.api.refresh()
	local before = calls
	f.api.destroy()
	f.api.destroy()
	assert(f.reads[2].cancelled and f.writes[1].cancelled)
	f.complete(2)
	f.writes[1].done({ ok = true, requestId = "ui_1" }, nil)
	assert(calls == before and not f.api.state().processing)
end)

test("perfis de tela têm quebra previsível e alvos preparados para toque", function()
	local phone = Model.layout(390, 830, 1)
	local landscape = Model.layout(840, 390, 1.2)
	local tablet = Model.layout(810, 1080, 1)
	local laptop = Model.layout(1280, 720, 1)
	local desktop = Model.layout(1920, 1080, 1.1)
	assert(phone.compact and phone.columns == 1 and phone.touchTarget == 44)
	assert(landscape.compact and landscape.short and tablet.compact and tablet.columns == 2)
	assert(not laptop.compact and laptop.sidebar > 0 and desktop.columns == 3)
	reject(function() Model.layout(0, 2, 1) end)
end)

test("preferências são locais a cada controlador e validam limites", function()
	local a, b = fixture(), fixture()
	a.api.setPreference("scale", 1.2)
	a.api.setPreference("largeText", true)
	a.api.setPreference("reduceMotion", true)
	a.api.setPreference("music", 0)
	assert(a.api.state().preferences.scale == 1.2 and a.api.state().preferences.reduceMotion)
	assert(b.api.state().preferences.scale == 1 and not b.api.state().preferences.largeText)
	reject(function() a.api.setPreference("scale", 2) end)
	reject(function() a.api.setPreference("effects", math.huge) end)
end)

test("consulta vinculada à identidade e aos dados reais do domínio separa dois jogadores", function()
	local t = RealFixture.new()
	local f = t.f
	local function private(actor: Model.Actor, request: Model.Query): Model.Dataset
		local row = if request.subject then f.registry.get(actor.userId, request.subject) else nil
		local projected: { Model.Card } = {}
		if row then table.insert(projected, { id = row.id, title = row.profile.name }) end
		return { cards = projected, hud = { player = actor.displayName, balance = f.economy.balance(actor.userId) } }
	end
	local own = Model.authorizedRead({ userId = f.seller, displayName = "Rita" }, { route = "horse", subject = f.mare }, private, 1)
	local foreign = Model.authorizedRead({ userId = f.buyer, displayName = "Bento" }, { route = "horse", subject = f.mare }, private, 2)
	assert(#own.cards == 1 and #foreign.cards == 0 and assert(foreign.hud).player == "Bento")
	reject(function()
		Model.authorizedRead({ userId = f.buyer, displayName = "Bento" }, { route = "horse", owner = f.seller }, private, 3)
	end)
end)

test("intenções proíbem saldo, preços, saúde e força a versão bilateral", function()
	local raw = Model.intent({ requestId = "confirmar", kind = "accept_offer", target = "oferta", version = 2 })
	assert(raw.version == 2)
	for _, field in ipairs({ "owner", "balance", "price", "score", "health", "quantity", "pregnant" }) do
		local value: { [string]: unknown } = { requestId = "u", kind = "buy_horse", target = "x" }
		value[field] = 123
		reject(function() Model.intent(value) end)
	end
	reject(function() Model.intent({ requestId = "u", kind = "accept_offer", target = "x" }) end)
	reject(function() Model.intent({ requestId = "u", kind = "cancel_offer", target = "x", version = 2.5 }) end)
end)

test("notificações de domínio são tipadas, agrupadas e isoladas do modo demo", function()
	local a, demo = fixture(), fixture("demo")
	a.api.receiveNotice("birth")
	a.api.receiveNotice("capacity")
	a.api.receiveNotice("capacity")
	a.api.receiveNotice("purchase")
	a.api.receiveNotice("award")
	local result = a.api.state().notifications
	assert(#result == 3 and result[1].code == "award" and result[3].code == "capacity" and result[3].count == 2)
	demo.api.receiveNotice("sale")
	assert(#demo.api.state().notifications == 0)
end)

test("contrato de montaria não inventa velocidade e rejeita dados fora da escala", function()
	local q = Model.query({ route = "hud" })
	local raw: Model.Dataset = { hud = { player = "Rita", mount = { horse = "aurora", canDismount = false } } }
	local view = Model.project(raw, q, "services", 1)
	assert(assert(assert(view.hud).mount).speed == nil)
	reject(function()
		Model.project({ hud = { player = "Rita", mount = { horse = "aurora", canDismount = false, speed = math.huge } } },
			q, "services", 1)
	end)
end)

test("adaptador síncrono é aceito sem recriar cancelamento de solicitação encerrada", function()
	local cancels = 0
	local api = Controller.new({ mode = "services",
		read = function(request, delivered)
			delivered(Model.project(purchase(), request, "services", 1), nil)
			return function() cancels += 1 end
		end,
	}, function() return "id_sync" end)
	api.go("market")
	assert(api.state().status == "ready")
	api.refresh()
	api.destroy()
	assert(cancels == 0)
end)

test("mudar o número da página em carregamento não envia a segunda consulta", function()
	local f = fixture()
	local items: { Model.Card } = {}
	for index = 1, 15 do table.insert(items, { id = "cavalo_" .. index, title = "Cavalo " .. index }) end
	f.api.go("horses")
	f.complete(1, { cards = items })
	f.api.page(2)
	f.api.page(2)
	assert(#f.reads == 2 and f.reads[2].query.page == 2)
	f.complete(2, { cards = items })
	assert(#assert(f.api.state().data).cards == 3)
end)

print(tostring(passed) .. " testes de Interfaces aprovados")
