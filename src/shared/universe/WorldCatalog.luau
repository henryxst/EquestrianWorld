--!strict

export type Map = {read id: string, read name: string, read description: string, read mode: string,
	read ready: boolean, read capacity: number, read seed: number, read version: number, read region: string?,
	read arrival: {read x:number,read z:number}, read exit: {read x:number,read z:number},
	read services: {string}, read activities: {string}, read climate: string, read lighting: string, read instances: number}
local connected = table.freeze({WORLD_HOME=true, WORLD_MARKET=true, WORLD_BREEDING=true, WORLD_WILD=true, WORLD_TRAINING=true})
local function map(id: string,name: string,description: string,mode: string,seed: number,region: string?,capacity: number,
	x: number,z: number,exitX: number,exitZ: number,services: {string},activities: {string},climate: string,instances: number): Map
	return table.freeze({id=id,name=name,description=description,mode=mode,ready=(connected :: {[string]: boolean?})[id]==true,
		capacity=capacity,seed=seed,version=1,region=region,arrival=table.freeze({x=x,z=z}),exit=table.freeze({x=exitX,z=exitZ}),
		services=table.freeze(services),activities=table.freeze(activities),climate=climate,lighting="rural_brasileira",instances=instances})
end
local maps={
	map("WORLD_HOME","Vale dos Marchadores","Haras de jogadores, pastagens e trilhas em região compartilhada.","regional",72151,"vale_central",12,-106,41,-105,35,
		{"territorio","estoque","cavalos"},{"Haras","Exploração","Construção"},"campos",1500),
	map("WORLD_MARKET","Centro Comercial","Lojas rurais e transporte durante todo o ciclo diário.","publico",1831,nil,12,0,24,0,30,
		{"mercado","imobiliaria","transporte"},{"Comércio","Imobiliária"},"campos",680),
	map("WORLD_COMPETITION","Parque de Competições","Pistas, julgamento e calendário de provas.","evento",1832,nil,20,0,0,0,0,
		{"competicoes"},{"Marcha","Campeonatos"},"campos",1100),
	map("WORLD_BREEDING","Centro de Reprodução","Linhagem, exames e serviços de reprodução.","publico",1833,nil,12,0,-7,15,9,
		{"reproducao"},{"Genética","Cruzamentos"},"campos",880),
	map("WORLD_WILD","Reserva Selvagem","Florestas, rios e manadas em área de exploração.","regional",1834,nil,10,-94,18,-86,12,
		{"captura"},{"Cavalgada","Observação"},"mata",1500),
	map("WORLD_TRAINING","Centro de Treinamento","Pistas, redondéis e trabalho de marcha.","atividade",1835,nil,10,-42,73,-29,70,
		{"treinamento"},{"Controle","Resistência"},"campos",920),
	map("WORLD_EXHIBITION","Parque de Exposições e Leilões","Exposições, eventos sociais e futuros leilões.","evento",1836,nil,20,0,0,0,0,
		{"exposicoes"},{"Apresentação","Encontros"},"campos",1050),
}
local indexed: {[string]: Map}={}
local destinations: {Map} = {}
for _, row in ipairs(maps) do
	indexed[row.id]=row
	if row.ready then table.insert(destinations,row) end
end
table.freeze(destinations)
table.freeze(indexed)
local function configure(values: {[string]:unknown}): {[string]:number}
	local used: {[number]:boolean}={}
	local configured: {[string]:number}={}
	for key,value in pairs(values) do
		assert(indexed[key],"mapa desconhecido")
		assert(type(value)=="number" and value>=1 and value<=9_007_199_254_740_991 and value%1==0,"PlaceId inválido")
		assert(not used[value],"PlaceId atribuído duas vezes")
		used[value]=true
		configured[key]=value
	end
	return table.freeze(configured)
end

local function canTravel(origin: string,destination: string,region: string?,configured: {[string]:number}): boolean
	local source,target=indexed[origin],indexed[destination]
	return source~=nil and source.ready and target~=nil and target.ready and origin~=destination
		and configured[origin]~=nil and configured[destination]~=nil and target.region==region
end

local function shift(hour: number): number
	return math.floor(((hour-6)%24)/8)+1
end

return table.freeze({maps=table.freeze(maps),destinations=destinations,get=function(id: string): Map? return indexed[id] end,
	configure=configure,canTravel=canTravel,shift=shift})
