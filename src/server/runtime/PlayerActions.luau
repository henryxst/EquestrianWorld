--!strict

local Shared = game:GetService("ReplicatedStorage").EquestrianShared
local Items = require(Shared.catalog.ItemCatalog)
local Registry = require(script.Parent.Parent.horses.HorseRegistryService)
local Care = require(script.Parent.Parent.care.HorseCareService)
local Breeding = require(script.Parent.Parent.breeding.BreedingService)
local Training = require(script.Parent.Parent.training.TrainingService)
local Inventory = require(script.Parent.Parent.inventory.InventoryService)
local InventoryDomain = require(script.Parent.Parent.inventory.Inventory)
local Economy = require(script.Parent.Parent.economy.EconomyService)
local Market = require(script.Parent.Parent.economy.MarketRules)
local Property = require(script.Parent.Parent.properties.PropertyService)
local Facilities = require(script.Parent.Parent.properties.PropertyCatalog)

type Intent = { read kind: string, read target: string, read reference: string?, read requestId: string }

local EXPECTED = {
	"saldo insuficiente", "item indisponível", "quantidade insuficiente", "espaço insuficiente", "limite", "indisponível",
	"sem condição", "em intervalo de espera", "saciedade completa", "hidratação completa", "camada", "compatível",
	"incompatível", "proibido", "ocupad", "cadência", "recuperação", "atividade", "sessão", "pré-requisito", "janela",
	"capacidade", "instalação", "intervalo", "nível máximo", "espaço", "área", "gestação ainda", "vagas", "equipament",
	"bolsa", "estoque", "domínio", "gestação em andamento",
}

local function domain(work: () -> ()): (boolean, string?)
	local ok, failure = pcall(work)
	if ok then return true, nil end
	local message = tostring(failure)
	if string.find(message, "saldo insuficiente", 1, true) then return false, "insufficient_funds" end
	for _, refusal in ipairs(EXPECTED) do
		if string.find(message, refusal, 1, true) then return false, "blocked" end
	end
	error("falha inesperada na operação do domínio")
end

local workOnGround: { [string]: boolean } = {}
for _, row in ipairs(Training.activities()) do
	if not row.mounted then workOnGround[row.id] = true end
end

local function care(owner: number, request: Intent): (boolean, string?)
	if not Registry.get(owner, request.target) then return false, "not_owner" end
	if Care.getBodyCondition(owner, request.target) == nil then return false, "unavailable" end
	local seq = Care.get(owner, request.target).state.actionSequence + 1
	local raw: { [string]: unknown } = { kind = request.kind, sequence = seq }
	if request.kind == "feed" then
		if request.reference ~= "feno" then return false, "blocked" end
		raw.itemId, raw.amount = "feno", 1
	elseif request.kind == "water" then
		if request.reference ~= "porcao_agua" then return false, "blocked" end
		raw.source = "container"
	elseif request.kind == "groom" then
		if request.reference ~= "escova_macia" then return false, "blocked" end
		for _, tool in ipairs(Inventory.list(owner).individuals) do
			if tool.itemId == "escova_macia" and (tool.durability or 0) > 0 then
				raw.method, raw.instanceId = "brush", tool.id
				break
			end
		end
		if not raw.instanceId then return false, "blocked" end
	end
	return domain(function() Care.act(owner, request.target, raw) end)
end

local function equip(owner: number, request: Intent): (boolean, string?)
	local horse = request.reference
	if horse and not Registry.get(owner, horse) then return false, "not_owner" end
	if request.kind == "equip" then
		local item = Inventory.getIndividual(owner, request.target)
		if not item then return false, "not_owner" end
		local rule = Items.get(item.itemId)
		local slot = if rule then rule.equipment else nil
		if not slot or (slot.target == "horse") ~= (horse ~= nil) then return false, "blocked" end
		return domain(function()
			if horse then Inventory.equipHorse(owner, horse, item.id)
			else Inventory.equipPlayer(owner, item.id) end
		end)
	end
	local equipment: InventoryDomain.Equipment = if horse then Inventory.getHorseEquipment(owner, horse) else Inventory.getPlayerEquipment(owner)
	for slot, item in pairs(equipment) do
		if item and item.id == request.target then
			return domain(function()
				if horse then Inventory.unequipHorse(owner, horse, slot)
				else Inventory.unequipPlayer(owner, slot) end
			end)
		end
	end
	return false, "not_owner"
end

local function tradeItem(owner: number, request: Intent): (boolean, string?)
	local item = Items.get(request.target)
	local quote = Market.price(request.target)
	if not item or not quote or not item.tradable or not quote.available then return false, "blocked" end
	if request.kind == "buy_item" then
		if Economy.balance(owner) < quote.buy then return false, "insufficient_funds" end
		return domain(function() Economy.buyItem(owner, request.requestId, item.id, 1) end)
	end
	if item.equipment or item.maxDurability then return false, "blocked" end
	return domain(function() Economy.sellItem(owner, request.requestId, item.id, 1) end)
end

