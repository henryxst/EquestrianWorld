--!strict

local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local Shared = game:GetService("ReplicatedStorage").EquestrianShared
local Model = require(Shared.interface.InterfaceModel)
local Controller = require(Shared.interface.InterfaceController)
local Components = require(script.Parent.Components)
local Theme = require(script.Parent.Theme)
local TerritoryMap=require(script.Parent.TerritoryMap)
local ModelPreview=require(script.Parent.ModelPreview)
local World=require(Shared.universe.WorldCatalog)

type Route = Model.Route
type Card = Model.Card
type State = Controller.State

local SECTIONS: { { label: string, routes: { Route } } } = {
	{ label = "Manejo", routes = {"horses", "care", "training", "gear"} },
	{ label = "Administração", routes = {"property", "territory", "worldmap", "inventory", "market", "trade"} },
	{ label = "Carreira e rotinas", routes = {"career", "staff", "agenda", "activity_log"} },
	{ label = "Criação e campo", routes = {"genetics", "breeding", "exploration", "competitions", "mount"} },
	{ label = "Preferências", routes = {"settings", "help", "credits"} },
}
local FILTER_LABEL: { [string]: string } = {
	breed = "Raça", sex = "Sexo", age = "Fase de vida", specialty = "Especialização", availability = "Disponibilidade",
	category = "Categoria", kind = "Tipo", mode = "Modalidade",
}
local HORSE_TOOLS: { Route } = { "care", "genetics", "breeding", "training", "gear" }
local SORTS: { Model.Sort } = {"default", "name", "price_asc", "price_desc"}
local SORT_LABELS: { [Model.Sort]: string } = { default = "Padrão", name = "Nome A–Z", price_asc = "Menor preço", price_desc = "Maior preço" }

local function clear(box: Instance)
	for _, child in ipairs(box:GetChildren()) do child:Destroy() end
end

local function currentSelection(root: Instance): string?
	local selected = GuiService.SelectedObject
	return if selected and selected:IsDescendantOf(root) and selected:IsA("GuiButton") then selected.Name else nil
end

local function restoreSelection(root: Instance, previous: string?, fallback: boolean?)
	if not previous and not fallback then return end
	local exact = if previous then root:FindFirstChild(previous, true) else nil
	if exact and exact:IsA("GuiButton") and exact.Selectable and exact.Visible then
		GuiService.SelectedObject = exact
	elseif fallback or previous then
		for _, item in ipairs(root:GetDescendants()) do
			if item:IsA("GuiButton") and item.Selectable and item.Visible then
				GuiService.SelectedObject = item
				return
			end
		end
	end
end

