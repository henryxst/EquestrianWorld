--!strict

local Vale = require("../src/shared/world/Vale")
local Time = require("../src/shared/world/WorldTime")
local Plan = require("../src/shared/world/BuildingPlan")
local Profiles = require("../src/shared/world/PilotProfiles")
local Rules = require("../src/shared/world/PilotRules")
local Input = require("../src/server/world/PilotInput")
local Gateway = require("../src/server/runtime/RemoteGateway")

local passed = 0
local function test(label: string, check: () -> ())
	local ok, errorMessage = pcall(check)
	assert(ok, label .. ": " .. tostring(errorMessage))
	passed += 1
end
local function piece(id: string, kind: string, x: number, z: number, rotation: number): Plan.Piece
	return {id=id,kind=kind,x=x,z=z,rotation=rotation}
end

test("seed reproduz a altura e pode mudar o relevo", function()
	local original = Vale.sample(Vale.seed,-158,8)
	local repeatPoint = Vale.sample(Vale.seed,-158,8)
	assert(original.height==repeatPoint.height and original.biome==repeatPoint.biome)
	assert(original.height~=Vale.sample(Vale.seed+123,-158,8).height)
end)
test("pista, haras e lotes são secos em toda a base", function()
	for _, p in ipairs(Vale.pads) do
		for x=p.x-p.a,p.x+p.a do
			for z=p.z-p.b,p.z+p.b do
				local cell = Vale.sample(Vale.seed,x,z)
				assert(cell.height==p.y and not cell.water, p.id)
				assert(not Vale.vegetation(Vale.seed,x,z), p.id)
			end
		end
	end
end)
test("ponte cobre o rio e conecta duas margens da trilha", function()
	local bridge = Vale.bridge
	for _, x in ipairs({-22,25}) do
		local cell = Vale.sample(Vale.seed,x,bridge.z)
		assert(cell.path and not cell.water and cell.height==bridge.height)
	end
	for z=bridge.z-bridge.width/2,bridge.z+bridge.width/2 do
		for x=math.floor(Vale.river(z)-11),math.ceil(Vale.river(z)+11) do
			local cell = Vale.sample(Vale.seed,x,z)
			if cell.water then assert(math.abs(x-bridge.x)<bridge.length/2 and cell.water<bridge.height) end
		end
	end
end)
test("lago separado do leito e vegetação fora da água", function()
	local lake = Vale.sample(Vale.seed,-38,154)
	assert(lake.water and lake.water>lake.height)
	for z=-180,180,5 do
		local x=math.floor(Vale.river(z))
		assert(Vale.sample(Vale.seed,x,z).water and not Vale.vegetation(Vale.seed,x,z))
	end
end)
test("vegetação reproduzível e excluída das trilhas", function()
	local count = 0
	for x=-168,168,12 do
		for z=-168,168,12 do
			local plant = Vale.vegetation(Vale.seed,x,z)
			assert(plant==Vale.vegetation(Vale.seed,x,z))
			if plant then
				count += 1
				local c = Vale.sample(Vale.seed,x,z)
				assert(not c.path and not c.water)
			end
		end
	end
	assert(count>50)
end)
test("seis lotes exclusivos com vaga recuperável", function()
	local slots = { [1]=101,[2]=102,[3]=103,[4]=104,[5]=105,[6]=106 }
	assert(#Vale.lots==6 and Rules.slot(slots,#Vale.lots)==nil)
	slots[4]=nil
	assert(Rules.slot(slots,#Vale.lots)==4)
end)
test("baias e vagas externas não compartilham ponto de estacionamento", function()
	local slots: { [number]: number } = {}
	local positions: { [string]: boolean } = {}
	for id=1,12 do
		local slot=assert(Rules.slot(slots,12))
		local x,z=Rules.home(slot)
		local key=tostring(x).."/"..z
		assert(not positions[key])
		positions[key],slots[slot]=true,id
	end
	assert(Rules.slot(slots,12)==nil)
	slots[2]=nil
	assert(Rules.slot(slots,12)==2)
end)
test("grade codifica rotação e rejeita formatos externos", function()
	local x,z,rotation = Plan.decode(Plan.encode(-12,6,3))
	assert(x==-12 and z==6 and rotation==3)
	assert(Plan.decode("p12_p06_4")==nil and Plan.decode("1,0")==nil)
	assert(not Plan.allowed({},piece("a","lampiao",0/0,2,0),20))
	assert(not Plan.allowed({},piece("b","cerca",1,2,0),20))
end)
test("rotação muda a margem disponível e colisões são barradas", function()
	assert(not Plan.allowed({},piece("a","cerca",10,0,0),12))
	assert(Plan.allowed({},piece("a","cerca",10,0,1),12))
	assert(not Plan.allowed({piece("a","baia",0,0,0)},piece("b","piso",2,2,0),12))
	assert(not Plan.allowed({piece("a","baia",0,0,0)},piece("a","piso",8,6,0),12))
end)
test("perfis antigos preservam valores padrão e restauração é isolada", function()
	local profiles = Profiles.new()
	profiles.restore(22,nil)
	assert(#profiles.snapshot(22).pieces==0 and not profiles.snapshot(22).name)
	assert(not profiles.choose(22,"nome_livre","terra"))
	assert(profiles.choose(22,"lara","terra"))
	assert(profiles.add(22,piece("a","piso",0,0,0),12))
	profiles.recordProspect(22,"horse-22")
	local snapshot=profiles.snapshot(22)
	profiles.restore(35,snapshot)
	assert(profiles.remove(22,"a") and #profiles.snapshot(35).pieces==1)
	assert(profiles.snapshot(35).prospect=="horse-22")
	assert(not pcall(profiles.recordProspect,35,"horse-2"))
end)
test("restauração rejeita versão, colisão e peças fora de uma lista", function()
	local profiles=Profiles.new()
	assert(profiles.choose(20,"lara","terra"))
	assert(not pcall(profiles.restore,20,{schemaVersion=2,pieces={}}))
	assert(not pcall(profiles.restore,20,{schemaVersion=1,pieces={piece("a","baia",0,0,0),piece("b","baia",0,0,1)}}))
	assert(not pcall(profiles.restore,20,{schemaVersion=1,pieces={ghost=piece("a","baia",0,0,0)}}))
	assert(profiles.snapshot(20).name=="lara" and #profiles.snapshot(20).pieces==0)
end)
test("relógio de dois clientes usa a mesma âncora e fecha o ciclo", function()
	local anchor=1800
	assert(Time.hour(1800,anchor,3600)==0)
	assert(Time.hour(2100,anchor,3600)==2)
	assert(Time.hour(5400,anchor,3600)==0)
	assert(Time.hour(2100,anchor,1800)==4)
	assert(Time.cycle==3600)
end)
test("clima é determinístico, regional e evita transição brusca para tempestade", function()
	local sawStorm,regional = false,false
	for i=0,300 do
		local state,duration = Time.climate(Vale.seed,i,"campos",nil)
		local same,sameDuration = Time.climate(Vale.seed,i,"campos",nil)
		assert(state==same and duration==sameDuration and duration>=150)
		if state=="tempestade" then
			sawStorm=true
			assert(Time.climate(Vale.seed,i,"campos","sol")=="nublado")
		end
		if Time.climate(Vale.seed,i,"mata",nil)~=state then regional=true end
	end
	assert(sawStorm and regional)
end)
test("comandos da montaria exigem tipo, faixa e módulo válidos", function()
	assert(Input.decode("move",0.6,0.8,nil)~=nil)
	assert(Input.decode("move",1,1,nil)==nil)
	assert(Input.decode("move",math.huge,0,nil)==nil)
	assert(Input.decode("move",0/0,0,nil)==nil)
	assert(Input.decode("move","1",0,nil)==nil)
	assert(Input.decode("move",0,0,"extra")==nil)
	assert(Input.decode("gait",1,nil,nil)~=nil and Input.decode("gait",2,nil,nil)==nil)
	assert(Input.decode("dismount",nil,nil,nil)~=nil)
end)
test("cadência, replay e aceleração da montaria têm limites", function()
	assert(not Rules.fresh(1.01,1,2,1) and not Rules.fresh(2,1,1,1))
	assert(not Rules.fresh(2,1,math.huge,1) and not Rules.fresh(2,1,1.2,1))
	assert(Rules.fresh(1.1,1,2,1))
	assert(Rules.speed(0,32,0.1)==1.3 and Rules.speed(4,0,1)==0)
end)
test("treino exige presença, amostras e distância plausível", function()
	local trial={meters=0,ticks=0}
	Rules.sample(trial,10,false)
	Rules.sample(trial,100,true)
	Rules.sample(trial,0/0,true)
	assert(trial.ticks==0)
	for _=1,4 do Rules.sample(trial,6,true) end
	assert(not Rules.completed(trial))
	Rules.sample(trial,1,true)
	assert(Rules.completed(trial))
end)
test("remotes do piloto e da captura experimental precisam de permissão", function()
	assert(Gateway.supports("buy_item",false,false))
	assert(not Gateway.supports("purchase_prospect",false,false))
	assert(Gateway.supports("purchase_prospect",true,false))
	assert(Gateway.supports("feed_stock",true,false))
	assert(not Gateway.supports("feed_stock",false,false))
	assert(not Gateway.supports("capture_finish",true,false))
	assert(Gateway.supports("capture_finish",true,true))
	assert(not Gateway.supports("grant_money",true,true))
end)

test("identidades de teste são isoladas e exclusivas da memória no Studio", function()
	local a,b=assert(Input.ownerId(-1,true)),assert(Input.ownerId(-2,true))
	assert(a>0 and b>0 and a~=b)
	assert(Input.rawId(a,true)==-1 and Input.rawId(b,true)==-2)
	assert(Input.ownerId(-1,false)==nil and Input.rawId(a,false)==a)
	assert(Input.ownerId(371,true)==371 and Input.rawId(371,true)==371)
	assert(Input.ownerId(-101,true)==nil and Input.ownerId(-1.5,true)==nil)
end)

print(tostring(passed) .. " testes de Fase 16 aprovados")
