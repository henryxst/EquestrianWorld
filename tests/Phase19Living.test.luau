--!strict

local Sim=require("../src/shared/living/Simulation")
local Residents=require("../src/shared/living/Residents")
local Reserve=require("../src/shared/living/Reserve")
local Staff=require("../src/shared/living/Workforce")
local Market=require("../src/shared/universe/MarketPlan")
local Realm=require("../src/shared/universe/WorldCatalog")
local Map=require("../src/shared/world/Vale")
local Snapshot=require("../src/server/persistence/WorldSession")
local Storage=require("../src/server/persistence/MemoryStorage")
local Model=require("../src/shared/interface/InterfaceModel")
local Gate=require("../src/server/runtime/RemoteGateway")
local Properties=require("./PropertyFixture")
local count=0
local function test(title:string,fn:()->())
	local ok,err=pcall(fn)
	assert(ok,title..": "..tostring(err))
	count+=1
end
local function workforce(initial:number?,food:number?)
	local cash=initial or 500
	local ration=food or 0
	local attempts=0
	local payments:{[string]:number}={}
	local function new()
		return Staff.new({
			owns=function(owner,property) return owner==1 and property=="haras_1" end,
			balance=function() return cash end,
			debit=function(_,id,price)
				assert(not payments[id],"débito duplicado")
				payments[id]=price
				cash-=price
			end,
			perform=function(_,_,task)
				attempts+=1
				if task=="feno" or task=="agua" then
					if ration<=0 then return "estoque insuficiente" end
					ration-=1
				end
				return "executada"
			end})
	end
	return new,function() return cash,ration,attempts end
end
local function charge(f:typeof(Staff.new(nil :: never)),id:string,role:string?,time:number?)
	assert(f.hire(1,"haras_1",role or "tratador",id,time or 900))
end