local function create(playerGui: PlayerGui, adapter: Controller.Adapter, subscribe: (((() -> ()) -> ()))?)
	local controller = Controller.new(adapter, function() return HttpService:GenerateGUID(false) end)
	local gui = Instance.new("ScreenGui")
	gui.Name = "EquestrianInterface"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 10
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui

	local shell = Components.surface(gui, "Caderno", Theme.canvas)
	shell.Size = UDim2.fromScale(1, 1)
	local shellScale = Instance.new("UIScale")
	shellScale.Parent = shell
	local sidebar = Components.surface(shell, "Navegação", Theme.darker)
	local top = Components.surface(shell, "Barra superior", Theme.paper)
	local body = Components.scroll(shell, "Página")
	local hud = Components.surface(gui, "HUD", Theme.darker, 12)
	hud.AnchorPoint = Vector2.new(0, 0)
	local alertDock = Components.surface(gui, "Notificações")
	alertDock.AnchorPoint = Vector2.new(1, 1)
	alertDock.AutomaticSize = Enum.AutomaticSize.Y
	alertDock.ZIndex = 3
	local modal = Components.surface(gui, "Confirmação", Theme.darker)
	modal.BackgroundTransparency = 0.2
	modal.Size = UDim2.fromScale(1, 1)
	modal.ZIndex = 5
	local modalInput = Instance.new("TextButton")
	modalInput.Name = "CapturaModal"
	modalInput.Text = ""
	modalInput.BackgroundTransparency = 1
	modalInput.Size = UDim2.fromScale(1, 1)
	modalInput.Modal = true
	modalInput.Selectable = false
	modalInput.Parent = modal
	local dialog = Components.surface(modal, "Diálogo")
	dialog.Size = UDim2.new(1, -32, 0, 0)
	dialog.AnchorPoint = Vector2.new(0.5, 0.5)
	dialog.Position = UDim2.fromScale(0.5, 0.5)
	dialog.AutomaticSize = Enum.AutomaticSize.Y
	local constraint = Instance.new("UISizeConstraint")
	constraint.MaxSize = Vector2.new(430, 600)
	constraint.Parent = dialog

	local lastState: State? = nil
	local lastLayout = ""
	local lastPanelKey = ""
	local lastNav = ""
	local lastHud = ""
	local lastNotice = ""
	local modalAction: Model.Action? = nil
	local selectedTiles: { [string]: string } = {}
	local connections: { RBXScriptConnection } = {}
	local disposed = false

	local function useGamepad(): boolean
		return string.sub(UserInputService:GetLastInputType().Name, 1, 7) == "Gamepad"
	end

	local function bind(signal: RBXScriptSignal, callback: (...any) -> ())
		table.insert(connections, signal:Connect(callback))
	end

	local function showTitle(row: Frame, title: string, subtitle: string?, size: number)
		Components.label(row, title, size, Theme.dark, Theme.display)
		if subtitle then Components.label(row, subtitle, size >= 32 and 16 or 14, Theme.subtle) end
	end

	local function renderHud(state: State, compact: boolean)
		local data = state.hud
		local mount = if data then data.mount else nil
		local temporary = data and data.storage == "memory"
		local key = if data then table.concat({data.player, data.name or "", tostring(data.balance), tostring(data.energy),
			tostring(data.health), tostring(data.trust), data.interaction or "", data.activity or "", tostring(compact), tostring(temporary),
			if mount then string.format("%s:%s:%s:%s", mount.horse, mount.gait or "", tostring(mount.speed),
				tostring(mount.canDismount) .. ":" .. tostring(mount.energy)) else ""}, ":")
			else "escolher"
		if key == lastHud then return end
		lastHud = key
		clear(hud)
		hud.Position = UDim2.fromOffset(15, 12)
		hud.Size = UDim2.new(1, -30, 0, 0)
		hud.AutomaticSize = Enum.AutomaticSize.Y
		Components.padding(hud, Theme.space.sm)
		Components.list(hud, false, 3)
		local bound = Instance.new("UISizeConstraint")
		bound.MaxSize = Vector2.new(if compact then 265 else 285, 600)
		bound.Parent = hud
		Components.label(hud, (if state.mode == "demo" then "DEMONSTRAÇÃO · " elseif temporary then "Sessão temporária · " else "") .. (data and data.player or "Equestrian World"), 12, Theme.cream, Theme.strong)
		Components.label(hud, Model.currency(if data then data.balance else nil), 17, Theme.onDark, Theme.strong)
		if data and data.name then
			Components.label(hud, data.name, 23, Theme.onDark, Theme.display)
			Components.label(hud, string.format("Saúde %s  ·  Energia %s  ·  Confiança %s",
				Model.attribute(data.health), Model.attribute(data.energy), Model.attribute(data.trust)), 12, Theme.cream)
		end
		if mount then
			local speed = if mount.speed then string.format("%.1f studs/s", mount.speed) else "Velocidade indisponível"
			local energy = "Energia " .. Model.attribute(mount.energy)
			Components.label(hud, (mount.gait or "Andamento indisponível") .. " · " .. speed, 13, Theme.onDark)
			Components.label(hud, energy .. (if mount.canDismount then " · Desmontagem disponível no jogo" else ""), 12, Theme.cream)
		end
		local cue = if data then data.interaction or data.activity else nil
		if cue then Components.label(hud, cue, 12, Theme.cream) end
		Components.button(hud, "AbrirMenu", "Caderno do haras", controller.open, "active")
		Components.button(hud, "Mochila", "Mochila", function() controller.go("inventory") end, "secondary")
		if workspace:FindFirstChild("ValeDosMarchadores") then
			Components.button(hud,"Mapa","Mapa e regiões",function() controller.go("worldmap") end,"secondary")
		end
	end

	local function renderNavigation(state: State, compact: boolean, gutter: number, sidebarWidth: number)
		local environment = if state.hud then state.hud.storage else nil
		local key = state.query.route .. ":" .. tostring(compact) .. ":" .. tostring(state.started) .. ":" .. state.mode .. ":" .. (environment or "")
		if key == lastNav then return end
		lastNav = key
		local oldFocus = currentSelection(shell)
		clear(sidebar)
		clear(top)
		sidebar.Visible = state.started and state.query.route ~= "welcome"
		top.Visible = sidebar.Visible
		if not sidebar.Visible then return end
		if compact then
			sidebar.Position = UDim2.fromOffset(gutter, 52)
			sidebar.Size = UDim2.new(1, -2 * gutter, 0, 51)
			sidebar.BackgroundTransparency = 1
		else
			sidebar.Position = UDim2.fromOffset(0, 0)
			sidebar.Size = UDim2.new(0, sidebarWidth, 1, 0)
			sidebar.BackgroundTransparency = 0
		end
		local routes = Components.scroll(sidebar, "Rotas", compact)
		routes.Size = UDim2.fromScale(1, 1)
		Components.padding(routes, if compact then 0 else 14, if compact then 0 else 16)
		Components.list(routes, compact, if compact then 7 else 6)
		if not compact then
			Components.label(routes, "Equestrian World", 26, Theme.onDark, Theme.display)
			Components.label(routes, "Caderno do haras", 13, Theme.cream, Theme.strong)
		end
		for _, group in ipairs(SECTIONS) do
			if not compact then Components.label(routes, group.label, 12, Theme.cream, Theme.strong) end
			for _, screen in ipairs(group.routes) do
				local title = Model.routes[screen]
				local selected = screen == state.query.route or (screen == "horses" and state.query.route == "horse")
				Components.button(routes, "Rota_" .. screen, title, function() controller.go(screen) end,
					if selected then "active" else "secondary", if compact then math.clamp(#title * 7 + 24, 86, 179) else nil)
			end
		end
		top.Position = UDim2.fromOffset(sidebarWidth, 0)
		top.Size = UDim2.new(1, -sidebarWidth, 0, 50)
		local marker = Components.surface(top, "MarcadorModo", Theme.terracotta, 2)
		marker.Position = UDim2.fromOffset(gutter, 18)
		marker.Size = UDim2.fromOffset(4, 15)
		local tag = Components.label(top, if state.mode == "demo" then "Demonstração · dados de exemplo"
			elseif environment == "memory" then "Sessão temporária · armazenamento em memória"
			elseif environment == "test" then "Sessão conectada · DataStore de teste" else "Sessão conectada", 13,
			Theme.wood, Theme.strong, false)
		tag.Position = UDim2.fromOffset(gutter + 12, 15)
		tag.Size = UDim2.new(1, -gutter - 130, 0, 22)
		tag.AutomaticSize = Enum.AutomaticSize.None
		local close = Components.button(top, "FecharPainel", "Voltar ao HUD", controller.close, "secondary", 110, 12)
		close.AnchorPoint = Vector2.new(1, 0)
		close.Position = UDim2.new(1, -gutter, 0, 3)
		restoreSelection(shell, oldFocus)
	end

	local function shortcuts(parent: Instance, routeList: { Route }, subject: string?)
		local row = Components.scroll(parent, "Atalhos", true)
		row.Size = UDim2.new(1, 0, 0, Theme.hit + 8)
		Components.list(row, true, 8)
		for _, screen in ipairs(routeList) do
			local title = Model.routes[screen]
			Components.button(row, "Atalho_" .. screen, title, function() controller.go(screen, subject) end,
				"secondary", math.clamp(#title * 7 + 25, 100, 188))
		end
	end

	local function welcome(state: State, compact: boolean)
		local intro = Components.panel(body, "Apresentação", 14, Theme.dark)
		local gradient = Instance.new("UIGradient")
		gradient.Color = ColorSequence.new(Theme.dark, Theme.darker)
		gradient.Rotation = 28
		gradient.Parent = intro
		Components.padding(intro, if compact then 18 else 26)
		Components.label(intro, "Equestrian World", if compact then 40 else 62, Theme.onDark, Theme.display)
		local world=workspace:FindFirstChild("ValeDosMarchadores")
		local id=world and world:GetAttribute("WorldId")
		local map=if type(id)=="string" then World.get(id) else nil
		Components.label(intro,if map then map.name else "Caderno do haras",if compact then 20 else 25,Theme.cream,Theme.display)
		if world then intro.BackgroundTransparency=0.06 end
		local canPlay = state.mode == "demo" or (state.data ~= nil and state.status ~= "error"
			and state.status ~= "loading" and state.status ~= "stale")
		if state.mode == "demo" or canPlay then
			Components.label(intro, if state.mode == "demo" then "Modo demonstração · os dados são exemplos."
				else "Sessão conectada", 14, Theme.cream, Theme.strong)
		end
		if state.status == "loading" then
			Components.label(intro, "Carregando…", 15, Theme.cream)
		elseif state.status == "error" or state.status == "stale" then
			Components.label(intro, state.error or "Conexão indisponível.", 15, Theme.cream)
			Components.button(intro, "Reconectar", "Tentar novamente", controller.refresh, "secondary")
		end
		Components.button(intro, "Jogar", "Jogar", if canPlay then function() controller.start(false) end else nil, "active")
		Components.button(intro, "Continuar", "Continuar", if canPlay and state.started then function() controller.start(true) end else nil, "secondary")
		if world and canPlay then
			Components.button(intro,"Avatar","Meu personagem",function()
				controller.start(false)
				Players.LocalPlayer:SetAttribute("ValeCharacterPanel",true)
			end,"secondary")
		end
		if canPlay then
			local access = Components.panel(body, "Acesso direto", 8)
			shortcuts(access, { "horses", "inventory", "property", "territory", "worldmap" })
		end
		shortcuts(body, { "settings", "help", "credits" })
	end

	local function preferencePage(state: State, size: number)
		local prefs = state.preferences
		local accessibility = Components.panel(body, "Acessibilidade")
		showTitle(accessibility, "Acessibilidade", nil, 25)
		local function toggle(key: string, title: string, active: boolean)
			Components.button(accessibility, key, title .. (if active then " · Ativado" else " · Desativado"), function()
				controller.setPreference(key, not active)
			end, if active then "active" else "secondary")
		end
		toggle("largeText", "Texto ampliado", prefs.largeText)
		toggle("reduceMotion", "Reduzir movimento", prefs.reduceMotion)
		local sizes = Components.scroll(accessibility, "Tamanhos", true)
		sizes.Size = UDim2.new(1, 0, 0, Theme.hit + 8)
		Components.list(sizes, true, 8)
		for _, scale in ipairs({ 0.85, 1, 1.1, 1.2 }) do
			Components.button(sizes, "Escala_" .. scale, tostring(math.round(scale * 100)) .. "%", function()
				controller.setPreference("scale", scale)
			end, if scale == prefs.scale then "active" else "secondary", 66)
		end
		local audio = Components.panel(body, "Áudio")
		showTitle(audio, "Áudio", "As preferências valem nesta sessão. O jogo ainda não carrega música ou efeitos.", 25)
		local function adjustValue(parent: Instance, key: string, title: string, value: number, low: number, high: number)
			Components.label(parent, string.format("%s   %d", title, math.round(value * 100)), size, Theme.ink)
			local track = Components.surface(parent, "Faixa_" .. key, Theme.panel, 3)
			track.Size = UDim2.new(1, 0, 0, 5)
			local fill = Components.surface(track, "Valor", Theme.terracotta, 3)
			fill.Size = UDim2.fromScale((value-low)/(high-low), 1)
			local adjust = Components.scroll(parent, "Ajuste_" .. key, true)
			adjust.Size = UDim2.new(1, 0, 0, Theme.hit + 6)
			Components.list(adjust, true, 8)
			Components.button(adjust, "Diminuir_" .. key, "Diminuir", function() controller.setPreference(key, math.max(low, value - 0.1)) end, "secondary", 102)
			Components.button(adjust, "Aumentar_" .. key, "Aumentar", function() controller.setPreference(key, math.min(high, value + 0.1)) end, "secondary", 102)
		end
		local visual = Components.panel(body, "Imagem")
		showTitle(visual, "Imagem", "Ajustes aplicados nesta sessão.", 25)
		adjustValue(visual, "saturation", "Saturação", prefs.saturation, -0.5, 0.5)
		adjustValue(visual, "contrast", "Contraste", prefs.contrast, -0.5, 0.5)
		adjustValue(visual, "brightness", "Brilho", prefs.brightness, -0.5, 0.5)
		adjustValue(visual, "sun", "Intensidade do sol", prefs.sun, 0, 1)
		adjustValue(visual, "softness", "Suavidade das sombras (luz ambiente)", prefs.softness, 0, 1)
		adjustValue(audio, "volume", "Volume geral", prefs.volume, 0, 1)
		adjustValue(audio, "music", "Música", prefs.music, 0, 1)
		adjustValue(audio, "effects", "Efeitos", prefs.effects, 0, 1)
		Components.button(body, "MenuInicial", "Menu inicial", function() controller.go("welcome") end, "secondary")
	end

	local function infoPage(screen: Route, size: number)
		if screen == "help" then
			local page = Components.panel(body, "Ajuda")
			Components.field(page, { label = "Teclado e mouse", value = "Use M para abrir ou recolher o caderno. Tab e Shift+Tab percorrem as ações. Enter confirma a seleção. O mouse abre abas, filtros e cartões." }, size)
			Components.field(page, { label = "Controle", value = "Use o direcional para selecionar, A para confirmar e B para voltar. A seleção pode ser iniciada no botão Caderno do haras." }, size)
			Components.field(page, { label = "Toque", value = "Toque nos atalhos e deslize as barras horizontais. O botão Voltar ao HUD recolhe o caderno." }, size)
			Components.field(page, { label = "Primeiro passo", value = "Escolha um cavalo em Cavalos e consulte Saúde. Use as opções de pesquisa para localizar animais, itens e anúncios." }, size)
		else
			Components.message(body, "Equestrian World", "Interface original do projeto Equestrian World para Roblox. Créditos de fontes e referências estão na documentação da Etapa 12.", size)
		end
	end

	local function tools(state: State)
		local screen = state.query.route
		if screen == "trade" and state.mode == "services" then
			local controls = Components.panel(body, "Consulta de oferta")
			local code = Components.input(controls, "Oferta", "Código da oferta", state.query.subject or "")
			local function lookup()
				local entry = code.Text
				if #entry <= 80 and string.match(entry, "^[%w][%w_%-]*$") then
					controller.go("trade", entry)
				else
					code.Text = ""
					code.PlaceholderText = "Informe um código válido"
				end
			end
			Components.button(controls, "LocalizarOferta", "Consultar oferta", lookup, "primary")
			code.FocusLost:Connect(function(enter) if enter then lookup() end end)
			return
		end
		if not Model.filters[screen] then return end
		local controls = Components.panel(body, "Pesquisa e filtros", 8)
		local entry = Components.input(controls, "Pesquisa", "Pesquisar por nome ou descrição", state.query.search)
		local function run(key: string?, filter: string?, order: Model.Sort?)
			local term = entry.Text
			if #term <= 100 and utf8.len(term) ~= nil and not string.find(term, "%c") then
				controller.search(term, key, filter, order)
			else
				entry.Text = state.query.search
				entry.PlaceholderText = "Use até 100 caracteres"
			end
		end
		local function search() run(state.query.filterKey, state.query.filter, nil) end
		Components.button(controls, "Buscar", "Pesquisar", search, "secondary")
		entry.FocusLost:Connect(function(enter) if enter then search() end end)
		if state.query.filterKey then
			Components.button(controls, "LimparFiltro", "Limpar filtro · " .. (state.query.filter or ""), function() run(nil, nil, nil) end, "active")
		end
		if state.data then
			for _, facet in ipairs(state.data.options) do
				local row = Components.scroll(controls, "Filtro_" .. facet.key, true)
				row.Size = UDim2.new(1, 0, 0, Theme.hit + 6)
				Components.list(row, true, 6)
				local category = FILTER_LABEL[facet.key] or facet.key
				local title = Components.label(row, category, 13, Theme.subtle, Theme.strong, false)
				title.Size = UDim2.fromOffset(114, Theme.hit)
				title.AutomaticSize = Enum.AutomaticSize.None
				for index, value in ipairs(facet.values) do
					local active = state.query.filterKey == facet.key and state.query.filter == value
					Components.button(row, "Filtro_" .. facet.key .. "_" .. index, value,
						function() run(facet.key, value, nil) end, if active then "active" else "secondary",
						math.clamp(#value * 7 + 25, 77, 206), 13)
				end
			end
		end
		if screen == "market" then
			local row = Components.scroll(controls, "Ordem", true)
			row.Size = UDim2.new(1, 0, 0, Theme.hit + 6)
			Components.list(row, true, 6)
			for _, order in ipairs(SORTS) do
				Components.button(row, "Ordem_" .. order, SORT_LABELS[order],
					function() run(state.query.filterKey, state.query.filter, order) end,
					if state.query.sort == order then "active" else "secondary", 100, 13)
			end
		end
	end

	local function cardInto(parent: Instance, row: Card, state: State, size: number)
		local card = Components.panel(parent, "Cartao_" .. row.id, 9)
		showTitle(card, row.title, row.subtitle, 23)
		for _, value in ipairs(row.fields or {}) do Components.field(card, value, size) end
		if row.tabs then Components.tabs(card, row.tabs, size) end
		if row.activate then
			Components.button(card, "Ativar_" .. row.id, if state.active == row.id then "Abrir ficha do cavalo ativo" else "Selecionar como cavalo ativo",
				function() controller.selectHorse(row.id) end, "primary")
		end
		if row.link then
			local destination = row.link
			Components.button(card, "Detalhes_" .. row.id, if destination == "horse" then "Consultar ficha"
					elseif destination=="property" and state.query.route=="territory" then "Instalações e melhorias"
					else Model.routes[destination],
				function() controller.go(destination, row.linkSubject) end, "secondary")
		end
		if state.query.route == "horse" then
			local horseId=state.query.subject or state.active
			local world=workspace:FindFirstChild("ValeDosMarchadores")
			local found: typeof(Instance.new("Model"))?=nil
			if world and horseId then
				for _, child in ipairs(world:GetChildren()) do
					if child:IsA("Model") and child:GetAttribute("EquestrianHorseId")==horseId then found=child;break end
				end
			end
			if found then
				Components.label(card,"Modelo provisório · visualização local",13,Theme.subtle)
				ModelPreview.draw(card,found,146)
			else Components.label(card,"Visualização 3D indisponível neste local.",13,Theme.subtle) end
			shortcuts(card, HORSE_TOOLS, state.query.subject or state.active)
			if world and type(world:GetAttribute("WorldId"))=="string" and horseId then
				Components.button(card,"PlanejarTransporte","Selecionar para transporte",function() controller.go("worldmap",horseId) end,"secondary")
			end
		end
		local anyBlocked = false
		for index, action in ipairs(row.actions or {}) do
			local blocked = state.mode == "demo" or action.blocked ~= nil
			local canRun = not blocked and not state.processing and not state.retryable and state.status == "ready"
			Components.button(card, "Acao_" .. row.id .. "_" .. index, action.label,
				if canRun then function() controller.choose(row.id, index) end else nil, "secondary")
			anyBlocked = anyBlocked or blocked
		end
		if anyBlocked then
			local message = if state.mode == "demo" then "Ações do jogo indisponíveis na demonstração."
				else "Ações aguardam integração autorizada com o servidor."
			Components.label(card, message, 13, Theme.warning)
		end
	end

	local function collectionGrid(state: State, columns: number, size: number, compact: boolean)
		local data = state.data
		if not data or #data.cards == 0 then return end
		local collection = Components.surface(body, "Coleção")
		collection.Size = UDim2.new(1, 0, 0, 0)
		collection.AutomaticSize = Enum.AutomaticSize.Y
		local layout = Components.list(collection, not compact, 12)
		layout.VerticalAlignment = Enum.VerticalAlignment.Top
		local columnsToUse = if compact then columns else math.min(columns, 3)
		local area = Components.surface(collection, "Grade")
		local gridHeight = math.ceil(#data.cards / columnsToUse) * 96 - 8
		area.Size = UDim2.new(if compact then 1 else 0.59, if compact then 0 else -6, 0, gridHeight)
		local grid = Instance.new("UIGridLayout")
		grid.CellSize = UDim2.new(1 / columnsToUse, -8, 0, 88)
		grid.CellPadding = UDim2.fromOffset(8, 8)
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.Parent = area
		local detail = Components.surface(collection, "DetalheItem")
		detail.Size = UDim2.new(if compact then 1 else 0.41, if compact then 0 else -6, 0, 0)
		detail.AutomaticSize = Enum.AutomaticSize.Y
		local route = state.query.route
		local selected: Card? = nil
		for _, item in ipairs(data.cards) do if item.id == selectedTiles[route] then selected = item end end
		local selectors: { TextButton } = {}
		local function choose(row: Card)
			selectedTiles[route] = row.id
			for _, tile in ipairs(selectors) do
				local active = tile.Name == "Item_" .. row.id
				tile.BackgroundColor3 = if active then Theme.sage else Theme.paper
				tile.TextColor3 = if active then Theme.onSage else Theme.ink
			end
			clear(detail)
			cardInto(detail, row, state, size)
		end
		for index, row in ipairs(data.cards) do
			local first: Model.Field? = if row.fields then row.fields[1] else nil
			local caption = if route=="worldmap" or route=="horses" then row.subtitle
				elseif first and first.label=="Quantidade" then "×" .. first.value
				else if row.facets then row.facets.category else nil
			local title = if caption then row.title .. "\n" .. caption else row.title
			local button = Components.button(area, "Item_" .. row.id, title,
				function() choose(row) end, if row == selected then "active" else "secondary", nil, size)
			button.LayoutOrder = index
			table.insert(selectors, button)
		end
		if selected then choose(selected)
		elseif route=="worldmap" then choose(data.cards[1])
		else
			local panel = Components.panel(detail, "Seleção")
			Components.label(panel, if route=="horses" then "Selecione um cavalo." else "Selecione um item.", size, Theme.subtle)
		end
	end

	local function showPage(state: State, compact: boolean, short: boolean, gutter: number, sidebarWidth: number, columns: number)
		local screen = state.query.route
		shell.BackgroundTransparency=if screen=="welcome" and workspace:FindFirstChild("ValeDosMarchadores") then .30 else 0
		Players.LocalPlayer:SetAttribute("ValeReduceMotion",state.preferences.reduceMotion)
		local oldFocus = currentSelection(body)
		local oldPosition = body.CanvasPosition
		local stay = lastState and lastState.query.route == screen and lastState.query.subject == state.query.subject
		clear(body)
		body.CanvasPosition = if stay then oldPosition else Vector2.zero
		local navigation = state.started and screen ~= "welcome"
		local left = if navigation then sidebarWidth else 0
		local topSpace = if navigation then (if compact then 108 else 58) else (if short then 8 else 13)
		body.Position = UDim2.fromOffset(left + gutter, topSpace)
		body.Size = UDim2.new(1, -left - gutter * 2, 1, -topSpace - gutter)
		Components.padding(body, 4, 6)
		Components.list(body, false, Theme.space.md)
		local size = if state.preferences.largeText then 18 else Theme.size.body
		if screen == "welcome" then welcome(state, compact)
		else
			local head = Components.surface(body, "Cabeçalho")
			head.AutomaticSize = Enum.AutomaticSize.Y
			head.Size = UDim2.new(1, 0, 0, 0)
			Components.list(head, false, 4)
			showTitle(head, Model.routes[screen], nil, if compact then 29 else Theme.size.title)
			if not navigation then Components.button(head, "VoltarInicio", "Voltar ao início", controller.close, "secondary") end
			if screen == "settings" then preferencePage(state, size)
			elseif screen == "help" or screen == "credits" then infoPage(screen, size)
			else
				tools(state)
				if state.status == "loading" then Components.message(body, "Carregando…", nil, size)
				elseif state.status == "error" or state.status == "stale" then
					local warning = Components.message(body, if state.status == "stale" then "Dados desatualizados" else "Falha de carregamento", state.error, size)
					Components.button(warning, "Atualizar", "Tentar novamente", controller.refresh, "secondary")
				elseif state.status == "unavailable" then
					Components.message(body, "Indisponível", state.data and state.data.message, size)
					if Model.horseRoutes[screen] then shortcuts(body, {"horses"}) end
				elseif state.status == "empty" then
					Components.message(body, "Sem registros", if state.data then state.data.message else nil, size)
				end
				if state.processing then Components.message(body, "Ação em processamento", "Aguardando a confirmação do servidor.", size) end
				if state.retryable then
					local recovery = Components.message(body, "Confirmação pendente", "Consultar novamente usa o mesmo identificador de solicitação.", size)
					Components.button(recovery, "ConsultarAcao", "Consultar novamente", function() controller.retry() end, "secondary")
					Components.button(recovery, "Dispensar", "Descartar aviso", controller.clearRetry, "secondary")
				end
				local data = state.data
				if data then
					if screen=="territory" and state.query.subject~="materials" and state.status=="ready" then
						local world=workspace:FindFirstChild("ValeDosMarchadores")
						local player=Players.LocalPlayer
						local character=player.Character
						local own=if world and world:GetAttribute("WorldId")=="WORLD_HOME" and character
							then character:GetPivot().Position else nil
						TerritoryMap.draw(body,data.cards,state.query.subject,own,function(id) controller.go("territory",id) end)
						if state.query.subject then
							Components.button(body,"AllPlots","Ver todos os terrenos",function() controller.go("territory") end,"secondary")
						end
					end
					if #data.summary > 0 then
						local overview = Components.panel(body, "Resumo", 10, Theme.panel)
						for _, item in ipairs(data.summary) do Components.field(overview, item, size) end
					end
					if screen == "inventory" or screen == "horses" or screen == "worldmap" then
						collectionGrid(state, if screen=="worldmap" then math.min(3,columns) else columns, size, compact)
					else for _, row in ipairs(data.cards) do cardInto(body, row, state, size) end end
					if data.pages > 1 then
						local pager = Components.scroll(body, "Paginação", true)
						pager.Size = UDim2.new(1, 0, 0, Theme.hit + 7)
						Components.list(pager, true, 10)
						Components.button(pager, "Anterior", "Anterior",
							if data.page > 1 then function() controller.page(data.page - 1) end else nil, "secondary", 90)
						Components.button(pager, "Próxima", "Próxima",
							if data.page < data.pages then function() controller.page(data.page + 1) end else nil, "secondary", 90)
						local count = Components.label(pager, string.format("%d de %d", data.page, data.pages), size, Theme.subtle)
						count.AutomaticSize = Enum.AutomaticSize.None
						count.Size = UDim2.fromOffset(85, Theme.hit)
					end
				end
			end
		end
		restoreSelection(body, oldFocus)
	end

	local function renderNotice(state: State)
		local chunks: { string } = {}
		for _, note in ipairs(state.notifications) do table.insert(chunks, note.code .. "_" .. note.count) end
		local key = table.concat(chunks, ":")
		if key == lastNotice then return end
		lastNotice = key
		clear(alertDock)
		alertDock.Position = UDim2.new(1, -12, 1, -12)
		alertDock.Size = UDim2.new(1, -24, 0, 0)
		local maxWidth = Instance.new("UISizeConstraint")
		maxWidth.MaxSize = Vector2.new(320, 420)
		maxWidth.Parent = alertDock
		Components.list(alertDock, false, 6)
		for _, note in ipairs(state.notifications) do
			local caption = if note.tone == "error" then "Erro" elseif note.tone == "warning" then "Aviso" else "Confirmado"
			local card = Components.message(alertDock, caption .. (if note.count > 1 then " · " .. note.count else ""), note.message, 13)
			Components.button(card, "Dispensar_" .. note.code, "Dispensar", function() controller.dismiss(note.code) end, "secondary", nil, 13)
		end
	end

	local function renderModal(state: State)
		local selected = state.modal
		if modalAction == selected then return end
		local hadModal = modalAction ~= nil
		modalAction = selected
		modal.Visible = selected ~= nil
		if not selected then
			if hadModal and useGamepad() then restoreSelection(body, nil, true) end
			return
		end
		clear(dialog)
		local box = Components.message(dialog, selected.label, selected.confirmation, 15)
		Components.button(box, "Confirmar", "Confirmar", function() controller.confirm(true) end, "primary")
		local back = Components.button(box, "Voltar", "Voltar", function() controller.confirm(false) end, "secondary")
		if useGamepad() then GuiService.SelectedObject = back end
	end

	local function render()
		if disposed then return end
		local state = controller.state()
		local prefs = state.preferences
		local player = Players.LocalPlayer
		player:SetAttribute("ValeSaturation", prefs.saturation)
		player:SetAttribute("ValeContrast", prefs.contrast)
		player:SetAttribute("ValeBrightness", prefs.brightness)
		player:SetAttribute("ValeSunStrength", prefs.sun)
		player:SetAttribute("ValeShadowSoftness", prefs.softness)
		player:SetAttribute("ValeMasterVolume", prefs.volume)
		player:SetAttribute("ValeEffectsVolume", prefs.effects)
		local dims = gui.AbsoluteSize
		local scale = if UserInputService.TouchEnabled then math.max(1, state.preferences.scale) else state.preferences.scale
		local layout = Model.layout(math.max(1, dims.X), math.max(1, dims.Y), scale)
		local layoutKey = tostring(layout.compact) .. ":" .. layout.columns .. ":" .. scale .. ":" .. tostring(layout.short)
		local settingsKey = tostring(state.preferences.largeText) .. ":" .. tostring(state.preferences.reduceMotion) .. ":"
			.. state.preferences.volume .. ":" .. state.preferences.music .. ":" .. state.preferences.effects .. ":"
			.. prefs.saturation .. ":" .. prefs.contrast .. ":" .. prefs.brightness .. ":" .. prefs.sun .. ":" .. prefs.softness
		local query = state.query
		local panelKey = table.concat({query.route, query.subject or "", query.search, query.filterKey or "", query.filter or "",
			query.sort, tostring(query.page), tostring(state.processing), tostring(state.retryable), tostring(state.started), settingsKey}, ":")
		shell.Visible, hud.Visible = state.panel, not state.panel
		shellScale.Scale = scale
		shell.Size = UDim2.fromScale(1 / scale, 1 / scale)
		local previous = lastState
		if state.panel then
			renderNavigation(state, layout.compact, layout.gutter, layout.sidebar)
			if not previous or panelKey ~= lastPanelKey or layoutKey ~= lastLayout or state.data ~= previous.data or state.status ~= previous.status then
				local gridColumns = if layout.compact then layout.columns else math.max(2, layout.columns)
				showPage(state, layout.compact, layout.short, layout.gutter, layout.sidebar, gridColumns)
			end
		else renderHud(state, layout.compact) end
		renderNotice(state)
		renderModal(state)
		lastState, lastLayout, lastPanelKey = state, layoutKey, panelKey
	end

	local function keyboardFocus(root: GuiObject, backward: boolean)
		local buttons: { GuiButton } = {}
		for _, item in ipairs(root:GetDescendants()) do
			if item:IsA("GuiButton") and item.Selectable and item.Interactable and item.Visible then
				local ancestor = item.Parent
				local visible = true
				while ancestor and ancestor ~= root do
					if ancestor:IsA("GuiObject") and not ancestor.Visible then visible = false; break end
					ancestor = ancestor.Parent
				end
				if visible then table.insert(buttons, item) end
			end
		end
		if #buttons == 0 then return end
		local active = GuiService.SelectedObject
		local index = if active and active:IsA("GuiButton") then table.find(buttons, active) else nil
		local target = if index then ((index - 1 + (if backward then -1 else 1)) % #buttons) + 1
			else (if backward then #buttons else 1)
		GuiService.SelectedObject = buttons[target]
	end

	modal.Visible = false
	modal.SelectionGroup = true
	modal.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
	modal.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
	modal.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
	modal.SelectionBehaviorRight = Enum.SelectionBehavior.Stop
	local unobserve = controller.observe(render)
	if subscribe then subscribe(controller.refresh) end
	bind(gui:GetPropertyChangedSignal("AbsoluteSize"), render)
	bind(Players.LocalPlayer:GetAttributeChangedSignal("EstateEditorRevision"),function()
		if (lastState and lastState.started) then controller.close() end
	end)
	bind(UserInputService.LastInputTypeChanged, function()
		if not useGamepad() then return end
		local state = controller.state()
		if state.modal then restoreSelection(dialog, "Voltar", true)
		elseif state.panel then restoreSelection(shell, "Jogar", true)
		else restoreSelection(hud, "AbrirMenu", true) end
	end)
	bind(UserInputService.InputBegan, function(input: InputObject, processed: boolean)
		if processed or UserInputService:GetFocusedTextBox() then return end
		local state = controller.state()
		if input.KeyCode == Enum.KeyCode.M then
			if state.modal then return end
			if state.panel then controller.close() else controller.open() end
		elseif input.KeyCode == Enum.KeyCode.Tab then
			local backwards = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
			keyboardFocus(if state.modal then dialog elseif state.panel then shell else hud, backwards)
		elseif input.KeyCode == Enum.KeyCode.Return then
			local selected = GuiService.SelectedObject
			local root = if state.modal then dialog elseif state.panel then shell else hud
			if selected and selected:IsA("GuiButton") and selected:IsDescendantOf(root) then Components.activate(selected) end
		elseif input.KeyCode == Enum.KeyCode.ButtonB then
			if state.modal then controller.confirm(false)
			elseif state.panel then controller.close()
			else controller.open() end
		end
	end)

	local function clean()
		if disposed then return end
		disposed = true
		local selected = GuiService.SelectedObject
		if selected and selected:IsDescendantOf(gui) then GuiService.SelectedObject = nil end
		unobserve()
		controller.destroy()
		for _, connection in ipairs(connections) do connection:Disconnect() end
		table.clear(connections)
	end
	bind(gui.Destroying, clean)
	controller.go("welcome")
	return function()
		clean()
		gui:Destroy()
	end, function(route: Route, subject: string?) controller.go(route,subject) end
end

return table.freeze({ create = create })
