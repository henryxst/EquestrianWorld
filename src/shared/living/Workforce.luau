--!strict
type Profession={read title:string,read hire:number,read wage:number,read task:string}
local jobs: {[string]:Profession}={
	tratador={title="Tratador",hire=45,wage=18,task="feno"},
	cavalarico={title="Cavalariço",hire=45,wage=18,task="agua"},
	treinador={title="Treinador",hire=65,wage=25,task="descanso"},
	administrador={title="Administrador",hire=60,wage=22,task="estoque"},
	rural={title="Trabalhador rural",hire=45,wage=17,task="estoque"},
	jardineiro={title="Jardineiro",hire=40,wage=16,task="vistoria"},
	seguranca={title="Segurança",hire=55,wage=21,task="vistoria"},
}
for _, role in pairs(jobs) do table.freeze(role) end
table.freeze(jobs)
type Worker={id:string,role:string,shift:number,task:string,paid:number,slot:number,hired:number,done:number}
type Entry={worker:string,kind:string,period:number,result:string}
type Property={establishment:string,staff:{Worker},notes:{Entry},actions:{[string]:number}}
type Ports={read owns:(number,string)->boolean,read balance:(number)->number,read debit:(number,string,number)->(),
	read perform:(number,string,string)->string}
local names=table.freeze({"Júlia Ramos","Paulo Vieira","Lia Moraes","Clara Dias","Sérgio Faria","Nina Alves","Rui Batista","Iara Costa"})
local function nameFor(id:string):string
	local number=0
	for index=1,#id do number=(number*11+string.byte(id,index))%#names end
	return names[number+1]
end
local function validId(value:string):boolean return #value<=58 and value:match("^[%w][%w_%-]*$")~=nil end
local function validTask(role:string,task:string):boolean
	return jobs[role]~=nil and (jobs[role].task==task or task=="vistoria"
		or (role=="tratador" and task=="agua") or (role=="cavalarico" and task=="feno"))
