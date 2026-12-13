--!strict

local Shared = game:GetService("ReplicatedStorage").EquestrianShared
local Model = require(Shared.interface.InterfaceModel)
local Breeds = require(Shared.catalog.BreedCatalog)
local Items = require(Shared.catalog.ItemCatalog)
local Registry = require(script.Parent.Parent.horses.HorseRegistryService)
local Care = require(script.Parent.Parent.care.HorseCareService)
local Inventory = require(script.Parent.Parent.inventory.InventoryService)
local Economy = require(script.Parent.Parent.economy.EconomyService)
local Breeding = require(script.Parent.Parent.breeding.BreedingService)
local Training = require(script.Parent.Parent.training.TrainingService)
local Property = require(script.Parent.Parent.properties.PropertyService)

type Horse = typeof(Registry.list(1)[1])
type Field = Model.Field
type Card = Model.Card
type Dataset = Model.Dataset
type Action = Model.Action
type OwnerView = Model.Actor
type Encounter = {
	read id: string, read region: string, read behavior: string, read status: string,
	read fear: number?, read trust: number?, read progress: number?, read lease: number?,
	read canObserve: boolean, read canApproach: boolean, read canCancel: boolean, read requirement: string?,
}
export type Event = {
	read id: string, read name: string, read discipline: string, read category: string, read phase: string,
	read fee: number, read enrolled: number, read maximum: number, read starts: number, read requirement: string?,
	read canEnter: boolean, read canWithdraw: boolean, read results: { Field }?,
}
type Options = {
	read diagnose: ((string, unknown) -> ())?,
	read localHorseMarket: boolean?,
	read careerRead: ((number) -> Dataset)?,
	read staffRead: ((number, Model.Route)->Dataset)?,
	read universeRead: ((number, Model.Query)->Dataset)?,
	read locationFor: ((string)->string)?,
	read pilot: boolean?, read captureEnabled: boolean?,
	read encounterFor: ((number, string?) -> Encounter?)?,
	read eventsFor: ((number, string?) -> { Event })?,
	read sportsForHorse: ((number, string) -> { Field })?,
	read championshipsFor: ((number) -> { Card })?,
	read revisionFor: ((number) -> number?)?,
	read visualFor: ((number, string) -> { Field })?,
	read storage: ("memory" | "test")?,
	read allowsAction: ((number, Action) -> boolean)?,
}

local LABELS: { [string]: string } = {
	mare = "Égua", stallion = "Garanhão", adult = "Adulto", young = "Jovem", senior = "Sênior",
	foal = "Potro", newborn = "Recém-nascido", prepubertal = "Imatura", pregnant = "Em gestação",
	due = "Parto previsto", receptive = "Receptiva", cycling = "Fora da janela receptiva",
	recovering = "Em recuperação", saddle = "Sela", bridle = "Cabeçada e rédeas", halter = "Cabresto",
	saddle_pad = "Manta", head = "Proteção da cabeça", feet = "Calçado", speed = "Velocidade", agility = "Agilidade", endurance = "Resistência",
	marchaPicada = "Marcha picada", marchaBatida = "Marcha batida", conformation = "Conformação", bone = "Estrutura",
	horse_equipment = "Equipamento equino", rider_equipment = "Equipamento do cavaleiro", open = "Aberta",
	food = "Alimentos", care = "Cuidados", materials = "Materiais", tools = "Ferramentas",
}

local function word(value: string): string return LABELS[value] or string.gsub(value, "_", " ") end
local function field(label: string, value: string | number): Field return { label = label, value = tostring(value) } end
local function date(at: number): string return os.date("!%d/%m/%Y %H:%M UTC", at) end
local function breed(horse: Horse): string
	local rule = Breeds.get(horse.profile.breedId)
	return if rule then rule.name else word(horse.profile.breedId)
end

local function action(kind: Model.ActionKind, target: string, label: string, reference: string?, version: number?, confirm: string?): Action
	return { kind = kind, target = target, reference = reference, version = version, label = label,
		confirmation = confirm, blocked = "Aguarda conexão autorizada aos serviços." }
end

local function unavailable(message: string): Dataset return { unavailable = message } end
local function horseRequired(): Dataset return unavailable("Selecione um cavalo do seu plantel para abrir esta área.") end

local function getHorse(owner: number, id: string?): Horse?
	return if id then Registry.get(owner, id) else nil
end

local function careFor(owner: number, id: string)
	return if Care.getBodyCondition(owner, id) ~= nil then Care.get(owner, id) else nil
