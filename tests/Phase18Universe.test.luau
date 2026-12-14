--!strict

local Catalog=require("../src/shared/universe/WorldCatalog")
local Market=require("../src/shared/universe/MarketPlan")
local Land=require("../src/shared/universe/TerritoryPlan")
local Estate=require("../src/shared/universe/TerritoryState")
local Travel=require("../src/shared/universe/TravelState")
local Looks=require("../src/shared/world/ValeEnvironment")
local Vale=require("../src/shared/world/Vale")
local Time=require("../src/shared/world/WorldTime")
local Model=require("../src/shared/interface/InterfaceModel")
local Protocol=require("../src/shared/interface/TransportProtocol")
local Gateway=require("../src/server/runtime/RemoteGateway")
local Storage=require("../src/server/persistence/MemoryStorage")
local Session=require("../src/server/persistence/WorldSession")
local Schema=require("../src/server/persistence/WorldSchema")
local Commerce=require("./EconomyFixture")

local passed=0
local function test(name:string,fn:()->())
	local ok,err=pcall(fn)
	assert(ok,name..": "..tostring(err))
	passed+=1
end
-- These logical numeric fixtures are never read by the Roblox adapter or shipped in a place manifest.
local places=Catalog.configure({WORLD_HOME=100,WORLD_MARKET=200})
local noCost: {[string]:number}={}
table.freeze(noCost)

local function economy(initial:number?)
	local credits: {[number]:number}={ [1]=initial or 2000,[2]=initial or 2000 }
	local journal: {[string]:number}={}
	return Estate.new({
		balance=function(owner) return credits[owner] or 0 end,
		debit=function(owner,id,cost)
			assert(not journal[id],"débito duplicado")
			assert((credits[owner] or 0)>=cost)
			credits[owner]-=cost
			journal[id]=cost
		end,
	}),credits
end
local function piece(id:string,x:number,z:number,kind:string?):Land.Piece
	return {id=id,kind=kind or "baia",x=x,z=z,rotation=0,material="madeira",color="oliva"}
end
local function travelClock()
	local clock=1000
	local serial=0
	local function new()
		return Travel.new({
			now=function() return clock end,
			id=function() serial+=1; return "Viagem-"..serial end,
			owns=function(owner,id) return owner==1 and (id=="aurora" or id=="ventania" or id=="ocupado") end,
			eligible=function(_,id) return id~="ocupado" end,
		})
	end
	return new,function(time:number) clock=time end
end
local idA,idB,idCross="vale_central_1","vale_central_2","vale_central_4"