end
local function new(ports:Ports)
	local ledger: {[string]:Property}={}
	local function key(owner:number):string return string.format("%.0f",owner) end
	local function note(row:Property,worker:Worker,kind:string,period:number,result:string)
		table.insert(row.notes,{worker=worker.id,kind=kind,period=period,result=result})
		if #row.notes>24 then table.remove(row.notes,1) end
	end
	local function hire(owner:number,property:string,role:string,id:string,at:number):(boolean,string?)
		local job=jobs[role]
		if not job or not validId(id) or not ports.owns(owner,property) then return false,"not_owner" end
		local k=key(owner)
		local row=ledger[k] or {establishment=property,staff={},notes={},actions={}}
		if row.establishment~=property or #row.staff>=4 then return false,"blocked" end
		for _, w in ipairs(row.staff) do if w.id==id then return false,"blocked" end end
		if ports.balance(owner)<job.hire then return false,"insufficient_funds" end
		ports.debit(owner,"staff_"..id,job.hire)
		local worker={id=id,role=role,shift=1,task=job.task,paid=math.floor(at/86400),slot=math.floor((at-900)/1200)-1,hired=at,done=0}
		table.insert(row.staff,worker)
		ledger[k]=row
		note(row,worker,"contratação",at,"confirmada")
		return true,nil
	end
	local function adjust(owner:number,id:string,kind:string,value:string?):boolean
		local row=ledger[key(owner)]
		if not row or not ports.owns(owner,row.establishment) then return false end
		for i,w in ipairs(row.staff) do
			if w.id~=id then continue end
			if kind=="dismiss" then
				table.remove(row.staff,i)
			elseif kind=="shift" and (value=="1" or value=="2" or value=="3") then
				w.shift=assert(tonumber(value))
			elseif kind=="task" and value and validTask(w.role,value) then w.task=value
			else return false end
			note(row,w,"contrato",w.slot,kind)
			return true
		end
		return false
	end
	local function step(owner:number,at:number):boolean
		local row=ledger[key(owner)]
		if not row or #row.staff==0 or not ports.owns(owner,row.establishment) then return false end
		local slot=math.floor((at-900)/1200)
		local shift=slot%3+1
		local day=math.floor(at/86400)
		local changed=false
		for _,worker in ipairs(row.staff) do
			local job=jobs[worker.role]
			if worker.paid<day then
				if ports.balance(owner)<job.wage then
					if worker.slot<slot then note(row,worker,"salário",day,"pendente · saldo insuficiente");worker.slot=slot;changed=true end
					continue
				end
				ports.debit(owner,"wage_"..worker.id.."_"..day,job.wage)
				worker.paid=day
				note(row,worker,"salário",day,"pago")
				changed=true
			end
			if worker.slot>=slot or worker.shift~=shift then continue end
			worker.slot=slot
			changed=true
			local result=if row.actions[worker.task]==slot then "tarefa já coordenada" else ports.perform(owner,row.establishment,worker.task)
			row.actions[worker.task]=slot
			if result=="executada" then worker.done+=1 end
			note(row,worker,worker.task,slot,result)
		end
		return changed
	end
	local function copy(row:Property):Property
		local staff,notes={},{}
		for i,w in ipairs(row.staff) do staff[i]=table.clone(w) end
		for i,n in ipairs(row.notes) do notes[i]=table.clone(n) end
		return {establishment=row.establishment,staff=staff,notes=notes,actions=table.clone(row.actions)}
	end
	local function snapshot()
		local output: {[string]:Property}={}
		for owner,row in pairs(ledger) do output[owner]=copy(row) end
		return {schemaVersion=1,properties=output}
	end
	local function restore(raw:unknown?)
		if raw==nil then ledger={};return end
		assert(type(raw)=="table","funcionários inválidos")
		local state=raw :: typeof(snapshot())
		assert(state.schemaVersion==1 and type(state.properties)=="table","versão de funcionários inválida")
		local restored: {[string]:Property}={}
		for id,row in pairs(state.properties) do
			local owner=assert(tonumber(id))
			assert(owner>0 and owner<=9_007_199_254_740_991 and id==key(owner))
			assert(validId(row.establishment) and ports.owns(owner,row.establishment))
			local ids: {[string]:boolean}={}
			local count=0
			for index,w in pairs(row.staff) do
				count+=1
				assert(count<=4 and type(index)=="number" and index>=1 and index<=#row.staff and index%1==0)
				assert(validId(w.id) and not ids[w.id] and validTask(w.role,w.task)
					and w.shift>=1 and w.shift<=3 and w.shift%1==0 and w.paid>=0 and w.paid%1==0
					and w.slot>=-2 and w.slot%1==0 and w.hired>=0 and w.done>=0)
				ids[w.id]=true
			end
			assert(count==#row.staff and #row.notes<=24)
			for task,slot in pairs(row.actions) do
				assert((task=="agua" or task=="feno" or task=="descanso" or task=="estoque" or task=="vistoria") and slot>=-1 and slot%1==0)
			end
			for _,n in pairs(row.notes) do
				assert(validId(n.worker) and type(n.kind)=="string" and #n.kind<=32 and type(n.result)=="string" and #n.result<=140
					and type(n.period)=="number")
			end
			restored[id]=copy(row)
		end
		ledger=restored
	end
	local function owners():{number}
		local result={}
		for id,row in pairs(ledger) do
			if #row.staff>0 then table.insert(result,assert(tonumber(id))) end
		end
		table.sort(result)
		return result
	end
	return table.freeze({hire=hire,adjust=adjust,step=step,owners=owners,snapshot=snapshot,restore=restore,
		read=function(owner:number):Property?
			local row=ledger[key(owner)]
			return if row then copy(row) else nil
		end})
end
return table.freeze({new=new,jobs=jobs,nameFor=nameFor})