end

local function hud(actor: OwnerView, active: string?): Model.Hud
	local horse = getHorse(actor.userId, active)
	local vitals = if horse then horse.state else nil
	return {
		player = actor.displayName, balance = if Economy.hasWallet(actor.userId) then Economy.balance(actor.userId) else nil,
		active = if horse then horse.id else nil, name = if horse then horse.profile.name else nil,
		health = if vitals then vitals.health else nil, energy = if vitals then vitals.energy else nil,
		trust = if vitals then vitals.trust else nil,
		activity = if horse and Training.isActive(actor.userId, horse.id) then "Sessão de treinamento ativa" else nil,
		interaction = if not horse then "Selecione um cavalo no plantel" else nil,
	}
end

local function horses(owner: number, options: Options): Dataset
	local cards: { Card } = {}
	for _, horse in ipairs(Registry.list(owner)) do
		local id = horse.id
		local growth, profile = Breeding.growth(owner, id), horse.profile
		local trained = if careFor(owner, id) then Training.projection(owner, id) else nil
		local busy = trained ~= nil and trained.active ~= nil
		local specialty, score = "Geral", 0
		if trained then
			for key, value in pairs(trained.specialties) do
				if value > score or (value > 0 and value == score and word(key) < specialty) then
					specialty, score = word(key), value
				end
			end
		end
		local availability = if busy then "Em treinamento" elseif not growth.canTrain then "Indisponível para treino" else "Disponível"
		table.insert(cards, { id = id, title = profile.name, subtitle = breed(horse) .. " · " .. word(profile.sex),
			fields = { field("Idade", word(growth.stage)), field("Especialização", specialty), field("Disponibilidade", availability) },
			facets = { breed = breed(horse), sex = word(profile.sex), age = word(growth.stage), specialty = specialty, availability = availability, location = if options.locationFor then options.locationFor(horse.id) else "Indisponível" },
			link = "horse" :: Model.Route, linkSubject = id, activate = true })
	end
	return { cards = cards, empty = "Seu plantel ainda está vazio." }
end

local function horseProfile(owner: OwnerView, horse: Horse, options: Options): Dataset
	local p, v = horse.profile, horse.state
	local growth = Breeding.growth(owner.userId, horse.id)
	local trained = if careFor(owner.userId, horse.id) then Training.projection(owner.userId, horse.id) else nil
	local specialties: { Field } = {}
	if trained then
		for key, value in pairs(trained.specialties) do table.insert(specialties, Model.meter(word(key), value)) end
		table.sort(specialties, function(a: Field, b: Field) return a.label < b.label end)
	end
	local origin = if horse.captureOrigin then "Domesticação · " .. word(horse.captureOrigin.region)
		elseif horse.birthId then "Nascimento registrado" else "Registro inicial"
	local history = if options.sportsForHorse then options.sportsForHorse(owner.userId, horse.id)
		else { field("Histórico esportivo", "Serviço de competições indisponível.") }
	return { cards = { {
		id = horse.id, title = p.name, subtitle = breed(horse) .. " · " .. word(p.sex),
		tabs = {
			{ title = "Perfil", fields = { field("Identidade", horse.id), field("Proprietário", owner.displayName),
				field("Idade", string.format("%d dias · %s", math.floor(growth.ageSeconds / 86400), word(growth.stage))),
				field("Pelagem", word(p.coatId)), field("Altura", tostring(growth.heightCm) .. " cm"),
				field("Peso", tostring(growth.weightKg) .. " kg"), field("Temperamento", word(p.temperamentId)),
				field("Origem", origin) } },
			{ title = "Desempenho", fields = { Model.meter("Saúde", v.health), Model.meter("Energia", v.energy),
				Model.meter("Confiança", v.trust), field("Experiência", v.experience),
				field("Nível", if trained then tostring(trained.progress.level) else "Indisponível"),
				Model.meter("Velocidade", p.attributes.speed), Model.meter("Resistência", p.attributes.endurance),
				Model.meter("Agilidade", p.attributes.agility) } },
			{ title = "Especializações", fields = specialties }, { title = "Histórico", fields = history },
			{ title = "Aparência", fields = if options.visualFor then options.visualFor(owner.userId, horse.id) else {} },
		},
	} } }
end

