--!strict

export type House = {read id: string,read title: string,read pad: string,read x: number,read z: number,read w: number,read d: number,read style: string}
local houses: {House} = {
	{id="baias",title="Haras do Vale",pad="haras",x=-128,z=59,w=32,d=17,style="haras"},
	{id="deposito",title="Depósito de alimentos",pad="haras",x=-139,z=32,w=18,d=12,style="alimentos"},
	{id="administracao",title="Administração do haras",pad="haras",x=-121,z=30,w=14,d=11,style="sede"},
	{id="descanso",title="Varanda de descanso",pad="haras",x=-86,z=27,w=16,d=10,style="varanda"},
	{id="alimentos",title="Armazém da Vila",pad="vila",x=-132,z=-107,w=19,d=18,style="alimentos"},
	{id="equipamentos",title="Selaria do Vale",pad="vila",x=-104,z=-113,w=20,d=16,style="selaria"},
	{id="cavalos",title="Venda de cavalos",pad="vila",x=-74,z=-110,w=20,d=17,style="cavalos"},
}
local site: {[string]: House} = {}
for _, house in ipairs(houses) do
	table.freeze(house)
	site[house.id]=house
end

local vendors = {
	{title="Dona Lúcia · Alimentos", x=-132,z=-93,key="food",route="market",house="alimentos"},
	{title="Seu Bento · Equipamentos", x=-104,z=-98,key="gear",route="market",house="equipamentos"},
	{title="Marina · Cavalos", x=-74,z=-96,key="horses",route="market",house="cavalos"},
}
local paddocks = {
	{id="pastagem",x=-126,z=124,w=55,d=30,gate=true},
	{id="pista",x=-42,z=96,w=40,d=40,gate=false},
}
local signs = {
	{title="Haras do Vale · baias e depósito",x=-104,z=48},
	{title="Vila Comercial",x=-99,z=-90},
	{title="Pista de Treinamento",x=-45,z=74},
	{title="Campos Selvagens",x=91,z=24},
	{title="Trilha dos Marchadores · ponte",x=-35,z=16},
}
for _, row in ipairs(vendors) do table.freeze(row) end
for _, row in ipairs(paddocks) do table.freeze(row) end
for _, row in ipairs(signs) do table.freeze(row) end
local spawn = table.freeze({x=-106,z=41,w=8,d=8})

export type Footprint = {read x: number,read z: number,read w: number,read d: number}
local function overlaps(a: Footprint,b: Footprint, margin: number): boolean
	return math.abs(a.x-b.x)<(a.w+b.w)/2+margin and math.abs(a.z-b.z)<(a.d+b.d)/2+margin
end

local function mayOperate(distance: number, elapsed: number, alive: boolean): boolean
	return alive and distance>=0 and distance<=8 and elapsed>=0.8
end

return table.freeze({houses=table.freeze(houses),site=table.freeze(site),vendors=table.freeze(vendors),
	paddocks=table.freeze(paddocks), signs=table.freeze(signs),spawn=spawn,overlaps=overlaps,mayOperate=mayOperate})