test("hora global é reproduzível, muda o dia e atravessa as estações",function()
	local zero=Sim.calendar(0)
	local midnight=Sim.calendar(3600)
	local winter=Sim.calendar(180*3600)
	assert(zero.hour==0 and zero.day==0 and zero.season=="verao")
	assert(midnight.day==1 and midnight.hour==0 and midnight.minute==0)
	assert(winter.season=="inverno" and winter.month==7 and Sim.calendar(360*3600).year==2)
	assert(Sim.calendar(1500).hour==10 and Sim.calendar(7*3600).week==2)
	assert(Sim.calendar(42_500).hour==Sim.calendar(42_500+3600).hour)
end)
test("relevância tem três níveis com histerese e retentativa limitada",function()
	assert(Sim.relevance(60)==1 and Sim.relevance(120)==2 and Sim.relevance(math.huge)==3)
	assert(Sim.relevance(78,1)==1 and Sim.relevance(78,3)==2)
	assert(Sim.relevance(151,2)==2 and Sim.relevance(151,3)==3)
	assert(Sim.retry(0,0)==5 and Sim.retry(100,99)==160)
end)
test("residentes têm identidades estáveis e uma responsabilidade comercial em cada hora",function()
	local unique:{[string]:boolean}={}
	for _, person in ipairs(Residents.people) do
		assert(not unique[person.id] and person.name~="" and Residents.get(person.id)==person)
		unique[person.id]=true
	end
	assert(#Residents.people==21)
	for hour=0,23 do
		for _, vendor in ipairs(Market.vendors) do
			local employee=assert(Residents.merchant(vendor.key,hour))
			assert(employee.shift==Realm.shift(hour) and employee.market)
			local state=Residents.plan(employee,hour,0,"sol")
			assert(state=="atendimento" or state=="organizar mercadorias")
		end
	end
end)
test("turno cruza a meia-noite, muda no limite e abriga o atendente sob tempestade",function()
	assert(Residents.merchant("food",23)==Residents.merchant("food",0))
	assert(Residents.merchant("food",5)~=Residents.merchant("food",6))
	local attendant=assert(Residents.merchant("food",15))
	local state,_,z=Residents.plan(attendant,15,0,"tempestade")
	assert(state=="atendimento abrigado" and z>attendant.z)
	local home=assert(Residents.get("vale_receita"))
	assert(Residents.plan(home,8,0,"sol")=="ronda" and Residents.plan(home,8,0,"chuva")=="abrigo")
end)
test("contrato valida dono, profissão, capacidade e alteração de tarefas",function()
	local make,money=workforce()
	local team=make()
	assert(not team.hire(2,"haras_1","tratador","intruso",900))
	assert(not team.hire(1,"outro","tratador","intruso",900))
	assert(not team.hire(1,"haras_1","veterinario","especial",900))
	for i=1,4 do charge(team,"staff_"..i) end
	assert(not team.hire(1,"haras_1","tratador","quinto",900))
	assert(money()==320 and not team.adjust(2,"staff_1","dismiss"))
	assert(team.adjust(1,"staff_1","task","agua") and not team.adjust(1,"staff_1","task","medicar"))
	assert(team.adjust(1,"staff_1","shift","3") and not team.adjust(1,"staff_1","shift","4"))
	assert(team.adjust(1,"staff_1","dismiss") and #assert(team.read(1)).staff==3)
end)
test("saldo insuficiente impede contratar e retém salário sem punição acumulada",function()
	local make,totals=workforce(46)
	local team=make()
	charge(team,"um")
	local ok,code=team.hire(1,"haras_1","tratador","dois",900)
	assert(not ok and code=="insufficient_funds")
	assert(team.step(1,86400))
	local row=assert(team.read(1))
	local cash,_,performed=totals()
	assert(cash==1 and performed==0 and row.staff[1].paid==0)
	assert(string.find(row.notes[#row.notes].result,"pendente")~=nil)
	assert(not team.step(1,86400))
end)
test("salário e tarefa sobrevivem a restauração e a repetição do mesmo intervalo",function()
	local make,values=workforce(500,3)
	local team=make()
	charge(team,"um")
	assert(team.step(1,900) and not team.step(1,902))
	local next=make()
	next.restore(team.snapshot())
	assert(next.step(1,86400) and not next.step(1,86402))
	local cash,rations,attempts=values()
	assert(cash==437 and rations==2 and attempts==1 and assert(next.read(1)).staff[1].paid==1)
end)
test("offline de vários dias processa somente a janela atual, salário recente e estoque real",function()
	local make,values=workforce(500,4)
	local team=make()
	charge(team,"um")
	assert(team.step(1,9*86400+900))
	local cash,rations,attempts=values()
	assert(cash==437 and rations==3 and attempts==1)
	assert(assert(team.read(1)).staff[1].paid==9)
	assert(not team.step(1,9*86400+951))
end)
test("dois tratadores não consomem de novo na mesma janela mesmo após restauração",function()
	local make,values=workforce(500,4)
	local team=make()
	charge(team,"um");charge(team,"dois")
	assert(team.adjust(1,"dois","shift","2"))
	assert(team.step(1,900))
	local saved=make();saved.restore(team.snapshot())
	assert(saved.adjust(1,"dois","shift","1") and saved.step(1,901))
	local _,rations,attempts=values()
	assert(rations==3 and attempts==1)
end)
test("estoque insuficiente é registrado sem concessão e o diário tem limite",function()
	local make,totals=workforce()
	local team=make()
	charge(team,"um")
	for day=0,27 do team.step(1,day*3600+900) end
	local _,stock,calls=totals()
	local entries=assert(team.read(1)).notes
	assert(stock==0 and calls>20 and #entries==24 and entries[#entries].result=="estoque insuficiente")
end)
test("aplicar contrato em fixture real de haras usa Property.feed e debita estoque",function()
	local t=Properties.new()
	local owner=t.f.seller
	local id=t.grant(owner)
	t.f.inventory.add(owner,"feno",3)
	t.property.moveStorage(owner,"guardar","deposit","feno",3)
	t.property.allocate(owner,t.f.mare,"initial_baia")
	t.f.clock.at+=600
	local team=Staff.new({owns=function(actor,prop) return actor==owner and prop==id end,balance=function() return 100 end,
		debit=function() end,perform=function(actor,_,_)
			t.property.feed(actor,t.f.mare,t.f.care.get(actor,t.f.mare).state.actionSequence+1,"feno",1)
			return "executada"
		end})
	assert(team.hire(owner,id,"tratador","um",900))
	assert(team.step(owner,900))
	assert(t.f.inventory.storedQuantity(owner,"feno")==2)
	assert(not team.step(owner,920) and t.f.inventory.storedQuantity(owner,"feno")==2)
end)
test("restauração recusa permissões e formato territorial inválidos",function()
	local make=workforce()
	local team=make()
	charge(team,"um")
	local invalid=team.snapshot()
	invalid.properties["1"].staff[1].shift=7
	assert(not pcall(team.restore,invalid))
	assert(assert(team.read(1)).staff[1].shift==1 and Staff.nameFor("um")==Staff.nameFor("um"))
	team.restore(nil)
	assert(#team.owners()==0)
end)
local rested:Sim.Needs={satiety=90,hydration=90,energy=90,health=90,trust=42}
test("sede, fome, saúde e energia determinam comportamentos sem mutação implícita",function()
	assert(Sim.horse({satiety=12,hydration=21,energy=50,health=91,trust=50},{},13)=="beber")
	assert(Sim.horse({satiety=12,hydration=81,energy=50,health=91,trust=50},{},13)=="pastar")
	assert(Sim.horse({satiety=89,hydration=81,energy=16,health=91,trust=50},{},13)=="repouso")
	assert(Sim.horse(rested,{},3)=="repouso")
end)
test("estados exclusivos suspendem autonomia e clima altera apenas comportamento",function()
	assert(Sim.horse(rested,{mounted=true},13)=="montado")
	assert(Sim.horse(rested,{transfer=true,mounted=true},13)=="transporte")
	assert(Sim.horse(rested,{training=true},13)=="treino")
	assert(Sim.horse(rested,{weather="tempestade"},13)=="abrigo")
	assert(Sim.horse(rested,{warm=true},13)=="sombra" and rested.health==90)
end)
test("temperamento, confiança e proximidade modulam leitura social",function()
	assert(Sim.horse(rested,{proximity=8,temper="arisco"},17)=="observar")
	assert(Sim.horse(rested,{proximity=8,temper="sensivel"},17)=="observar")
	assert(Sim.horse(rested,{proximity=8,temper="calmo"},17)=="socializar")
	assert(Sim.horse(rested,{proximity=20,temper="calmo"},18)=="caminhar")
end)
test("reserva mantém identidades, orçamento e pontos secos",function()
	local ids:{[string]:boolean}={}
	local members=0
	for _, herd in ipairs(Reserve.herds) do
		for _, id in ipairs(herd.members) do assert(not ids[id]);ids[id]=true;members+=1 end
		for _, point in ipairs({herd.pasture,herd.water,herd.rest,herd.escape}) do
			assert(not Map.sample(assert(Realm.get("WORLD_WILD")).seed,point.x,point.z).water)
			assert(math.abs(point.x)<192 and math.abs(point.z)<192)
		end
		assert(Sim.distance(Reserve.member(herd.pasture,1),Reserve.member(herd.pasture,2))>3)
	end
	assert(members==Reserve.capacity and members==6)
end)
test("manada bebe, recua e reagrupa após baixar o alerta",function()
	local herd=Reserve.herds[1]
	assert(Reserve.state(herd,11,0)=="beber")
	assert(Reserve.state(herd,1,0)=="repouso")
	local _,fear=Sim.approach(20,13,2,0)
	local _,fear2=Sim.approach(18,13,2,fear)
	local alert,high=Sim.approach(10,13,2,fear2)
	assert(alert=="fugir" and Reserve.state(herd,14,high)=="fugir")
	assert(Reserve.state(herd,14,5,"fugir")=="reagrupar")
	assert(Sim.approach(80,0,1,2)=="pastar")
end)
test("lease serializa tarefas internas e descarta qualquer gravação após expirar",function()
	local memory=Storage.new()
	local stamp=1000
	local value=0
	local function session(id:string)
		return Snapshot.new(memory,{grant=function() end,recover=function() end,restore=function() end,snapshot=function() return {value=value} end},
			{key="farm",server=id,session=id,leaseSeconds=12,autosaveSeconds=3,attempts=1,
				now=function() return stamp end,jitter=function() return 0 end,sleep=function() end,log=function() end})
	end
	local a,b=session("A"),session("B")
	assert(a.start() and not b.start())
	local thread=coroutine.create(function()
		assert(not a.system(function() value+=1;coroutine.yield();return true end))
	end)
	assert(coroutine.resume(thread))
	assert(not a.system(function() error("concorrência") end))
	stamp+=13
	assert(b.start() and coroutine.resume(thread) and a.phase()=="locked")
	assert(not a.save())
end)
test("intenção pública não executa tarefa interna, salário ou captura",function()
	for _, kind in ipairs({"staff_wage","staff_run","award","capture_finish"}) do
		assert(not Gate.supports(kind,true,false,true))
	end
	assert(Gate.supports("staff_hire",true,false,true) and not Gate.supports("staff_hire",true,false,false))
	assert(not pcall(Model.intent,{kind="staff_hire",target="haras_1",reference="tratador",requestId="x",version=1,salary=0}))
	assert(Model.query({route="activity_log"}).route=="activity_log")
end)

print(count.." testes de mundo vivo e funcionários aprovados")
