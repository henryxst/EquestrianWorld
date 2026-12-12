--!strict
local Market=require("../universe/MarketPlan")
local World=require("../universe/WorldCatalog")
export type Resident={read id:string,read name:string,read role:string,read trait:string,read map:string,
	read duty:string,read shift:number,read x:number,read z:number,read market:boolean}
local people: {Resident}={}
local indexed: {[string]:Resident}={}
local function add(row:Resident)
	assert(not indexed[row.id])
	table.freeze(row)
	indexed[row.id]=row
	table.insert(people,row)
end
local names={"Lúcia","Bento","Marina","Clara","Rosa","Ana"}
local suffix={"Lima","Rocha","Campos"}
for index,vendor in ipairs(Market.vendors) do
	for shift=1,3 do
		add({id="mercado_"..vendor.key.."_"..shift,name=names[index].." "..suffix[shift],role=vendor.title,trait=if shift==2 then "metódico" else "atencioso",
			map="WORLD_MARKET",duty=vendor.key,shift=shift,x=vendor.x,z=vendor.z,market=true})
	end
end
add({id="vale_receita",name="Célia Pires",role="Cavalariça",trait="atenciosa",map="WORLD_HOME",duty="deposito",shift=1,x=-132,z=44,market=false})
add({id="vale_estacao",name="João Ribeiro",role="Zelador",trait="metódico",map="WORLD_HOME",duty="estacao",shift=2,x=-109,z=29,market=false})
add({id="reserva_guia",name="Ester Campos",role="Guia da Reserva",trait="observadora",map="WORLD_WILD",duty="mirante",shift=1,x=-94,z=14,market=false})

local function plan(person:Resident,hour:number,minute:number,weather:string):(string,number,number)
	local active=World.shift(hour)==person.shift
	local h=(hour*60+minute-(6+(person.shift-1)*8)*60)%1440
	if person.market and active then
		if weather=="tempestade" or weather=="chuva" then return "atendimento abrigado",person.x,person.z+4.5 end
		if h%120>=95 and h%120<110 then return "organizar mercadorias",person.x+3,person.z end
		return "atendimento",person.x,person.z
	end
	if not person.market and active then
		if weather=="tempestade" or weather=="chuva" then return "abrigo",person.x-2,person.z end
		if minute>=42 then return "descanso",person.x+3,person.z+4 end
		return if minute<25 then "ronda" else "manejo",person.x+(if minute<25 then 6 else 0),person.z+3
	end
	if h<520 then return "encerrar turno",person.x+4,person.z-2 end
	return "descanso",person.x+6,person.z-1
end
local function merchant(duty:string,hour:number):Resident?
	return indexed["mercado_"..duty.."_"..World.shift(hour)]
end
return table.freeze({people=table.freeze(people),get=function(id:string):Resident? return indexed[id] end,plan=plan,merchant=merchant})