local function transferStorage(owner: number, request: Intent): (boolean, string?)
	if not Property.findId(owner) then return false, "unavailable" end
	local instance = if request.kind == "store" then Inventory.getIndividual(owner, request.target) else nil
	local rule = Items.get(if instance then instance.itemId else request.target)
	if not rule then return false, "blocked" end
	if not instance and (rule.equipment or rule.maxDurability) then return false, "blocked" end
	return domain(function()
		Property.moveStorage(owner, request.requestId, if request.kind == "store" then "deposit" else "withdraw",
			rule.id, 1, if instance then instance.id else nil)
	end)
end

local function improvements(owner: number, request: Intent): (boolean, string?)
	local property = Property.findId(owner)
	if not property then return false, "unavailable" end
	local kind = request.kind
	if kind == "build" and (request.target ~= property or not request.reference or not Facilities.getFacility(request.reference)) then
		return false, "blocked"
	end
	if kind == "expand" and request.target ~= property then return false, "not_owner" end
	if kind == "upgrade" then
		local found = false
		for _, facility in ipairs(Property.dashboard(owner, owner).facilities) do
			if facility.id == request.target and facility.canUpgrade then found = true; break end
		end
		if not found then return false, "blocked" end
	end
	return domain(function()
		Property.buy(owner, request.requestId, kind, if kind == "build" then request.reference elseif kind == "upgrade" then request.target else nil)
	end)
end

local function training(owner: number, request: Intent, mounted: { [string]: boolean }?): (boolean, string?)
	if not Registry.get(owner, request.target) then return false, "not_owner" end
	if Care.getBodyCondition(owner, request.target) == nil then return false, "unavailable" end
	local view = Training.projection(owner, request.target)
	local reference = request.reference
	if not reference then return false, "blocked" end
	if request.kind == "train" then
		if not workOnGround[reference] and (not mounted or not mounted[reference]) then return false, "unavailable" end
		return domain(function() Training.start(owner, request.target, reference, 1, view.nextSequence) end)
	end
	local session = view.active
	if not session or session.id ~= reference or (not workOnGround[session.activity] and (not mounted or not mounted[session.activity])) then return false, "blocked" end
	if request.kind == "finish_training" then
		if os.time() < session.dueAt then return false, "blocked" end
		return domain(function() Training.finish(owner, request.target, reference) end)
	end
	return domain(function() Training.cancel(owner, request.target, reference) end)
end

local function reproduction(owner: number, request: Intent): (boolean, string?)
	local animal = Registry.get(owner, request.target)
	if not animal or animal.profile.sex ~= "mare" then return false, "not_owner" end
	local id = request.reference
	if not id then return false, "blocked" end
	local attempts = Breeding.history(owner, animal.id)
	if request.kind == "breed" then
		if not Registry.get(owner, id) then return false, "not_owner" end
		local previous = attempts[#attempts]
		return domain(function()
			Property.attemptBreeding(owner, id, animal.id, if previous then previous.sequence + 1 else 1)
		end)
	end
	local latest = attempts[#attempts]
	if not latest or latest.pregnancyId ~= id or Breeding.cycle(owner, animal.id).phase ~= "due" then return false, "blocked" end
	return domain(function()
		local foal = Property.registerBirth(owner, id)
		if Care.getBodyCondition(owner, foal) == nil then Care.create(owner, foal) end
	end)
end

local function apply(owner: number, request: Intent, mounted: { [string]: boolean }?): (boolean, string?)
	local kind = request.kind
	if kind == "feed_stock" then
		local item = if request.reference then Items.get(request.reference) else nil
		if not Registry.get(owner, request.target) then return false, "not_owner" end
		if not item or item.category~="food" or Care.getBodyCondition(owner, request.target)==nil then return false, "blocked" end
		local sequence = Care.get(owner, request.target).state.actionSequence+1
		return domain(function() Property.feed(owner,request.target,sequence,item.id,1) end)
	end
	if kind == "feed" or kind == "water" or kind == "groom" or kind == "rest" then return care(owner, request) end
	if kind == "buy_item" or kind == "sell_item" then return tradeItem(owner, request) end
	if kind == "equip" or kind == "unequip" then return equip(owner, request) end
	if kind == "store" or kind == "withdraw" then return transferStorage(owner, request) end
	if kind == "build" or kind == "upgrade" or kind == "expand" then return improvements(owner, request) end
	if kind == "train" or kind == "finish_training" or kind == "cancel_training" then return training(owner, request, mounted) end
	if kind == "breed" or kind == "register_birth" then return reproduction(owner, request) end
	if kind == "allocate" then
		if not Registry.get(owner, request.target) then return false, "not_owner" end
		if not Property.findId(owner) or not request.reference then return false, "blocked" end
		local facility = request.reference
		local allowed = false
		for _, row in ipairs(Property.dashboard(owner, owner).facilities) do
			if row.id == facility and row.occupied < row.slots then allowed = true; break end
		end
		if not allowed then return false, "blocked" end
		return domain(function() Property.allocate(owner, request.target, facility) end)
	end
	return false, "unavailable"
end

return table.freeze({ apply = apply, workOnGround = function(activity: string): boolean return workOnGround[activity] == true end })