test("catálogo oferece cinco destinos e preserva dois mapas experimentais",function()
	local n=0
	local seen: {[string]:boolean}={}
	for _, map in ipairs(Catalog.maps) do
		assert(not seen[map.id] and #map.services>0 and #map.activities>0 and map.capacity>0)
		seen[map.id]=true
		if map.ready then n+=1 end
	end
	assert( #Catalog.maps==7 and #Catalog.destinations==5 and n==5 and Catalog.get("FALSO")==nil)
end)
test("PlaceIds só vêm da configuração validada",function()
	assert(not pcall(Catalog.configure,{WORLD_HOME=0}))
	assert(not pcall(Catalog.configure,{WORLD_HOME=0/0}))
	assert(not pcall(Catalog.configure,{WORLD_HOME=math.huge}))
	assert(not pcall(Catalog.configure,{WORLD_HOME=1.5}))
	assert(not pcall(Catalog.configure,{WORLD_HOME=100,WORLD_MARKET=100}))
	assert(not pcall(Catalog.configure,{otrojogo=123}))
	assert(next(Catalog.configure({}))==nil)
end)
test("rota requer a origem, o destino, o estado e a região autorizados",function()
	assert(Catalog.canTravel("WORLD_HOME","WORLD_MARKET",nil,places))
	assert(Catalog.canTravel("WORLD_MARKET","WORLD_HOME","vale_central",places))
	assert(not Catalog.canTravel("WORLD_MARKET","WORLD_HOME",nil,places))
	assert(not Catalog.canTravel("WORLD_HOME","WORLD_HOME","vale_central",places))
	assert(not Catalog.canTravel("WORLD_HOME","WORLD_MARKET",nil,noCost))
	local five = Catalog.configure({WORLD_HOME=100,WORLD_MARKET=200,WORLD_WILD=300,WORLD_TRAINING=400,
		WORLD_BREEDING=500,WORLD_EXHIBITION=600})
	for _, source in ipairs(Catalog.destinations) do
		for _, target in ipairs(Catalog.destinations) do
			assert(Catalog.canTravel(source.id,target.id,target.region,five)==(source.id~=target.id))
		end
	end
	assert(not Catalog.canTravel("WORLD_HOME","WORLD_EXHIBITION",nil,five))
end)
test("região usa IDs estáveis e parcelas contíguas sem cruzar a estrada pública",function()
	assert(#Land.parcels==6 and Land.region=="vale_central")
	for _, plot in ipairs(Land.parcels) do
		assert(Land.area(plot)>Land.buildableArea(plot))
		for _, id in ipairs(plot.neighbors) do
			local neighbor=assert(Land.lookup(id))
			assert(neighbor.x==plot.x and math.abs(neighbor.z-plot.z)==plot.territoryZ+neighbor.territoryZ)
			assert(table.find(neighbor.neighbors,plot.id))
		end
		assert(not Vale.sample(Land.seed,plot.x,plot.z).water)
	end
end)
test("a geometria de construção preserva corredor, borda, chanfro e colisões",function()
	local plot=assert(Land.lookup(idA))
	local a=piece("A",0,9.5)
	assert(Land.allowed(plot,{},a))
	assert(not Land.allowed(plot,{},piece("A",0,6)))
	assert(not Land.allowed(plot,{},piece("A",18,12)))
	assert(not Land.allowed(plot,{a},piece("B",.5,10)))
	assert(Land.allowed(plot,{a},piece("B",9,10)))
	assert(not Land.allowed(plot,{},piece("B",.25,10)))
	assert(not Land.allowed(plot,{},piece("B",0/0,10)))
end)
test("posição de meia unidade e rotação preservam o contrato de transporte",function()
	local x,z,rotation=Land.decode(Land.encode(-3.5,9.5,3))
	assert(x==-3.5 and z==9.5 and rotation==3)
	assert(Land.decode("a_abc_7")==nil)
	assert(Land.decode("p007_m017_4")==nil)
end)
test("dois compradores disputam o lote e apenas um é debitado",function()
	local region,balance=economy()
	assert(region.buy(1,idA,"pedido_um"))
	assert(not region.buy(2,idA,"pedido_dois"))
	assert(region.buy(1,idA,"pedido_um"))
	assert(balance[1]==2000-assert(Land.lookup(idA)).price and balance[2]==2000)
	assert(assert(region.inspect(idA)).owner==1)
end)
test("saldo insuficiente deixa terreno disponível e nenhuma construção é concedida",function()
	local region,balance=economy(10)
	local bought,reason=region.buy(1,idA,"pedido")
	assert(not bought and reason=="insufficient_funds" and not region.inspect(idA))
	assert(balance[1]==10)
end)
test("expansão contígua preserva terreno e construção já pagos",function()
	local region=economy()
	assert(region.buy(1,idA,"lote"))
	assert(region.construct(1,idA,piece("baia1",0,10)))
	assert(not region.buyNeighbor(1,idCross,"lado"))
	assert(not region.buyNeighbor(2,idB,"alheio"))
	assert(region.buyNeighbor(1,idB,"lado"))
	assert(assert(region.inspect(idA)).pieces[1].kind=="baia" and assert(region.inspect(idB)).owner==1)
end)
test("só proprietário concede edição e visitante não altera a propriedade",function()
	local region,balance=economy()
	assert(region.buy(1,idA,"lote"))
	assert(not region.assign(2,idA,1,"editor"))
	assert(not region.assign(1,idA,2,"owner"))
	assert(region.assign(1,idA,2,"visitor"))
	assert(not region.construct(2,idA,piece("baia1",0,10)))
	assert(region.assign(1,idA,2,"editor"))
	assert(region.construct(2,idA,piece("baia1",0,10)))
	assert(balance[2]==1960)
	assert(region.assign(1,idA,2,"none"))
	assert(not region.change(2,idA,"baia1",nil))
end)
test("movimentação, acabamento e remoção preservam identidade e saldo",function()
	local region,balance=economy()
	assert(region.buy(1,idA,"lote"))
	assert(region.construct(1,idA,piece("baia1",0,10)))
	assert(region.construct(1,idA,piece("piso1",12,10,"piso")))
	local recorded=balance[1]
	assert(not region.change(1,idA,"baia1",piece("baia1",12,10)))
	assert(region.change(1,idA,"baia1",{id="baia1",kind="baia",x=1,z=-10,rotation=1,material="pedra",color="creme"}))
	assert(not region.change(1,idA,"baia1",piece("fraude",0,10)))
	assert(assert(region.inspect(idA)).pieces[1].material=="pedra")
	assert(region.change(1,idA,"baia1",nil))
	assert(#assert(region.inspect(idA)).pieces==1 and balance[1]==recorded)
end)
test("restauração reconstrói terreno, peça e permissões e rejeita formato corrompido",function()
	local region=economy()
	assert(region.buy(1,idA,"lote"))
	assert(region.construct(1,idA,piece("baia1",0,10)))
	assert(region.assign(1,idA,2,"editor"))
	local copy=economy()
	copy.restore(region.snapshot())
	assert(assert(copy.inspect(idA)).members["2"]=="editor")
	assert(assert(copy.inspect(idA)).pieces[1].id=="baia1")
	assert(not pcall(copy.restore,{schemaVersion=999,territorialVersion=1,region=Land.region,estates={}}))
	assert(not pcall(copy.restore,{schemaVersion=1,territorialVersion=1,region=Land.region,estates={
		[idA]={owner=1,receipt="lote",pieces={piece("uma",0,10),piece("outra",0,10)},members={}}}}))
	assert(assert(copy.inspect(idA)).owner==1)
end)
test("transporte recusa terceiros, estado incompatível e cavalos duplicados",function()
	local make=travelClock()
	local travel=make()
	assert(not travel.prepare(2,"WORLD_HOME","WORLD_MARKET",{"aurora"},places))
	assert(not travel.prepare(1,"WORLD_HOME","WORLD_MARKET",{"ocupado"},places))
	assert(not travel.prepare(1,"WORLD_HOME","WORLD_MARKET",{"aurora","aurora"},places))
	assert(not travel.prepare(1,"WORLD_HOME","WORLD_MARKET",{"aurora","ventania","ocupado"},places))
	assert(not travel.prepare(1,"WORLD_HOME","WORLD_MARKET",{},noCost))
end)
test("recebimento é exclusivo do titular, destino e identificador emitido",function()
	local make=travelClock()
	local travel=make()
	local t=assert(travel.prepare(1,"WORLD_HOME","WORLD_MARKET",{"aurora","ventania"},places))
	assert(not travel.prepare(1,"WORLD_HOME","WORLD_MARKET",{},places))
	assert(not travel.receive(2,t.id,"WORLD_MARKET"))
	assert(not travel.receive(1,t.id,"WORLD_HOME"))
	assert(not travel.receive(1,"outro","WORLD_MARKET"))
	assert(travel.receive(1,t.id,"WORLD_MARKET"))
	assert(travel.receive(1,t.id,"WORLD_MARKET"))
	assert(travel.where(1)=="WORLD_MARKET" and travel.horseAt("aurora")=="WORLD_MARKET" and travel.horseAt("ventania")=="WORLD_MARKET")
end)
test("o jogador pode voltar sem cavalo sem duplicar a montaria",function()
	local make=travelClock()
	local travel=make()
	local go=assert(travel.prepare(1,"WORLD_HOME","WORLD_MARKET",{"aurora"},places))
	assert(travel.receive(1,go.id,"WORLD_MARKET"))
	local back=assert(travel.prepare(1,"WORLD_MARKET","WORLD_HOME",{},places))
	assert(travel.receive(1,back.id,"WORLD_HOME"))
	assert(travel.where(1)=="WORLD_HOME" and travel.horseAt("aurora")=="WORLD_MARKET")
	assert(not travel.prepare(1,"WORLD_HOME","WORLD_MARKET",{"aurora"},places))
end)
test("falha e desconexão recuperam a viagem expirada sem movimentar um animal",function()
	local make,clock=travelClock()
	local source=make()
	local trip=assert(source.prepare(1,"WORLD_HOME","WORLD_MARKET",{"aurora"},places))
	local resumed=make()
	resumed.restore(source.snapshot())
	assert(not resumed.recover(1,"WORLD_HOME",true))
	assert(not resumed.recover(1,"WORLD_MARKET",false))
	clock(trip.expires)
	assert(not resumed.receive(1,trip.id,"WORLD_MARKET"))
	assert(resumed.recover(1,"WORLD_HOME",true))
	assert(resumed.where(1)=="WORLD_HOME" and resumed.horseAt("aurora")=="WORLD_HOME")
end)
test("livro de viagens direciona o próximo escritor e recusa snapshots inválidos",function()
	local make=travelClock()
	local travel=make()
	local trip=assert(travel.prepare(1,"WORLD_HOME","WORLD_MARKET",{},places))
	local snapshot=travel.snapshot()
	assert(not Travel.allowsWriter(snapshot,"WORLD_HOME",trip.expires-1))
	assert(Travel.allowsWriter(snapshot,"WORLD_MARKET",trip.expires-1))
	assert(Travel.allowsWriter(snapshot,"WORLD_HOME",trip.expires))
	assert(not Travel.allowsWriter({tickets=false},"WORLD_HOME",1000))
	local invalid=table.clone(snapshot)
	invalid.players={["1"]="WORLD_MARKET"}
	assert(not pcall(travel.restore,invalid))
	assert(travel.where(1)=="WORLD_HOME")
end)
test("sessões preservam saldo, lote, obra e cavalo em ida, volta e reconexão",function()
	local storage=Storage.new()
	local make=travelClock()
	local now=1000
	local function open(name:string,world:string)
		local wallet: {[number]:number}={}
		local territory=Estate.new({balance=function(owner) return wallet[owner] or 0 end,
			debit=function(owner,_,amount) assert(wallet[owner]>=amount);wallet[owner]-=amount end})
		local travel=make()
		local session=Session.new(storage,{
			grant=function(owner) wallet[owner]=2000 end,recover=function() end,
			restore=function(raw)
				if raw then
					local data=raw :: {wallet: {[string]:number},estate:unknown,travel:unknown}
					for id,balance in pairs(data.wallet) do wallet[assert(tonumber(id))]=balance end
					territory.restore(data.estate);travel.restore(data.travel)
				end
			end,
			snapshot=function()
				local funds: {[string]:number}={}
				for id,balance in pairs(wallet) do funds[tostring(id)]=balance end
				return {wallet=funds,estate=territory.snapshot(),travel=travel.snapshot()}
			end,
		},{key="world",session=name,server=name,leaseSeconds=12,autosaveSeconds=3,attempts=1,
			now=function() return now end,jitter=function() return 0 end,sleep=function() end,log=function() end,
			claim=function(raw,at)
				if not raw then return true end
				return Travel.allowsWriter((raw :: {travel:unknown}).travel,world,at)
			end})
		return session,territory,travel,wallet
	end
	local home,territory,travels,wallet=open("Home","WORLD_HOME")
	assert(home.start() and home.enter(1))
	assert(home.run(1,"compra","plot",1,function() return territory.buy(1,idA,"compra") end).ok)
	assert(home.run(1,"baia","build",2,function() return territory.construct(1,idA,piece("baia",0,10)) end).ok)
	local arrival=""
	assert(home.run(1,"embarque","market",3,function()
		arrival=assert(travels.prepare(1,"WORLD_HOME","WORLD_MARKET",{"aurora"},places)).id
		return true,nil
	end).ok)
	local initial=wallet[1]
	assert(home.save() and home.shutdown())
	local stale=open("OutroVale","WORLD_HOME")
	assert(not stale.start())
	local market,marketTerritory,marketTravel,funds=open("Market","WORLD_MARKET")
	assert(market.start() and market.enter(1))
	assert(market.run(1,"chegada","arrive",4,function() return marketTravel.receive(1,arrival,"WORLD_MARKET") end).ok)
	assert(marketTravel.horseAt("aurora")=="WORLD_MARKET")
	assert(funds[1]==initial and #assert(marketTerritory.inspect(idA)).pieces==1)
	assert(not home.run(1,"atraso","while fenced",4,function() error("servidor antigo") end).ok)
	local back=""
	assert(market.run(1,"casa","return",5,function()
		back=assert(marketTravel.prepare(1,"WORLD_MARKET","WORLD_HOME",{"aurora"},places)).id
		return true,nil
	end).ok)
	assert(market.shutdown())
	local nextHome,nextRegion,nextTravel,nextWallet=open("NewVale","WORLD_HOME")
	assert(nextHome.start() and nextHome.enter(1) and nextWallet[1]==initial)
	assert(nextHome.run(1,"retorno","arrive",6,function() return nextTravel.receive(1,back,"WORLD_HOME") end).ok)
	assert(nextTravel.horseAt("aurora")=="WORLD_HOME" and assert(nextRegion.inspect(idA)).pieces[1].id=="baia")
end)
test("transação cancelada por lease expirado não grava débito nem parcela",function()
	local storage=Storage.new()
	local now=1000
	local balance=2000
	local territory=Estate.new({balance=function() return balance end,debit=function(_,_,price) balance-=price end})
	local session=Session.new(storage,{
		grant=function() end,recover=function() end,restore=function() end,
		snapshot=function() return {funds=balance,estate=territory.snapshot()} end,
	},{key="world",session="Origin",server="A",leaseSeconds=12,autosaveSeconds=3,attempts=1,
		now=function() return now end,jitter=function() return 0 end,sleep=function() end,log=function() end})
	assert(session.start() and session.enter(1) and session.save())
	local result=session.run(1,"lote","compra",1,function()
		local purchased=territory.buy(1,idA,"lote")
		now+=12
		return purchased,nil
	end)
	assert(not result.ok and session.phase()=="locked")
	local record=Schema.load(storage.update("world",function(raw) return raw end))
	local data=record.systems :: {funds:number,estate:unknown}
	assert(data.funds==2000)
	local recovered=economy()
	recovered.restore(data.estate)
	assert(not recovered.inspect(idA))
end)
test("horário comum mantém troca de turno de oito horas e lojas disponíveis",function()
	local shares: {[string]:boolean}={}
	for _, vendor in ipairs(Market.vendors) do shares[vendor.key]=true end
	for _, name in ipairs({"food","gear","horses","materials","property","care"}) do assert(shares[name]) end
	for hour=0,23 do
		local expected=if hour>=6 and hour<14 then 1 elseif hour>=14 and hour<22 then 2 else 3
		assert(Catalog.shift(hour)==expected)
		assert(assert(Catalog.get("WORLD_MARKET")).ready)
	end
	assert(Time.hour(13_000,0,3600)==Time.hour(16_600,0,3600))
end)
test("contratos aceitam rotas novas sem aceitar localização, preço ou PlaceId do cliente",function()
	assert(Model.query({route="territory",subject=idA}).route=="territory")
	assert(Model.query({route="horses",filterKey="location",filter="Vale dos Marchadores"}).filterKey=="location")
	local intent=Model.intent({kind="travel_request",target="WORLD_MARKET",version=1,requestId="viagem"})
	assert(intent.kind=="travel_request")
	assert(not pcall(Model.intent,{kind="plot_buy",target=idA,version=1,requestId="terreno",price=1}))
	assert(not pcall(Model.intent,{kind="travel_request",target="WORLD_MARKET",version=1,requestId="viagem",placeId=200}))
	assert(not pcall(Model.intent,{kind="estate_place",target=idA,version=1,requestId="colocacao",owner=2}))
	assert(not pcall(Protocol.unpack,{protocol=99,id="viagem",method="act",intent=intent}))
	assert(Gateway.supports("plot_buy",true,false,true))
	assert(not Gateway.supports("plot_buy",true,false,false))
	assert(not Gateway.supports("capture_finish",true,false,true))
end)
test("perfil Ultra preserva limites da engine e opção reduzida para toque",function()
	assert(Looks.resolve("ultra",false,10).key=="ultra" and Looks.resolve("ultra",false,7).key=="alto")
	assert(Looks.resolve("ultra",true,3).key=="baixo")
	assert(Looks.resolve("auto",true,0).key=="baixo")
	assert(Looks.nextQuality("alto",true)=="ultra" and Looks.nextQuality("ultra",true)=="auto")
end)

test("compra concorrente em processo não concede segunda escritura",function()
	local storage=Storage.new()
	local lease=Session.new(storage,{restore=function() end,grant=function() end,recover=function() end,snapshot=function() return {} end},
		{key="world",session="Vale",server="A",leaseSeconds=12,autosaveSeconds=3,attempts=1,
			now=function() return 1000 end,jitter=function() return 0 end,sleep=function() end,log=function() end})
	local region=economy()
	assert(lease.start() and lease.enter(1) and lease.enter(2))
	local thread=coroutine.create(function()
		assert(lease.run(1,"primeiro","lote",1,function()
			coroutine.yield()
			return region.buy(1,idA,"primeiro")
		end).ok)
	end)
	assert(coroutine.resume(thread))
	assert(not lease.run(2,"segundo","lote",1,function() return region.buy(2,idA,"segundo") end).ok)
	assert(coroutine.resume(thread) and assert(region.inspect(idA)).owner==1)
	assert(not lease.run(2,"segundo","lote",1,function() return region.buy(2,idA,"segundo") end).ok)
end)
test("compras antes e depois dos turnos mantêm preço, saldo e estoque",function()
	local shop=Commerce.new()
	shop.economy.createWallet(shop.buyer)
	local price=shop.economy.quote("feno").buy
	for index,hour in ipairs({6,14,22,3}) do
		assert(Catalog.shift(hour)>=1 and Catalog.get("WORLD_MARKET")~=nil)
		shop.clock.at+=60
		shop.economy.buyItem(shop.buyer,"turno_"..index,"feno",1)
		assert(shop.economy.quote("feno").buy==price)
		assert(shop.inventory.quantity(shop.buyer,"feno")==index)
		assert(shop.economy.balance(shop.buyer)==2000-index*price)
	end
end)

test("bilhete autoritativo mantém o cavalo em circuito pelos cinco Places",function()
	local configured=Catalog.configure({WORLD_HOME=100,WORLD_MARKET=200,WORLD_WILD=300,
		WORLD_TRAINING=400,WORLD_BREEDING=500})
	local make=travelClock()
	local travel=make()
	local origin="WORLD_HOME"
	for _, destination in ipairs({"WORLD_MARKET","WORLD_WILD","WORLD_TRAINING","WORLD_BREEDING","WORLD_HOME"}) do
		local ticket=assert(travel.prepare(1,origin,destination,{"aurora"},configured))
		local saved=travel.snapshot()
		assert(not Travel.allowsWriter(saved,origin,1000) and Travel.allowsWriter(saved,destination,1000))
		local arrived=make()
		arrived.restore(saved)
		assert(arrived.receive(1,ticket.id,destination))
		assert(arrived.where(1)==destination and arrived.horseAt("aurora")==destination)
		travel,origin=arrived,destination
	end
end)

print(tostring(passed).." testes de universo, território e interface aprovados")
