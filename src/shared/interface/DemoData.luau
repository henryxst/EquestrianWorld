--!strict

local Model = require("./InterfaceModel")

type Card = Model.Card
type Field = Model.Field
type Action = Model.Action
type Dataset = Model.Dataset
type Changes = { [string]: Dataset }

local function field(label: string, value: string): Field return { label = label, value = value } end
local function action(kind: Model.ActionKind, target: string, label: string, reference: string?, version: number?): Action
	return { kind = kind, target = target, label = label, reference = reference, version = version,
		blocked = "Somente consulta no modo demonstração." }
end

type Horse = { id: string, name: string, breed: string, sex: string, stage: string, age: string, coat: string,
	specialty: string, health: number, energy: number, trust: number, size: string, weight: string }
local HORSES: { Horse } = {
	{ id = "demo_aurora", name = "Aurora", breed = "Mangalarga Marchador", sex = "Égua", stage = "Adulto",
		age = "6 anos", coat = "Castanha", specialty = "Marcha picada", health = 96, energy = 82, trust = 87, size = "151 cm", weight = "438 kg" },
	{ id = "demo_ventania", name = "Ventania", breed = "Mangalarga Marchador", sex = "Garanhão", stage = "Adulto",
		age = "8 anos", coat = "Preta", specialty = "Marcha batida", health = 89, energy = 67, trust = 74, size = "154 cm", weight = "469 kg" },
	{ id = "demo_brisa", name = "Brisa", breed = "Mangalarga Marchador", sex = "Égua", stage = "Jovem",
		age = "2 anos", coat = "Alazã", specialty = "Geral", health = 98, energy = 88, trust = 61, size = "142 cm", weight = "359 kg" },
}

local function find(id: string?): Horse?
	for _, horse in ipairs(HORSES) do if horse.id == id then return horse end end
	return nil
end

local function herd(): Dataset
	local cards: { Card } = {}
	for _, horse in ipairs(HORSES) do
		local availability = if horse.stage == "Jovem" then "Em desenvolvimento" else "Disponível"
		table.insert(cards, { id = horse.id, title = horse.name, subtitle = horse.breed .. " · " .. horse.sex,
			fields = { field("Idade", horse.age), field("Especialização", horse.specialty), field("Disponibilidade", availability) },
			facets = { breed = horse.breed, sex = horse.sex, age = horse.stage, specialty = horse.specialty, availability = availability },
			link = "horse" :: Model.Route, linkSubject = horse.id, activate = true })
	end
	return { cards = cards }
end

local function profile(h: Horse): Dataset
	return { cards = { { id = h.id, title = h.name, subtitle = h.breed .. " · " .. h.sex,
		tabs = {
			{ title = "Perfil", fields = { field("Identidade", h.id), field("Idade", h.age), field("Pelagem", h.coat),
				field("Altura", h.size), field("Peso", h.weight), field("Temperamento", "Calmo"),
				field("Origem", "Plantel demonstrativo"), field("Proprietário", "Haras de demonstração") } },
			{ title = "Desempenho", fields = { Model.meter("Saúde", h.health), Model.meter("Energia", h.energy), Model.meter("Confiança", h.trust),
				field("Experiência", if h.stage == "Jovem" then "24 XP" else "380 XP"),
				field("Nível", if h.stage == "Jovem" then "1" else "3"),
				Model.meter("Velocidade", 47), Model.meter("Resistência", 66), Model.meter("Agilidade", 51) } },
			{ title = "Especializações", fields = { field("Especialização adquirida", h.specialty) } },
			{ title = "Histórico", fields = if h.id == "demo_aurora" then { field("Copa do Vale", "Marcha picada · 2º lugar demonstrativo") } else {} },
		},
	} } }
end

local function health(h: Horse): Dataset
	return { cards = { { id = h.id, title = h.name, subtitle = "Cuidado diário",
		fields = { Model.meter("Saúde", h.health), Model.meter("Saciedade", 74), Model.meter("Hidratação", 91),
			Model.meter("Higiene", 85), Model.meter("Energia", h.energy), Model.meter("Fadiga", 18),
			Model.meter("Estresse", 12), Model.meter("Condição corporal", 72) },
		tabs = { { title = "Condições", fields = { field("Observação", "Sem condição registrada na demonstração.") } },
			{ title = "Histórico", fields = { field("Manejo recente", "Descanso no piquete"), field("Recuperação", "Em repouso") } } },
		actions = { action("feed", h.id, "Oferecer feno", "feno"), action("water", h.id, "Oferecer água", "porcao_agua"),
			action("groom", h.id, "Escovar", "escova_macia"), action("rest", h.id, "Descansar") },
	} } }
end

