--!strict
local Simulation=require("./Simulation")
export type Herd={read id:string,read pasture:Simulation.Point,read rest:Simulation.Point,read water:Simulation.Point,read escape:Simulation.Point,read members:{string}}
local function point(x:number,z:number):Simulation.Point return table.freeze({x=x,z=z}) end
local herds: {Herd}={
	table.freeze({id="vargem",pasture=point(100,56),rest=point(127,88),water=point(25,61),escape=point(141,108),
		members=table.freeze({"reserva_vargem_1","reserva_vargem_2","reserva_vargem_3"})}),
	table.freeze({id="serra",pasture=point(-126,-17),rest=point(-143,-39),water=point(-24,-13),escape=point(-151,-69),
		members=table.freeze({"reserva_serra_1","reserva_serra_2","reserva_serra_3"})}),
}
local function state(herd:Herd,hour:number,fear:number,last:string?,weather:string?): (string,Simulation.Point)
	if fear>=60 then return "fugir",herd.escape end
	if fear>=23 then return "alerta",herd.pasture end
	if last=="fugir" or last=="alerta" then return "reagrupar",herd.rest end
	if hour<6 or hour>=21 or weather=="tempestade" then return "repouso",herd.rest end
	if hour==11 or hour==17 then return "beber",herd.water end
	if hour%5==0 then return "deslocar",herd.pasture end
	return "pastar",herd.pasture
end
local function member(center:Simulation.Point,i:number):Simulation.Point
	return {x=center.x+(i-2)*4,z=center.z+(if i%2==0 then 3 else -2)}
end
return table.freeze({herds=table.freeze(herds),state=state,member=member,capacity=6})