local function health(owner: number, horse: Horse): Dataset
	local care = careFor(owner, horse.id)
	if not care then return unavailable("Os dados de cuidado ainda não foram inicializados para este cavalo.") end
	local n, id = care.state.needs, horse.id
	local conditions, history = {}, {}
	for key, value in pairs(care.state.conditions) do
		if value then table.insert(conditions, field(word(key), if value.recovering then "Em recuperação" else "Requer acompanhamento")) end
	end
	for i = #care.state.history, 1, -1 do
		local entry = care.state.history[i]
		table.insert(history, field(word(entry.action), date(entry.at)))
	end
	return { cards = { { id = id, title = horse.profile.name, subtitle = "Cuidados do plantel",
		fields = { Model.meter("Saúde", care.vitals.health), Model.meter("Saciedade", n.satiety), Model.meter("Hidratação", n.hydration),
			Model.meter("Higiene", n.hygiene), Model.meter("Energia", care.vitals.energy), Model.meter("Fadiga", n.fatigue),
			Model.meter("Estresse", n.stress), Model.meter("Condição corporal", n.bodyCondition) },
		tabs = { { title = "Condições", fields = conditions }, { title = "Histórico", fields = history } },
		actions = { action("feed", id, "Oferecer feno", "feno", nil, "Usar uma porção de feno?"),
			action("water", id, "Oferecer água", "porcao_agua"), action("groom", id, "Escovar", "escova_macia"),
			action("rest", id, "Descansar") },
	} } }
end