local EXAMPLES: Changes = {
	inventory = {
		summary = { field("Espaço usado", "4 de 20 posições") },
		cards = {
			{ id = "demo_feno", title = "Feno", subtitle = "Forragem de manejo diário", facets = { category = "Alimentos", kind = "Pilha" },
				fields = { field("Quantidade", "8 porções"), field("Tipo", "Pilha") },
				actions = { action("use_item", "demo_feno", "Usar uma porção"), action("store", "demo_feno", "Guardar no haras") } },
			{ id = "demo_escova", title = "Escova macia", subtitle = "Higiene do cavalo", facets = { category = "Cuidados", kind = "Individual" },
				fields = { field("Quantidade", "1"), field("Tipo", "Individual") },
				actions = { action("use_item", "demo_escova", "Escovar"), action("store", "demo_escova", "Guardar no haras") } },
			{ id = "demo_sela", title = "Sela de trilha", subtitle = "Slot de sela · Equipamento do cavalo",
				facets = { category = "Equipamentos", kind = "Individual" },
				fields = { field("Durabilidade", "88 / 100"), field("Tipo", "Individual") },
				actions = { action("equip", "demo_sela", "Equipar"), action("store", "demo_sela", "Guardar no haras") } },
			{ id = "demo_agua", title = "Porção de água", subtitle = "Hidratação para o manejo",
				facets = { category = "Alimentos", kind = "Pilha" }, fields = { field("Quantidade", "3 porções") },
				actions = { action("store", "demo_agua", "Guardar no haras") } },
		},
	},
	market = {
		summary = { field("Saldo demonstrativo", "2.480 SEL") },
		cards = {
			{ id = "demo_sol", title = "Sol do Vale", subtitle = "Mangalarga Marchador · Anúncio de cavalo",
				price = 1480, facets = { category = "Mangalarga Marchador", kind = "Cavalo" },
				fields = { field("Preço anunciado", "1.480 SEL"), field("Valor estimado", "1.360 SEL") },
				actions = { action("buy_horse", "demo_sol", "Solicitar compra") } },
			{ id = "demo_feno", title = "Feno", subtitle = "Loja · Alimento", price = 12, facets = { category = "Alimentos", kind = "Loja" },
				fields = { field("Compra", "12 SEL"), field("Venda", "6 SEL") },
				actions = { action("buy_item", "demo_feno", "Solicitar compra"), action("sell_item", "demo_feno", "Solicitar venda") } },
			{ id = "demo_aveia", title = "Aveia", subtitle = "Loja · Alimento", price = 18,
				facets = { category = "Alimentos", kind = "Loja" }, fields = { field("Compra", "18 SEL"), field("Venda", "9 SEL") },
				actions = { action("buy_item", "demo_aveia", "Solicitar compra") } },
		},
	},
	trade = { cards = { { id = "demo_oferta", title = "Feno", subtitle = "Oferta bilateral demonstrativa",
		fields = { field("Participantes", "Rita do Vale e Bento da Serra"), field("Quantidade ofertada", "4 porções"),
			field("Preço", "38 SEL"), field("Versão vigente", "2"), field("Expiração", "Sem prazo real no exemplo") },
		actions = { action("accept_offer", "demo_oferta", "Confirmar versão 2", nil, 2),
			action("cancel_offer", "demo_oferta", "Cancelar oferta", nil, 2) } } } },
	gear = { cards = {
		{ id = "sela", title = "Sela", subtitle = "Equipamento do cavalo", fields = { field("Ocupação", "Sela de trilha"),
			field("Compatibilidade", "Slot de sela sem restrição racial") }, actions = { action("unequip", "demo_sela", "Desequipar") } },
		{ id = "cabresto", title = "Cabresto", fields = { field("Ocupação", "Livre") }, link = "inventory" },
		{ id = "redeas", title = "Cabeçada e rédeas", fields = { field("Ocupação", "Livre") }, link = "inventory" },
		{ id = "capacete", title = "Capacete", subtitle = "Equipamento do cavaleiro", fields = { field("Ocupação", "Livre") }, link = "inventory" },
	} },
	property = { summary = { field("Propriedade", "Haras do Vale"), field("Especialização", "Centro de treinamento"), field("Nível", "2"),
		field("Capacidade", "3 de 6 cavalos"), field("Reservas", "1"), field("Gestações", "1"), field("Receitas", "350 SEL"),
		field("Despesas", "240 SEL"), field("Patrimônio", "4.510 SEL") },
		cards = {
			{ id = "demo_baias", title = "Baias e piquetes", fields = { field("Alocação", "Aurora · Baia"), field("Ocupação", "3 de 6"),
				field("Nível da instalação", "2") }, actions = { action("allocate", "demo_aurora", "Solicitar alocação", "demo_baias"),
					action("upgrade", "demo_baias", "Melhorar instalação") } },
			{ id = "demo_estoque", title = "Estoque do haras", fields = { field("Feno", "12 porções"), field("Água", "4 porções") },
				actions = { action("withdraw", "demo_feno", "Retirar uma porção") } },
			{ id = "demo_obra", title = "Construção e expansão", fields = { field("Área lógica utilizada", "21 de 36") },
				actions = { action("build", "demo_haras", "Construir redondel", "redondel"), action("expand", "demo_haras", "Expandir terreno") } },
		} },
	exploration = { cards = { { id = "demo_encontro", title = "Campo do Ipê", subtitle = "Encontro observado à distância",
		fields = { field("Comportamento", "Alerta"), Model.meter("Medo", 35), Model.meter("Confiança", 41),
			Model.meter("Domesticação", 22), field("Requisito da aproximação", "Cabresto e autorização da região") },
		actions = { action("observe", "demo_encontro", "Observar"), action("approach", "demo_encontro", "Aproximar"),
			action("cancel_encounter", "demo_encontro", "Cancelar aproximação") } } } },
	competitions = { cards = {
		{ id = "demo_picada", title = "Copa do Vale", subtitle = "Marcha picada · Iniciante", facets = { mode = "Marcha picada", category = "Iniciante" },
			fields = { field("Inscrição", "100 SEL"), field("Participantes", "4 de 12"), field("Requisitos", "Montaria apta, sela e categoria iniciante") },
			actions = { action("enter_event", "demo_picada", "Solicitar inscrição", "demo_aurora") } },
		{ id = "demo_batida", title = "Encontro da Serra", subtitle = "Marcha batida · Aberta", facets = { mode = "Marcha batida", category = "Aberta" },
			fields = { field("Inscrição", "80 SEL"), field("Estado", "Finalizada"), field("Participantes", "8") },
			tabs = { { title = "Classificação", fields = { field("1º lugar", "Ventania"), field("Premiação demonstrativa", "Troféu e 96 SEL"),
				field("Pontuação lógica de exemplo", "71,50 / 100") } } } },
		{ id = "demo_titulos", title = "Campeonatos e títulos", fields = { field("Temporada", "Circuito do Vale"),
			field("Campeão", "Ventania · exemplo"), field("Histórico", "Duas etapas ilustradas") } },
		{ id = "futuras", title = "Modalidades futuras", fields = { field("Ainda indisponíveis", "Prova funcional, salto, adestramento, corrida e especiais.") } },
	} },
	mount = { unavailable = "Montaria física ainda indisponível. O HUD prevê cavalo montado, andamento, velocidade, energia e desmontagem. Toque, teclado e controle navegam pela interface." },
}

