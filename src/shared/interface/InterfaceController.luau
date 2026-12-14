--!strict

local Model = require("./InterfaceModel")
type Route = Model.Route
type Mode = Model.Mode
type Status = Model.Status
type Query = Model.Query
type Intent = Model.Intent
type Action = Model.Action
type View = Model.View
type Hud = Model.Hud
type Sort = Model.Sort
type Card = Model.Card
type Plain = { [string]: unknown }

export type Adapter = {
	read mode: Mode,
	read read: (Query, (unknown, string?) -> ()) -> (() -> ())?,
	read act: ((Intent, (unknown, string?) -> ()) -> (() -> ())?)?,
}
export type NoticeKind = "purchase" | "sale" | "birth" | "training_complete" | "health" | "competition"
	| "award" | "capacity"
type Notice = { code: string, message: string, tone: "success" | "warning" | "error", count: number }
type Pending = { value: Intent, action: Action, generation: number, attempt: number }
export type Preferences = { scale: number, largeText: boolean, reduceMotion: boolean, volume: number, music: number, effects: number, saturation: number, contrast: number, brightness: number, sun: number, softness: number }

export type State = {
	query: Query, status: Status, data: View?, hud: Hud?, active: string?, error: string?, modal: Action?,
	processing: boolean, retryable: boolean, notifications: { Notice }, preferences: Preferences,
	started: boolean, panel: boolean, mode: Mode,
}

local MESSAGES: { [string]: string } = {
	load_failed = "Não foi possível carregar esta área.", timeout = "O servidor demorou a responder.",
	invalid_data = "Os dados recebidos não puderam ser exibidos.", stale = "Há uma versão mais recente. Atualize os dados.",
	server_start_failed = "O servidor do jogo falhou ao iniciar. Consulte o Output do servidor.",
	disconnected = "Conexão indisponível. Tente novamente.", unavailable = "Ação indisponível nesta sessão.",
	insufficient_funds = "Saldo insuficiente.", listing_changed = "O anúncio mudou. Confira os dados atualizados.",
	not_owner = "Você não tem permissão para usar este cavalo.", blocked = "O servidor recusou a ação.",
	demo = "O modo demonstração não altera dados do jogo.", done = "Ação confirmada.",
	unknown_result = "A confirmação não chegou. Consulte novamente usando a mesma solicitação.",
	awaiting_save = "Ação registrada nesta sessão. Salvamento pendente.",
	rate_limited = "Aguarde antes de enviar outra solicitação.",
	receipt_capacity = "Este perfil atingiu o limite de ações da sessão de teste.",
	profile_loading = "O perfil ainda está sendo carregado ou salvo.",
	profile_locked = "O mundo já tem uma sessão de escrita. Aguarde a liberação para tentar novamente.",
	profile_failed = "O perfil não pôde ser carregado com segurança. O progresso salvo foi preservado.",
	purchase = "Compra concluída.", sale = "Venda concluída.", birth = "Nascimento registrado no haras.",
	training_complete = "Sessão de treinamento concluída.", health = "Há um cavalo que precisa de cuidado.",
	competition = "Confira a atualização da competição.", award = "Premiação recebida.",
	capacity = "Não há capacidade para esta operação.",
}

local RETRY_LATER: { [string]: boolean } = {
	profile_loading = true, profile_locked = true, unavailable = true, rate_limited = true,
}

local DOMAIN_NOTICES: { [NoticeKind]: "success" | "warning" } = {
	purchase = "success", sale = "success", birth = "success", training_complete = "success", health = "warning",
	competition = "warning", award = "success", capacity = "warning",
}

