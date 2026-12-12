--!strict
local Sim=require("../src/shared/living/Simulation")
local Residents=require("../src/shared/living/Residents")
local Reserve=require("../src/shared/living/Reserve")
local Staff=require("../src/shared/living/Workforce")
local Catalog=require("../src/shared/universe/WorldCatalog")
local Economy=require("../tests/EconomyFixture")
local Memory=require("../src/server/persistence/MemoryStorage")
local Session=require("../src/server/persistence/WorldSession")

local forage=3
local balance=250
local expenses:{[string]:boolean}={}
local calls=0
local function newStaff()
	return Staff.new({owns=function(owner:number,property:string) return owner==1 and property=="haras" end,
		balance=function() return balance end,
		debit=function(_,id,total) assert(not expenses[id]);expenses[id]=true;balance-=total end,
		perform=function()
			calls+=1
			if forage==0 then return "estoque insuficiente" end
			forage-=1
			return "executada"
		end})
end
local staff=newStaff()
assert(staff.hire(1,"haras","tratador","Ana",900) and staff.hire(1,"haras","tratador","Rui",900))
assert(staff.adjust(1,"Rui","shift","2"))
local herd=Reserve.herds[1]
local previous:string?=nil
local weather="sol"
for hour=0,23 do
	if hour==16 then weather="tempestade" elseif hour==20 then weather="sol" end
	local seller=assert(Residents.merchant("food",hour))
	local action=Residents.plan(seller,hour,10,weather)
	local herdStatus=Reserve.state(herd,hour,0,previous,weather)
	staff.step(1,hour*150)
	print(string.format("hora\t%02d\t%s\t%d\t%s\t%s",hour,action,Catalog.shift(hour),herdStatus,weather))
	previous=herdStatus
end
local function outcome(label:string,result:string)
	print("cenario\t"..label.."\t"..result)
end
assert(forage==1 and calls==2)
outcome("A","24 horas; duas janelas consumiram duas rações")
local stored=staff.snapshot()
local recovered=newStaff();recovered.restore(stored)
assert(recovered.step(1,3*86400+900))
assert(forage==0 and calls==3 and balance==124)
outcome("B","Três dias ausente; só o período atual foi retomado")
assert(recovered.step(1,3*86400+2100) and forage==0)
assert(assert(recovered.read(1)).notes[#assert(recovered.read(1)).notes].result=="estoque insuficiente")
outcome("C","Sem estoque, o saldo de ração permaneceu zero")
local night=assert(Residents.merchant("food",23))
assert(Residents.plan(night,23,0,"tempestade")=="atendimento abrigado")
assert(Reserve.state(herd,16,0,nil,"tempestade")=="repouso")
outcome("D","Tempestade muda abrigo e repouso")
local shop=Economy.new()
shop.economy.createWallet(shop.buyer)
shop.economy.buyItem(shop.buyer,"madrugada","feno",2)
assert(shop.inventory.quantity(shop.buyer,"feno")==2 and Residents.merchant("food",3)==night)
outcome("E","Compra na madrugada usa a mesma carteira e o mesmo estoque")
assert(recovered.adjust(1,"Ana","shift","2"))
local prior=calls
assert(recovered.step(1,3*86400+2110))
assert(calls==prior)
outcome("F","Segundo tratador recusado pelo checkpoint da janela")
local _,fear=Sim.approach(10,12,2,50)
assert(Reserve.state(herd,10,fear)=="fugir" and Reserve.state(herd,10,0,"fugir")=="reagrupar")
outcome("G","Manada foge e reagrupa com redução do alerta")
local memory=Memory.new()
local time=1000
local function lease(id:string)
	return Session.new(memory,{restore=function() end,grant=function() end,recover=function() end,snapshot=function() return recovered.snapshot() end},
		{key="vale",session=id,server=id,leaseSeconds=12,autosaveSeconds=3,attempts=1,
			now=function() return time end,jitter=function() return 0 end,sleep=function() end,log=function() end})
end
local origin,dest=lease("inicio"),lease("sucessor")
assert(origin.start() and origin.system(function() return true end) and origin.save())
time+=13
assert(dest.start() and not origin.system(function() error("não deve executar") end))
outcome("H","Após expirar o lease, o escritor anterior perdeu autoridade")
local home,market=Sim.calendar(186400),Sim.calendar(186400)
assert(home.day==market.day and home.hour==market.hour)
outcome("I","Home e Market observaram a mesma data e a mesma hora")
