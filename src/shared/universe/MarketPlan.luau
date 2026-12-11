--!strict

local shops={
	{id="alimentos",title="Armazém do Vale",pad="mercado",x=-44,z=-15,w=20,d=14,style="alimentos",vendor="food",role="Alimentos"},
	{id="equipamentos",title="Selaria",pad="mercado",x=-15,z=-17,w=20,d=14,style="selaria",vendor="gear",role="Equipamentos"},
	{id="cavalos",title="Casa de Cavalos",pad="mercado",x=15,z=-17,w=22,d=14,style="cavalos",vendor="horses",role="Cavalos"},
	{id="materiais",title="Madeiras e Materiais",pad="mercado",x=46,z=-15,w=20,d=14,style="sede",vendor="materials",role="Construção"},
	{id="imobiliaria",title="Imobiliária Rural",pad="mercado",x=-42,z=29,w=19,d=13,style="sede",vendor="property",role="Terrenos"},
	{id="farmacia",title="Farmácia Veterinária",pad="mercado",x=40,z=29,w=20,d=13,style="selaria",vendor="care",role="Cuidados"},
}
type Vendor={read title:string,read x:number,read z:number,read key:string,read route:string,read house:string}
local vendors: {Vendor}={}
for _,shop in ipairs(shops) do
	table.freeze(shop)
	table.insert(vendors,table.freeze({title=shop.role.." · "..shop.title,x=shop.x,z=shop.z-shop.d/2-4,
		key=shop.vendor,route=if shop.vendor=="property" or shop.vendor=="materials" then "territory" else "market",house=shop.id}))
end
local paving=table.freeze({
	table.freeze({title="Praça de terra batida",x=0,z=-1,w=126,d=34}),
	table.freeze({title="Acesso à estação",x=0,z=25,w=20,d=34}),
})
local station=table.freeze({id="estacao",title="Estação dos Marchadores",pad="mercado",x=0,z=40,w=24,d=13,style="varanda"})
return table.freeze({shops=table.freeze(shops),vendors=table.freeze(vendors),paving=paving,station=station})
