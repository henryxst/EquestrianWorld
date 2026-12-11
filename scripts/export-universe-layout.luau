--!strict

local World=require("../src/shared/universe/WorldCatalog")
local Territory=require("../src/shared/universe/TerritoryPlan")
local Vale=require("../src/shared/world/Vale")
local Market=require("../src/shared/universe/MarketPlan")

local function row(...:string|number)
	local cells={}
	for i=1,select("#",...) do
		local val=select(i,...)
		cells[i]=tostring(val)
	end
	print(table.concat(cells,"\t"))
end
for _, place in ipairs(World.maps) do row("place",place.id,place.name,if place.ready then "Projeto funcional · Studio pendente" else "Estrutura preparada") end
for _, plot in ipairs(Territory.parcels) do
	row("plot",plot.name,plot.x,plot.z,plot.a,plot.b,plot.territoryZ,plot.cut,plot.price)
end
for _, path in ipairs(Vale.paths) do row("road",path.a.x,path.a.z,path.b.x,path.b.z) end
for z=-192,192,4 do row("river",Vale.river(z),z) end
for _, shop in ipairs(Market.shops) do row("shop",shop.title,shop.x,shop.z,shop.w,shop.d) end
for _, path in ipairs(Market.paving) do row("marketpath",path.x,path.z,path.w,path.d) end
row("terminal",Market.station.x,Market.station.z,Market.station.w,Market.station.d)
for _, marker in ipairs(Market.vendors) do row("vendor",marker.x,marker.z) end
for _, key in ipairs({"WORLD_HOME","WORLD_MARKET"}) do
	local map=assert(World.get(key))
	row("station",key,map.exit.x,map.exit.z)
end