local function sample(request: Model.Query, name: string): Dataset
	local screen = request.route
	local active = find(request.active)
	local selected = find(request.subject or request.active)
	local data = table.clone(EXAMPLES[screen] or {}) :: Dataset
	if screen == "horses" then data = herd()
	elseif screen == "horse" and selected then data = profile(selected)
	elseif screen == "care" and selected then data = health(selected)
	elseif screen == "genetics" and selected then
		data = ({ cards = { { id = selected.id, title = selected.name, subtitle = "Dados demonstrativos de pedigree",
			tabs = { { title = "Potencial", fields = { field("Pelagem registrada", selected.coat),
				field("Amostra genética", "Sem genótipo confirmado"), field("Andamento adquirido", selected.specialty) } },
				{ title = "Linhagem", fields = { field("Pai", "Sem registro no exemplo"), field("Mãe", "Sem registro no exemplo"),
					field("Avós e descendentes", "Dados indisponíveis") } } } } } } :: Dataset)
	elseif screen == "breeding" and selected then
		data = ({ cards = { { id = selected.id, title = selected.name, fields = { field("Elegibilidade", "Avaliação do servidor pendente"),
			field("Ciclo e gestação", "Sem previsão confirmada"), field("Vagas do haras", "2 livres"), field("Potros", "Sem registro no exemplo") },
			actions = if selected.sex == "Égua" then { action("breed", selected.id, "Solicitar cobertura", "demo_ventania") } else {} },
			{ id = "demo_reprodutor", title = "Ventania", subtitle = "Reprodutor demonstrativo",
				fields = { field("Compatibilidade", "Pedigree, maturidade e condição ainda precisam ser verificados.") } } } } :: Dataset)
	elseif screen == "training" and selected then
		data = ({ summary = { field("Cavalo", selected.name), Model.meter("Condicionamento", 64), Model.meter("Fadiga", 18),
			field("Recuperação", "Em repouso"), field("Sessão ativa", "Nenhuma"), field("Especialização", selected.specialty) },
			cards = { { id = "demo_chao", title = "Trabalho de chão", subtitle = "Atividade leve",
				fields = { field("Duração base", "120 s"), field("Intensidade", "1 a 3"), field("Requisito", "Aptidão de treino") },
				actions = { action("train", selected.id, "Solicitar sessão leve", "trabalho_chao") } },
				{ id = "demo_sessoes", title = "Histórico", fields = { field("Última sessão demonstrativa", "Caminhada · +36 XP") } } } } :: Dataset)
	elseif Model.horseRoutes[screen] and screen ~= "gear" and not selected then
		data = { unavailable = "Selecione um cavalo no plantel para abrir esta área." } :: Dataset
	end
	data.hud = {
		player = name, balance = 2480, active = if active then active.id else nil, name = if active then active.name else nil,
		health = if active then active.health else nil, energy = if active then active.energy else nil,
		trust = if active then active.trust else nil, activity = if active then active.specialty else nil,
		interaction = if not active then "Selecione um cavalo no plantel" else nil,
	}
	return data
end

return table.freeze({ sample = sample })
