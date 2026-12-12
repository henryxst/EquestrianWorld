--!strict
local Clock=require("../world/WorldTime")
export type Point={read x:number,read z:number}
export type Needs={read satiety:number,read hydration:number,read energy:number,read health:number,read trust:number}
export type Conditions={read mounted:boolean?,read transfer:boolean?,read training:boolean?,read weather:string?,read warm:boolean?,read temper:string?,read proximity:number?}
local seasons=table.freeze({"verao","outono","inverno","primavera"})
local function calendar(at:number,cycle:number?)
	local span=cycle or Clock.cycle
	local days=math.floor(math.max(0,at)/span)
	local h=Clock.hour(at,0,span)
	return {day=days,week=math.floor(days/7)+1,month=math.floor(days/30)%12+1,year=math.floor(days/360)+1,
		hour=math.floor(h),minute=math.floor(h%1*60),season=seasons[math.floor(days/90)%4+1]}
end
local function relevance(distance:number,previous:number?):number
	if distance<72+(if previous==1 then 12 else 0) then return 1 end
	if distance<144+(if previous==2 then 16 else 0) then return 2 end
	return 3
end
local function horse(n:Needs,c:Conditions,hour:number):string
	if c.transfer then return "transporte" end
	if c.mounted then return "montado" end
	if c.training then return "treino" end
	if n.health<45 then return "repouso" end
	if c.weather=="tempestade" then return "abrigo" end
	if n.hydration<48 then return "beber" end
	if n.satiety<58 then return "pastar" end
	if n.energy<42 or hour<5 or hour>=22 then return "repouso" end
	if c.weather=="chuva" then return "abrigo" end
	if c.warm and hour>=11 and hour<15 then return "sombra" end
	if c.proximity and c.proximity<12 then
		if c.temper=="arisco" or (c.temper=="sensivel" and n.trust<55) then return "observar" end
		return "socializar"
	end
	return if hour%3==0 then "caminhar" else "pastar"
end
local function distance(a:Point,b:Point):number return math.sqrt((a.x-b.x)^2+(a.z-b.z)^2) end
local function approach(distance:number,speed:number,others:number,previous:number): (string,number)
	local fear=math.clamp(previous + (if distance<12 or (distance<32 and speed>8) then 28 elseif others>1 and distance<38 then 10 else -9),0,100)
	return if fear>=60 then "fugir" elseif fear>=23 then "alerta" elseif distance<28 then "observar" else "pastar",fear
end
local function retry(at:number, failures:number):number return at+math.min(5*2^math.clamp(failures,0,4),60) end
return table.freeze({calendar=calendar,relevance=relevance,horse=horse,distance=distance,approach=approach,retry=retry})
