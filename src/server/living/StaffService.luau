--!strict
local Shared=game:GetService("ReplicatedStorage").EquestrianShared
local Workforce=require(Shared.living.Workforce)
local Model=require(Shared.interface.InterfaceModel)
local Property=require(script.Parent.Parent.properties.PropertyService)
local Economy=require(script.Parent.Parent.economy.EconomyService)
local Registry=require(script.Parent.Parent.horses.HorseRegistryService)
local Training=require(script.Parent.Parent.training.TrainingService)
local Inventory=require(script.Parent.Parent.inventory.InventoryService)
local Care=require(script.Parent.Parent.care.HorseCareService)

local function field(label:string,value:string|number):Model.Field return {label=label,value=tostring(value)} end
local function command(kind:Model.ActionKind,id:string,label:string,ref:string?,confirmation:string?):Model.Action
	return {kind=kind,target=id,label=label,reference=ref,confirmation=confirmation,blocked="Aguarda autorização."}
end
local function new(atHome:(number,string?)->boolean,busy:(number,string)->boolean)
	local function perform(owner:number,property:string,task:string):string
		if Property.findId(owner)~=property then return "propriedade indisponível" end
		local row=Property.dashboard(owner,owner)
		if task=="estoque" then return if (row.stock.feno or 0)<2 then "repor feno" else "estoque conferido" end
		if task=="vistoria" then return "vistoria concluída" end
		local item=if task=="agua" then "porcao_agua" else "feno"
		if task~="descanso" and Inventory.storedQuantity(owner,item)<1 then return "estoque insuficiente · "..item end
		local best:string?=nil
		local lowest=math.huge
		for _, horse in ipairs(Registry.list(owner)) do
			local id=horse.id
			if not row.allocations[id] or not atHome(owner,id) or busy(owner,id)
				or not Care.getBodyCondition(owner,id) or Training.projection(owner,id).active then continue end
			local care=Care.get(owner,id)
			local score=if task=="descanso" then care.vitals.energy elseif task=="agua" then care.state.needs.hydration else care.state.needs.satiety
			if score<lowest and score<(if task=="descanso" then 70 else 80) then lowest,best=score,id end
		end
		if not best then return "nenhum animal elegível" end
		local horseId=best
		local sequence=Care.get(owner,horseId).state.actionSequence+1
		-- Expected domain refusals can occur after passive needs advance.
		local ok,failure=pcall(function()
			if task=="descanso" then Property.rest(owner,horseId,sequence) else Property.feed(owner,horseId,sequence,item,1) end
		end)
		if ok then return "executada" end
		local reason=tostring(failure)
		for _, known in ipairs({"instalação","aliment","hidrata","saciedade","intervalo","energia","condição","estoque","comedouro","bebedouro"}) do
			if string.find(reason,known,1,true) then return "manejo recusado pelo domínio" end
		end
		error(failure)
	end
	local roster=Workforce.new({owns=function(owner,prop) return Property.findId(owner)==prop end,balance=Economy.balance,
		debit=function(owner,id,amount) Economy.debit(owner,id,"improvement",amount) end,perform=perform})
	local function apply(owner:number,request:Model.Intent):(boolean,string?)
		if not atHome(owner,nil) then return false,"blocked" end
		if request.kind=="staff_hire" and request.reference then
			return roster.hire(owner,request.target,request.reference,request.requestId,os.time())
		end
		local mode=if request.kind=="staff_dismiss" then "dismiss" elseif request.kind=="staff_shift" then "shift" else "task"
		local ok=roster.adjust(owner,request.target,mode,request.reference)
		return ok,if ok then nil else "blocked"
	end
	local function read(owner:number,route:Model.Route):Model.Dataset
		local cards:{Model.Card}={}
		local assigned=roster.read(owner)
		if route=="staff" then
			for _, worker in ipairs(if assigned then assigned.staff else {}) do
				local role=Workforce.jobs[worker.role]
				local nextShift=tostring(worker.shift%3+1)
				table.insert(cards,{id=worker.id,title=Workforce.nameFor(worker.id),subtitle=role.title.." · Contrato "..worker.id:sub(1,8),
					fields={field("Turno",worker.shift),field("Tarefa",worker.task),field("Salário diário",Model.currency(role.wage)),field("Concluídas",worker.done)},
					actions={command("staff_shift",worker.id,"Mudar para o turno "..nextShift,nextShift,nil),
						command("staff_task",worker.id,if worker.task=="vistoria" then "Restaurar atividade" else "Designar vistoria",
							if worker.task=="vistoria" then role.task else "vistoria",nil),
						command("staff_dismiss",worker.id,"Encerrar contrato",nil,"Encerrar contrato deste funcionário?")}})
			end
			local property=Property.findId(owner)
			if property then
				for code,role in pairs(Workforce.jobs) do
					table.insert(cards,{id=code,title=role.title,subtitle="Vaga piloto",fields={field("Atividade",role.task),field("Admissão",Model.currency(role.hire)),
						field("Salário diário",Model.currency(role.wage))},actions={command("staff_hire",property,"Contratar",code,
						"Autorizar a taxa e o salário virtual diário?")}})
				end
			end
		elseif route=="agenda" then
			for _, worker in ipairs(if assigned then assigned.staff else {}) do
				table.insert(cards,{id=worker.id,title=Workforce.jobs[worker.role].title,
					fields={field("Turno",({"06–14","14–22","22–06"})[worker.shift]),field("Tarefa",worker.task),field("Último slot",worker.slot)}})
			end
		elseif assigned then
			for i=#assigned.notes,1,-1 do
				local record=assigned.notes[i]
				table.insert(cards,{id="evento_"..i,title=record.kind,subtitle=record.result,fields={field("Funcionário",record.worker:sub(1,8))}})
			end
		end
		return {cards=cards,empty="Nenhuma atividade registrada neste painel.",
			summary={field("Haras",Property.findId(owner) or "Indisponível"),field("Automação","Até quatro contratos · estoque real · revisão no servidor")}}
	end
	local nextCheck=0
	local cursor=0
	local function sweep(now:number):boolean
		if now<nextCheck then return false end
		nextCheck=now+10
		local owners=roster.owners()
		local changed=false
		for _=1,math.min(4,#owners) do
			cursor=cursor%#owners+1
			local owner=owners[cursor]
			if atHome(owner,nil) and roster.step(owner,now) then changed=true end
		end
		return changed
	end
	return table.freeze({apply=apply,read=read,snapshot=roster.snapshot,restore=roster.restore,sweep=sweep,records=roster.read})
end
export type Staff=typeof(new(nil :: never,nil :: never))
return table.freeze({new=new})
