--!strict

local Vale=require("../src/shared/world/Vale")
local Layout=require("../src/shared/world/RuralLayout")
local Flora=require("../src/shared/world/ValeFlora")
local Budget=require("../src/shared/world/ValeBudget")
local function row(...: string | number)
	local text={}
	for index=1,select("#",...) do
		local value=select(index,...)
		text[index]=tostring(value)
	end
	print(table.concat(text,"\t"))
end

row("meta",Vale.size,Vale.seed,2,Vale.waterline)
row("lake",Vale.lake.x,Vale.lake.z,Vale.lake.a,Vale.lake.b)
for z=-(Vale.size/2-1),Vale.size/2-1,2 do
	for x=-(Vale.size/2-1),Vale.size/2-1,2 do
		local sample=Vale.sample(Vale.seed,x,z)
		row("terrain",x,z,string.format("%.4f",sample.height),sample.biome,sample.material)
	end
end
for _, path in ipairs(Vale.paths) do row("road",path.name,path.a.x,path.a.z,path.b.x,path.b.z,path.width) end
for _, site in ipairs(Vale.pads) do row("pad",site.id,site.x,site.z,site.a*2,site.b*2) end
for _, point in ipairs(Vale.interest) do row("interest",point.title,point.x,point.z,point.id) end
for _, house in ipairs(Layout.houses) do row("house",house.title,house.x,house.z,house.w,house.d,house.id) end
for _, pen in ipairs(Layout.paddocks) do row("pen",pen.id,pen.x,pen.z,pen.w,pen.d) end
for _, vendor in ipairs(Layout.vendors) do row("vendor",vendor.key,vendor.x,vendor.z) end
for _, plant in ipairs(Flora.plan(Vale.seed,Budget.configure(nil,nil,nil))) do
	row("flora",plant.kind,plant.x,plant.z,plant.scale,plant.variant,plant.parts,if plant.collidable then 1 else 0,
		if plant.shadow then (if plant.kind=="arvore" then 2 else 1) else 0)
end
row("bridge",Vale.bridge.x,Vale.bridge.z,Vale.bridge.length,Vale.bridge.width)
row("spawn",Layout.spawn.x,Layout.spawn.z,Layout.spawn.w,Layout.spawn.d)
