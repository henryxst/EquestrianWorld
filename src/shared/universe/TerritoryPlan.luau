--!strict

local Vale=require("../world/Vale")
local Plan=require("../world/BuildingPlan")

export type Plot = {read id:string,read region:string,read name:string,read x:number,read z:number,read a:number,read b:number,
	read cut:number,read price:number,read water:string,read terrain:string,read territoryZ:number,read neighbors:{string}}
export type Piece = {read id:string,read kind:string,read x:number,read z:number,read rotation:number,read material:string,read color:string}
local parcels: {Plot}={}
local ids: {[string]:Plot}={}
local prices=table.freeze({240,275,310,230,260,300})
local names=table.freeze({"Vargem Alta","Sombra do Ipê","Passagem da Serra","Mata do Capim","Estrada das Águas","Rancho do Campo"})
for i,lot in ipairs(Vale.lots) do
	local neighbors: {string}={}
	if (i-1)%3>0 then table.insert(neighbors,"vale_central_"..(i-1)) end
	if (i-1)%3<2 then table.insert(neighbors,"vale_central_"..(i+1)) end
	local row=table.freeze({id="vale_central_"..i,region="vale_central",name=names[i],x=lot.x,z=lot.z,
		a=19.5+(i%3),b=14.5+(i%2),cut=2+(i%3),price=prices[i],
		water=if i<=3 then "Várzea oeste" else "Interior",
		terrain=if i%2==0 then "Patamar com bosque na borda" else "Patamar de pasto",
		territoryZ=21.5,neighbors=table.freeze(neighbors)})
	parcels[i],ids[row.id]=row,row
end
table.freeze(parcels)
table.freeze(ids)

local styles: {[string]: boolean}={madeira=true,pedra=true,tijolo=true}
local colors: {[string]: boolean}={natural=true,oliva=true,terracota=true,creme=true}
table.freeze(styles)
table.freeze(colors)
local function encoded(value: number): string
	return string.format("%s%03d",if value<0 then "m" else "p",math.abs(value)*2)
end
local function encode(x: number,z: number,rotation: number): string return encoded(x).."_"..encoded(z).."_"..rotation end
local function decode(token: string): (number?,number?,number?)
	local a,b,r=token:match("^([pm]%d%d%d)_([pm]%d%d%d)_([0-3])$")
	if not a or not b then return nil,nil,nil end
	local function axis(v: string):number return assert(tonumber(v:sub(2)))/2*(if v:sub(1,1)=="m" then -1 else 1) end
	return axis(a),axis(b),tonumber(r)
end

local function area(plot: Plot): number
	return 4*plot.a*plot.territoryZ-2*plot.cut^2
end

local function available(plot: Plot, entries: {Piece}, piece: Piece, replacing: boolean?): boolean
	if not Plan.designs[piece.kind] or not styles[piece.material] or not colors[piece.color]
		or piece.x*2%1~=0 or piece.z*2%1~=0 or piece.rotation%1~=0 or piece.rotation<0 or piece.rotation>3
		or (#entries>=24 and not replacing) then return false end
	local w,d=Plan.bounds(piece)
	local x,z=math.abs(piece.x)+w,math.abs(piece.z)+d
	if x>plot.a or z>plot.b or x+z>plot.a+plot.b-plot.cut or math.abs(piece.z)-d<=4.5 then return false end
	for _, entry in ipairs(entries) do
		if entry.id==piece.id then
			if not replacing then return false end
		else
			local ow,od=Plan.bounds(entry)
			if math.abs(piece.x-entry.x)<w+ow and math.abs(piece.z-entry.z)<d+od then return false end
		end
	end
	return true
end

return table.freeze({region="vale_central",seed=Vale.seed,version=1,capacity=12,allocation=table.freeze({plots=70,nature=20,public=7,npc=3}),
	parcels=parcels,lookup=function(id:string):Plot? return ids[id] end,styles=styles,colors=colors,area=area,
	buildableArea=function(plot:Plot):number return 4*plot.a*plot.b-2*plot.cut^2-18*plot.a end,
	allowed=available,encode=encode,decode=decode})