local function new(adapter: Adapter, nextId: () -> string)
	local mode = adapter.mode
	assert(mode == "demo" or mode == "services", "adaptador inválido")
	local current: Query = Model.query({ route = "welcome" })
	local state: Status = "empty"
	local view: View? = nil
	local lastHud: Hud? = nil
	local lastHudRevision = -1
	local activeId: string? = nil
	local started, panel = false, true
	local lastRoute: Route = "horses"
	local confirmation: Action? = nil
	local pending: Pending? = nil
	local retry: Pending? = nil
	local errorCode: string? = nil
	local noticeList: { Notice } = {}
	local listeners: { [number]: () -> () } = {}
	local nextListener = 0
	local generation, readTicket, attempt = 0, 0, 0
	local revision = -1
	local destroyed = false
	local cancelRead: (() -> ())? = nil
	local cancelAction: (() -> ())? = nil
	local preferences: Preferences = {
		scale = 1, largeText = false, reduceMotion = false, volume = 1, music = 0.65, effects = 0.8,
		saturation = 0, contrast = 0, brightness = 0, sun = 0.5, softness = 0.5,
	}

	local function emit()
		for _, callback in pairs(listeners) do callback() end
	end

	local function notify(code: string, tone: "success" | "warning" | "error")
		local message = MESSAGES[code] or MESSAGES.blocked
		for index, notice in ipairs(noticeList) do
			if notice.code == code then
				table.remove(noticeList, index)
				table.insert(noticeList, 1, { code = code, message = message, tone = tone, count = notice.count + 1 })
				return
			end
		end
		table.insert(noticeList, 1, { code = code, message = message, tone = tone, count = 1 })
		if #noticeList > 3 then table.remove(noticeList) end
	end

	local function abandonRead()
		readTicket += 1
		local cancel = cancelRead
		cancelRead = nil
		if cancel then cancel() end
	end

	local function read(keep: boolean)
		abandonRead()
		local token = readTicket
		local request = table.clone(current)
		state, errorCode = "loading", nil
		if not keep then view = nil end
		emit()
		local finished = false
		local function delivered(raw: unknown, failure: string?)
			if destroyed or token ~= readTicket or finished then return end
			finished, cancelRead = true, nil
			local ok, result = pcall(Model.response, raw, request.route, mode)
			if failure or not ok then
				state = if view then "stale" else "error"
				errorCode = if failure and MESSAGES[failure] then failure else (if failure then "load_failed" else "invalid_data")
			elseif result.revision < revision then
				state, errorCode = "stale", "stale"
			else
				view, state, revision = result, result.status, result.revision
				if result.hud and result.revision >= lastHudRevision then
					lastHud, lastHudRevision = result.hud, result.revision
					if activeId and result.hud.active ~= activeId then activeId = nil end
				end
			end
			emit()
		end
		local ok, cancel = pcall(adapter.read, request, delivered)
		if not ok then delivered(nil, "load_failed")
		elseif not finished and not destroyed and token == readTicket then cancelRead = cancel end
	end

	local function go(target: Route, subject: string?)
		if destroyed then return end
		local chosen = if Model.horseRoutes[target] then subject or activeId else subject
		local nextQuery = Model.query({ route = target, subject = chosen, active = activeId })
		generation += 1
		confirmation = nil
		current, revision = nextQuery, -1
		if target ~= "welcome" and target ~= "hud" and target ~= "settings" and target ~= "help" and target ~= "credits" then
			lastRoute = target
		end
		panel = target ~= "hud"
		read(false)
	end

	local function start(resume: boolean?)
		if destroyed then return end
		local target: Route = if resume and started then lastRoute else "hud"
		started = true
		go(target)
	end

	local function search(term: string, key: string?, value: string?, order: Sort?)
		if destroyed then return end
		current = Model.query({ route = current.route, subject = current.subject, active = activeId, search = term,
			filterKey = key, filter = value, sort = order or current.sort })
		confirmation = nil
		read(true)
	end

	local function page(index: number)
		local data = view
		if destroyed or not data or state == "loading" then return end
		current.page = Model.number(index, 1, data.pages, true)
		confirmation = nil
		read(true)
	end

	local function findCard(idForCard: string): Card?
		if not view or (state ~= "ready" and state ~= "empty") then return nil end
		for _, item in ipairs(view.cards) do if item.id == idForCard then return item end end
		return nil
	end

	local function selectHorse(cardId: string): boolean
		local item = findCard(cardId)
		if not item or not item.activate or current.route ~= "horses" or destroyed then return false end
		activeId = item.id
		go("horse", item.id)
		return true
	end

	local function send(action: Action, saved: Intent?): boolean
		local request = adapter.act
		if destroyed or pending or mode ~= "services" or not request then return false end
		local value = saved or Model.intent({
			kind = action.kind, target = action.target, reference = action.reference,
			version = action.version, requestId = nextId(),
		})
		attempt += 1
		local token = attempt
		pending = { value = value, action = action, generation = generation, attempt = token }
		retry, confirmation = nil, nil
		emit()

		local function answer(raw: unknown, failure: string?)
			local sent = pending
			if destroyed or not sent or sent.attempt ~= token then return end
			local result = if type(raw) == "table" and getmetatable(raw) == nil then raw :: Plain else nil
			-- Keep the original request ID when delivery was uncertain.
			if failure or not result or result.requestId ~= value.requestId or type(result.ok) ~= "boolean" then
				retry = sent
				notify("unknown_result", "warning")
			elseif result.ok then
				notify(if result.pending == true then "awaiting_save" else "done", if result.pending == true then "warning" else "success")
			else
				local code = result.code
				-- This denial only describes the retry. The original request may still have committed.
				if saved and type(code) == "string" and RETRY_LATER[code] then retry = sent end
				notify(if type(code) == "string" and MESSAGES[code] then code else "blocked", "error")
			end
			pending, cancelAction = nil, nil
			if sent.generation == generation then read(true) else emit() end
		end

		local ok, cancel = pcall(request, value, answer)
		if not ok then answer(nil, "disconnected")
		elseif pending and pending.attempt == token and not destroyed then cancelAction = cancel end
		return true
	end

	local function choose(cardId: string, index: number): boolean
		if destroyed or pending or confirmation or retry then return false end
		local item = findCard(cardId)
		local action = if item and item.actions then item.actions[index] else nil
		if not action or action.blocked or mode == "demo" or not adapter.act then
			notify(if mode == "demo" then "demo" else "unavailable", "warning")
			emit()
			return false
		end
		if action.confirmation then
			confirmation = action
			emit()
			return true
		end
		return send(action)
	end

	local function confirm(accepted: boolean): boolean
		local action = confirmation
		if not action or destroyed then return false end
		confirmation = nil
		if accepted then return send(action) end
		emit()
		return false
	end

	local function observe(callback: () -> ()): () -> ()
		if destroyed then return function() end end
		nextListener += 1
		local key = nextListener
		listeners[key] = callback
		return function() listeners[key] = nil end
	end

	local function setPreference(key: string, value: unknown)
		if destroyed then return end
		if key == "scale" then preferences.scale = Model.number(value, 0.85, 1.2)
		elseif key == "volume" then preferences.volume = Model.number(value, 0, 1)
		elseif key == "music" then preferences.music = Model.number(value, 0, 1)
		elseif key == "effects" then preferences.effects = Model.number(value, 0, 1)
		elseif key == "saturation" then preferences.saturation = Model.number(value, -0.5, 0.5)
	elseif key == "contrast" then preferences.contrast = Model.number(value, -0.5, 0.5)
	elseif key == "brightness" then preferences.brightness = Model.number(value, -0.5, 0.5)
	elseif key == "sun" then preferences.sun = Model.number(value, 0, 1)
	elseif key == "softness" then preferences.softness = Model.number(value, 0, 1)
	elseif key == "largeText" then assert(type(value) == "boolean"); preferences.largeText = value
		elseif key == "reduceMotion" then assert(type(value) == "boolean"); preferences.reduceMotion = value
		else error("preferência desconhecida") end
		emit()
	end

	local function destroy()
		if destroyed then return end
		destroyed = true
		abandonRead()
		local cancel = cancelAction
		cancelAction = nil
		if cancel then cancel() end
		table.clear(listeners)
		pending, confirmation, retry, view, lastHud = nil, nil, nil, nil, nil
		table.clear(noticeList)
	end

	return table.freeze({
		go = go, open = function() go(lastRoute) end, close = function() go(if started then "hud" else "welcome") end,
		start = start, refresh = function() if not destroyed then read(true) end end, search = search, page = page,
		selectHorse = selectHorse, choose = choose, confirm = confirm, setPreference = setPreference,
		retry = function(): boolean
			local last = retry
			return last ~= nil and send(last.action, last.value)
		end,
		clearRetry = function()
			retry = nil
			emit()
		end,
		receiveNotice = function(kind: NoticeKind)
			if destroyed or mode ~= "services" then return end
			local tone = DOMAIN_NOTICES[kind]
			if tone then
				notify(kind, tone)
				emit()
			end
		end,
		observe = observe, destroy = destroy,
		dismiss = function(code: string)
			for index, notice in ipairs(noticeList) do
				if notice.code == code then table.remove(noticeList, index); emit(); return end
			end
		end,
		state = function(): State
			return { query = table.clone(current), status = state, data = view, hud = lastHud, active = activeId,
				error = if errorCode then MESSAGES[errorCode] else nil, modal = confirmation, processing = pending ~= nil,
				retryable = retry ~= nil, notifications = table.clone(noticeList), preferences = table.clone(preferences),
				started = started, panel = panel, mode = mode }
		end,
	})
end

return table.freeze({ new = new })