local function inventory(owner: number, horse: Horse?): Dataset
	if not Inventory.hasInventory(owner) then return unavailable("Seu inventário ainda não está disponível.") end
	local bag = Inventory.list(owner)
	local summed: { [string]: number } = {}
	for _, stack in ipairs(bag.stacks) do summed[stack.itemId] = (summed[stack.itemId] or 0) + stack.quantity end
	local cards: { Card } = {}
	for item, total in pairs(summed) do
		local rule = Items.get(item)
		if rule then
			table.insert(cards, { id = item, title = rule.name, subtitle = rule.description,
				fields = { field("Quantidade", total), field("Tipo", "Pilha") },
				facets = { kind = "Pilha", category = word(rule.category) },
				actions = { action("use_item", item, "Usar uma unidade", if horse then horse.id else nil),
					action("store", item, "Guardar uma unidade", nil, nil, "Transferir uma unidade ao estoque do haras?") } })
		end
	end
	for _, entry in ipairs(bag.individuals) do
		local rule = Items.get(entry.itemId)
		if rule then
			local controls: { Action } = { action("store", entry.id, "Guardar item", nil, nil, "Transferir esta instância ao haras?") }
			if rule.equipment and (rule.equipment.target == "rider" or horse) then
				table.insert(controls, action("equip", entry.id, "Equipar", if rule.equipment.target == "horse" and horse then horse.id else nil))
			end
			table.insert(cards, { id = entry.id, title = rule.name, subtitle = rule.description,
				fields = { field("Tipo", "Individual"), field("Durabilidade", entry.durability or "Sem desgaste registrado") },
				facets = { kind = "Individual", category = word(rule.category) }, actions = controls })
		end
	end
	table.sort(cards, function(a: Card, b: Card) return if a.title == b.title then a.id < b.id else a.title < b.title end)
	return { cards = cards, summary = { field("Espaço utilizado", string.format("%d de %d posições",
		#bag.stacks + #bag.individuals, Inventory.snapshot(owner).capacity)) }, empty = "Não há itens na bolsa." }
end

local function gear(owner: number, horse: Horse?): Dataset
	if not Inventory.hasInventory(owner) then return unavailable("Seu inventário ainda não está disponível.") end
	local cards: { Card } = {}
	local equine = if horse then Inventory.getHorseEquipment(owner, horse.id) else {}
	local rider = Inventory.getPlayerEquipment(owner)
	local function slot(key: string, equineSlot: boolean)
		local item = if equineSlot then equine[key] else rider[key]
		local rule = if item then Items.get(item.itemId) else nil
		local target = if equineSlot and horse then horse.id else nil
		table.insert(cards, { id = key, title = word(key),
			subtitle = if equineSlot then (if horse then horse.profile.name else "Selecione um cavalo") else "Cavaleiro",
			fields = { field("Ocupação", if rule then rule.name else "Livre"),
				field("Compatibilidade", if rule and rule.equipment and rule.equipment.breedId then word(rule.equipment.breedId)
					else (if equineSlot then "Equipamento equino reconhecido pelo catálogo" else "Equipamento do cavaleiro")) },
			actions = if item then { action("unequip", item.id, "Desequipar", target) } else {},
		})
	end
	for _, key in ipairs({ "saddle", "bridle", "halter", "saddle_pad" }) do slot(key, true) end
	for _, key in ipairs({ "head", "feet" }) do slot(key, false) end
	return { cards = cards }
end

local function market(owner: number, active: Horse?, vendor: string?, enabled: boolean?): Dataset
	local cards: { Card } = {}
	local wallet = Economy.hasWallet(owner)
	if active and wallet and (not vendor or (vendor == "horses" and enabled)) then
		local estimated, price = pcall(Economy.estimateHorse, owner, active.id)
		if estimated then
			table.insert(cards, { id = "personal_listing", title = active.profile.name, subtitle = "Seu cavalo ativo",
				fields = { field("Avaliação sugerida", Model.currency(price)) },
				facets = { kind = "Plantel", category = breed(active) },
				actions = { action("list_horse", active.id, if enabled then "Anunciar" else "Preparar anúncio",
					if enabled then tostring(price) else nil, nil,
					if enabled then "Anunciar por " .. Model.currency(price) .. "?" else "Consultar as condições de anúncio?") },
			})
		end
	end
	for _, listing in ipairs(if vendor and (vendor ~= "horses" or not enabled) then {} else Economy.listings()) do
		local horse = Registry.find(listing.horseId)
		if horse then
			local own = listing.seller == owner
			table.insert(cards, { id = listing.id, title = horse.profile.name, subtitle = breed(horse) .. " · Anúncio de cavalo",
				price = listing.price, facets = { kind = "Cavalo", category = breed(horse) },
				fields = { field("Preço anunciado", Model.currency(listing.price)), field("Valor estimado", Model.currency(listing.estimate)) },
				actions = { if own then action("cancel_listing", listing.id, "Cancelar anúncio", nil, nil, "Retirar este cavalo do mercado?")
					else action("buy_horse", listing.id, "Solicitar compra", if enabled then tostring(listing.price) else nil, nil, "Comprar por " .. Model.currency(listing.price) .. "?") } })
		end
	end
	for _, rule in ipairs(Items.list()) do
		if wallet and (not vendor or (vendor=="food" and rule.category=="food")
			or (vendor=="care" and rule.category=="care")
			or (vendor=="gear" and rule.category~="food" and rule.category~="care")) then
			local priced, quote = pcall(Economy.quote, rule.id)
			if priced then
				table.insert(cards, { id = rule.id, title = rule.name, subtitle = rule.description, price = quote.buy,
					facets = { kind = "Loja", category = word(rule.category) },
					fields = { field("Compra", Model.currency(quote.buy)), field("Venda", Model.currency(quote.sell)),
						field("Disponibilidade", if quote.available then "Disponível" else "Indisponível") },
					actions = { action("buy_item", rule.id, "Solicitar compra", nil, nil, "Comprar uma unidade por " .. Model.currency(quote.buy) .. "?"),
						action("sell_item", rule.id, "Solicitar venda", nil, nil, "Vender uma unidade por " .. Model.currency(quote.sell) .. "?") },
				})
			end
		end
	end
	return { cards = cards, summary = { field("Carteira", Model.currency(if wallet then Economy.balance(owner) else nil)) } }
end

local function trade(owner: number, id: string?): Dataset
	if not id then return { empty = "Informe o código de uma oferta bilateral." } end
	local ok, offer, expired = pcall(Economy.getOffer, owner, id)
	if not ok then return unavailable("Oferta indisponível para esta conta.") end
	local item = Items.get(offer.itemId)
	return { cards = { { id = offer.id, title = if item then item.name else word(offer.itemId), subtitle = "Oferta bilateral",
		fields = { field("Vendedor", tostring(offer.seller)), field("Comprador", tostring(offer.buyer)),
			field("Quantidade", offer.quantity), field("Valor", Model.currency(offer.price)), field("Versão", offer.version),
			field("Expira em", date(offer.expiresAt)), field("Estado", if expired then "Expirada" else word(offer.status)) },
		actions = if expired or offer.status ~= "open" then {} elseif offer.buyer == owner then {
			action("accept_offer", offer.id, "Confirmar oferta", nil, offer.version, "Confirmar a oferta por " .. Model.currency(offer.price) .. "?"),
			action("cancel_offer", offer.id, "Cancelar oferta", nil, offer.version, "Cancelar esta oferta?"),
		} else { action("cancel_offer", offer.id, "Cancelar oferta", nil, offer.version, "Cancelar esta oferta?") },
	} } }
end

local function genetics(owner: number, horse: Horse): Dataset
	local entry = Breeding.getGenetics(owner, horse.id)
	local pedigree = Breeding.pedigree(owner, horse.id)
	local inherit: { Field } = { field("Pelagem registrada", word(horse.profile.coatId)) }
	local ancestors: { Field } = {}
	local descendants: { Field } = {}
	local function name(id: string?): string
		local parent = getHorse(owner, id)
		return if parent then parent.profile.name else "Identidade não disponível no seu plantel"
	end
	table.insert(ancestors, field("Pai", if pedigree.sireId then name(pedigree.sireId) else "Sem registro"))
	table.insert(ancestors, field("Mãe", if pedigree.damId then name(pedigree.damId) else "Sem registro"))
	local function append(source: { [string]: number? }, output: { Field }, target: string, depthFilter: number?)
		local ids: { string } = {}
		for id, depth in pairs(source) do
			if depth and (not depthFilter or depth == depthFilter) and Registry.get(owner, id) then table.insert(ids, id) end
		end
		table.sort(ids)
		for index = 1, math.min(12, #ids) do table.insert(output, field(target, name(ids[index]))) end
	end
	append(pedigree.ancestors, ancestors, "Avós conhecidos", 2)
	append(pedigree.descendants, descendants, "Descendente", nil)
	if entry then
		for _, key in ipairs({ "marchaPicada", "marchaBatida", "conformation", "bone" }) do
			table.insert(inherit, Model.meter(word(key), entry.genome.potential[key]))
		end
	else
		table.insert(inherit, field("Potencial", "Sem amostra confirmada"))
	end
	return { cards = { { id = horse.id, title = horse.profile.name,
		subtitle = "Potencial hereditário e habilidades adquiridas são dados distintos.",
		tabs = { { title = "Potencial", fields = inherit }, { title = "Ascendência", fields = ancestors },
			{ title = "Descendência", fields = descendants } },
	} } }
end

local function breeding(owner: number, horse: Horse): Dataset
	if horse.profile.sex ~= "mare" then return unavailable("Selecione uma égua para consultar o ciclo ou preparar uma cobertura.") end
	local cycle = Breeding.cycle(owner, horse.id)
	local id = horse.id
	local summary: { Field } = { field("Ciclo de " .. horse.profile.name, word(cycle.phase)) }
	if cycle.nextReceptiveAt then table.insert(summary, field("Próxima janela", date(cycle.nextReceptiveAt))) end
	if Property.findId(owner) then
		local property = Property.dashboard(owner, owner)
		table.insert(summary, field("Vagas disponíveis", property.capacity.available))
		table.insert(summary, field("Potros no plantel", property.young))
	end
	local history = Breeding.history(owner, id)
	local historyFields: { Field } = {}
	for index = #history, math.max(1, #history - 15), -1 do
		local entry = history[index]
		local pregnancy = nil
		if entry.pregnancyId then
			local ok, result = pcall(Breeding.getPregnancy, owner, entry.pregnancyId)
			if ok then pregnancy = result end
		end
		table.insert(historyFields, field(date(entry.at),
			if pregnancy then "Previsão " .. date(pregnancy.pregnancy.dueAt) else "Tentativa sem previsão confirmada"))
	end
	local cards: { Card } = { { id = id, title = "Histórico reprodutivo", fields = historyFields,
		subtitle = "Previsões de parto e resultados hereditários são estimativas." } }
	local latest = history[#history]
	if cycle.phase == "due" and latest and latest.pregnancyId then
		cards[1].actions = { action("register_birth", id, "Registrar nascimento", latest.pregnancyId, nil, "Registrar o nascimento previsto?") }
	end
	for _, candidate in ipairs(Registry.list(owner)) do
		if candidate.profile.sex == "stallion" then
			local ok = pcall(Breeding.eligibility, owner, candidate.id, id)
			table.insert(cards, { id = candidate.id, title = candidate.profile.name, subtitle = breed(candidate),
				fields = { field("Elegibilidade", if ok then "Condições do sistema de reprodução atendidas"
					else "Impedimento de maturidade, saúde, ciclo, parentesco ou intervalo") },
				actions = if ok then { action("breed", id, "Solicitar cobertura", candidate.id, nil, "Solicitar cobertura com este garanhão?") } else {},
			})
		end
	end
	return { summary = summary, cards = cards }
end

local function training(owner: number, horse: Horse): Dataset
	local care = careFor(owner, horse.id)
	if not care then return unavailable("Inicialize os cuidados do cavalo para consultar o treinamento.") end
	local trained = Training.projection(owner, horse.id)
	local cards: { Card } = {}
	if trained.active then
		local active = trained.active
		table.insert(cards, { id = active.id, title = word(active.activity), subtitle = "Sessão ativa",
			fields = { field("Intensidade", active.intensity), field("Término previsto", date(active.dueAt)) },
			actions = if os.time() >= active.dueAt then {
				action("finish_training", horse.id, "Concluir sessão", active.id),
				action("cancel_training", horse.id, "Cancelar sessão", active.id, nil, "Cancelar a sessão atual?"),
			} else { action("cancel_training", horse.id, "Cancelar sessão", active.id, nil, "Cancelar a sessão atual?") } })
	end
	local history: { Field } = {}
	for index = #trained.history, 1, -1 do
		local result = trained.history[index]
		table.insert(history, field(word(result.session.activity), (if result.status == "completed" then "+" .. result.xp .. " XP" else "Cancelada")
			.. " · " .. date(result.at)))
	end
	table.insert(cards, { id = "sessoes", title = "Histórico de sessões", fields = history })
	local mountedReady = Breeding.growth(owner, horse.id).canRide
	for _, activity in ipairs(Training.activities()) do
		if not activity.march or horse.profile.breedId == "mangalarga_marchador" then
			local reason = if trained.active then "Já existe uma sessão ativa"
				elseif trained.recoveryUntil > os.time() then "Em recuperação"
				elseif not care.canWork or (activity.mounted and not mountedReady) then "Saúde ou maturidade incompatível"
				else "Disponibilidade sujeita à validação da atividade"
			table.insert(cards, { id = activity.id, title = word(activity.id), subtitle = reason,
				fields = { field("Duração base", tostring(activity.seconds) .. " s"), field("Intensidade", "1 a 3"),
					field("Exercício", if activity.mounted then "Montado" else "Trabalho de chão") },
				actions = { action("train", horse.id, "Solicitar sessão leve", activity.id) } })
		end
	end
	return { cards = cards, summary = { field("Nível", trained.progress.level), field("Experiência", horse.state.experience),
		Model.meter("Condicionamento", trained.fitness), Model.meter("Fadiga", care.state.needs.fatigue),
		field("Recuperação", if trained.recoveryUntil > os.time() then date(trained.recoveryUntil) else "Sem espera registrada") } }
end

local function property(owner: number, active: Horse?): Dataset
	local id = Property.findId(owner)
	if not id then return unavailable("A propriedade principal ainda não está disponível.") end
	local p = Property.dashboard(owner, owner)
	local cards: { Card } = {}
	table.insert(cards, { id = "area", title = "Expansão do terreno", fields = { field("Área lógica", p.area.used .. " de " .. p.area.land),
		field("Próxima expansão", if p.expansionCost then Model.currency(p.expansionCost) else "No nível máximo") },
		actions = if p.canExpand then { action("expand", id, "Solicitar expansão", nil, nil, "Expandir a propriedade?") } else {} })
	for _, facility in ipairs(p.facilities) do
		local controls: { Action } = {}
		if facility.canUpgrade then
			table.insert(controls, action("upgrade", facility.id, "Solicitar melhoria", nil, nil, "Melhorar esta instalação?"))
		end
		if active and facility.occupied < facility.slots and p.allocations[active.id] ~= facility.id then
			table.insert(controls, action("allocate", active.id, "Alocar " .. active.profile.name, facility.id, nil,
				"Solicitar a movimentação para " .. facility.name .. "?"))
		end
		table.insert(cards, { id = facility.id, title = facility.name, subtitle = "Instalação em uso",
			fields = { field("Nível", facility.level), field("Ocupação", facility.occupied), field("Vagas", facility.slots),
				field("Melhoria", if facility.upgradeCost then Model.currency(facility.upgradeCost) else "No nível máximo") },
			actions = controls,
		})
	end
	for _, option in ipairs(p.construction) do
		table.insert(cards, { id = "build_" .. option.code, title = option.name, subtitle = "Catálogo de construção",
			fields = { field("Custo", Model.currency(option.cost)), field("Área necessária", option.area),
				field("Disponibilidade", if option.eligible then "Terreno e requisitos atendidos" else "Área ou requisitos insuficientes") },
			actions = if option.eligible then { action("build", id, "Solicitar construção", option.code, nil, "Construir esta instalação?") } else {},
		})
	end
	for item, quantity in pairs(p.stock) do
		local rule = Items.get(item)
		local controls: { Action } = {}
		if rule and rule.equipment == nil and rule.maxDurability == nil then
			table.insert(controls,action("withdraw",item,"Retirar uma unidade",id,nil,"Mover uma unidade para a bolsa?"))
			if active and rule.category=="food" and p.allocations[active.id] then
				table.insert(controls,action("feed_stock",active.id,"Alimentar "..active.profile.name,item,nil,"Usar uma unidade do depósito?"))
			end
		end
		table.insert(cards, { id = "stock_" .. item, title = if rule then rule.name else word(item), subtitle = "Estoque",
			fields = { field("Quantidade", quantity) }, actions = controls })
	end
	for _, horse in ipairs(Registry.list(owner)) do
		table.insert(cards, { id = "horse_" .. horse.id, title = horse.profile.name, subtitle = "Plantel",
			fields = { field("Alocação", p.allocations[horse.id] or "Sem instalação") },
			link = "horse" :: Model.Route, linkSubject = horse.id })
	end
	return { cards = cards, summary = { field("Propriedade", p.name), field("Especialização", word(p.kind)), field("Nível", p.level),
		field("Capacidade", p.capacity.occupied .. " de " .. p.capacity.total), field("Reservas", p.capacity.reserved),
		field("Gestação", p.pregnancies), field("Reputação", p.reputation), field("Receitas", Model.currency(p.finance.income)),
		field("Despesas", Model.currency(p.finance.expenses)), field("Patrimônio", Model.currency(p.estimatedAssets)) } }
end

local function exploration(owner: number, id: string?, options: Options): Dataset
	if not options.encounterFor then return unavailable("Não há uma sessão de exploração conectada.") end
	local entry = options.encounterFor(owner, id)
	if not entry then return { empty = "Nenhum encontro visível nesta região." } end
	local controls: { Action } = {}
	if entry.canObserve then table.insert(controls, action("observe", entry.id, "Observar", nil, entry.lease)) end
	if entry.canApproach then table.insert(controls, action("approach", entry.id, "Aproximar", nil, entry.lease)) end
	if entry.canCancel then table.insert(controls, action("cancel_encounter", entry.id, "Cancelar aproximação", nil, entry.lease)) end
	if entry.canApproach and options.captureEnabled then
		for _, step in ipairs({
			{ "calm", "Acalmar" }, { "feed", "Oferecer uma porção de feno" },
			{ "start_taming", "Iniciar domesticação" }, { "familiarize", "Familiarizar" }, { "halter", "Colocar cabresto" },
		}) do table.insert(controls, action("capture_step", entry.id, step[2], step[1], nil)) end
		table.insert(controls, action("capture_finish", entry.id, "Registrar captura", nil, nil))
	end
	return { cards = { { id = entry.id, title = word(entry.region), subtitle = word(entry.behavior),
		fields = { field("Estado", word(entry.status)), Model.meter("Medo", entry.fear), Model.meter("Confiança", entry.trust),
			Model.meter("Domesticação", entry.progress), field("Requisitos", entry.requirement or "Consulte as ações desta aproximação") },
		actions = controls } } }
end

local function competitions(owner: number, horse: Horse?, options: Options): Dataset
	if not options.eventsFor then return unavailable("A agenda de competições ainda não está conectada.") end
	local cards: { Card } = {}
	for _, event in ipairs(options.eventsFor(owner, if horse then horse.id else nil)) do
		local controls: { Action } = {}
		if horse and event.canEnter then
			table.insert(controls, action("enter_event", event.id, "Solicitar inscrição", horse.id, nil,
				"Inscrever " .. horse.profile.name .. " por " .. Model.currency(event.fee) .. "?"))
		end
		if event.canWithdraw then table.insert(controls, action("withdraw_event", event.id, "Cancelar inscrição", nil, nil, "Cancelar esta inscrição?")) end
		table.insert(cards, { id = event.id, title = event.name, subtitle = event.discipline .. " · " .. event.category,
			facets = { category = event.category, mode = event.discipline },
			fields = { field("Estado", word(event.phase)), field("Início", date(event.starts)), field("Inscrição", Model.currency(event.fee)),
				field("Participantes", event.enrolled .. " de " .. event.maximum), field("Requisitos", event.requirement or "Consulte a categoria") },
			tabs = { { title = "Resultados", fields = event.results or {} } }, actions = controls })
	end
	if options.championshipsFor then
		for _, championship in ipairs(options.championshipsFor(owner)) do table.insert(cards, championship) end
	end
	return { cards = cards, empty = "Nenhum evento no calendário." }
end

local function new(options: Options?)
	local config: Options = options or {}
	local revision = 0
	local reported: { [string]: boolean } = {}
	local function dataset(actor: OwnerView, request: Model.Query): Dataset
		local owner, screen = actor.userId, request.route
		local horse = getHorse(owner, request.subject or request.active)
		local data: Dataset = {}
		if screen == "career" then
			data = if config.careerRead then config.careerRead(owner) else unavailable("Carreira indisponível.")
		elseif screen=="staff" or screen=="agenda" or screen=="activity_log" then
			data=if config.staffRead then config.staffRead(owner,screen) else unavailable("Abra o Vale ou o Centro Comercial para consultar as rotinas.")
		elseif screen=="worldmap" or screen=="territory" then
			data=if config.universeRead then config.universeRead(owner,request) else unavailable("Abra o build de um mapa do universo.")
		elseif screen == "horses" then data = horses(owner,config)
		elseif screen == "horse" then data = if horse then horseProfile(actor, horse, config) else horseRequired()
		elseif screen == "care" then data = if horse then health(owner, horse) else horseRequired()
		elseif screen == "inventory" then data = inventory(owner, horse)
		elseif screen == "gear" then data = gear(owner, horse)
		elseif screen == "market" then
			if config.pilot and request.subject=="horses" then
				local offer: Card = {id="potro_vale",title="Potro do Vale",subtitle="Oferta piloto · Mangalarga Marchador",
					fields={field("Preço", Model.currency(380)),field("Disponibilidade","Uma aquisição por perfil com vaga no plantel")},
					actions={action("purchase_prospect","potro_vale","Comprar potro",nil,nil,"Pagar 380 SEL?")}}
				local cards: { Card } = {offer}
				if config.localHorseMarket then
					local board = market(owner, horse, "horses", true)
					for _, card in ipairs(board.cards or {}) do table.insert(cards, card) end
				end
				data = { cards = cards } :: Dataset
			else data = market(owner,horse,if config.pilot and (request.subject=="food" or request.subject=="gear" or request.subject=="care") then request.subject else nil,config.localHorseMarket) end
		elseif screen == "trade" then data = trade(owner, request.subject)
		elseif screen == "genetics" then data = if horse then genetics(owner, horse) else horseRequired()
		elseif screen == "breeding" then data = if horse then breeding(owner, horse) else horseRequired()
		elseif screen == "training" then data = if horse then training(owner, horse) else horseRequired()
		elseif screen == "property" then data = property(owner, horse)
		elseif screen == "exploration" then data = exploration(owner, request.subject, config)
		elseif screen == "competitions" then data = competitions(owner, horse, config)
		elseif screen == "mount" then
			local guide: Dataset = { summary = { field("Montaria piloto","E ao lado do cavalo · Shift/Ctrl mudam andamento · X desmonta") } }
			data = if config.pilot then guide else unavailable("A montaria física está disponível no Vale de teste do Studio.")
		end
		local indicators = hud(actor, request.active)
		indicators.storage = config.storage
		data.hud = indicators
		return data
	end

	return table.freeze({
		read = function(player: Player, request: unknown, owner: number): (Model.View?, string?)
			revision += 1
			local ok, result = pcall(function()
				local result = Model.authorizedRead({ userId = owner, displayName = player.DisplayName }, request, dataset, revision)
				local expected = if config.revisionFor then config.revisionFor(owner) else nil
				if expected and config.allowsAction then
					local prepared: { Card } = {}
					for _, source in ipairs(result.cards) do
						local row = table.clone(source)
						local actions: { Action } = {}
						for _, entry in ipairs(source.actions or {}) do
							local command = table.clone(entry)
							if config.allowsAction(owner, command) then
								command.version, command.blocked = expected, nil
							end
							table.insert(actions, command)
						end
						row.actions = actions
						table.insert(prepared, row)
					end
					result.cards = prepared
				end
				return result
			end)
			if not ok then
				local valid, query = pcall(Model.query, request)
				local route = if valid then query.route else "invalid"
				if config.diagnose and not reported[route] then
					reported[route] = true
					config.diagnose("interface/" .. route, result)
				end
				return nil, "load_failed"
			end
			return result, nil
		end,
	})
end

return table.freeze({ new = new })
