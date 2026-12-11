--!strict

export type Quality = {read key: string,read title: string,read rain: number,read cloud: boolean,read bloom: boolean,read rays: boolean}
local quality: {Quality} = {
	{key="baixo",title="Baixa",rain=28,cloud=false,bloom=false,rays=false},
	{key="medio",title="Média",rain=66,cloud=true,bloom=true,rays=false},
	{key="alto",title="Alta",rain=120,cloud=true,bloom=true,rays=true},
	{key="ultra",title="Ultra",rain=120,cloud=true,bloom=true,rays=true},
}
for _, row in ipairs(quality) do table.freeze(row) end
table.freeze(quality)

local choices=table.freeze({"auto","baixo","medio","alto"})
local function resolve(requested: unknown, touch: boolean, engine: number): Quality
	local limit=if engine>=1 and engine<=3 then 1 elseif engine<=6 and engine>=4 then 2 elseif engine>=7 and engine<=8 then 3 else 4
	local rank=if requested=="ultra" then 4 elseif requested=="baixo" then 1 elseif requested=="medio" then 2 elseif requested=="alto" then 3
		elseif touch then 1 else 2
	return quality[math.min(rank,limit)]
end

local function nextQuality(current: unknown, extended: boolean?): string
	if extended and current=="alto" then return "ultra" end
	local index=if type(current)=="string" then table.find(choices,current) else nil
	return if index and index<#choices then choices[index+1] else "auto"
end

type Weather = {read density: number,read haze: number,read cover: number,read cloudDensity: number,read light: number,
	read rain: number,read saturation: number,read contrast: number}
local weather: {[string]:Weather} = {
	sol={density=0.22,haze=0.65,cover=0.22,cloudDensity=0.26,light=2.6,rain=0,saturation=0.03,contrast=0.03},
	parcial={density=0.27,haze=0.88,cover=0.45,cloudDensity=0.36,light=2.35,rain=0,saturation=0,contrast=0.03},
	nublado={density=0.31,haze=1.22,cover=0.79,cloudDensity=0.56,light=1.88,rain=0,saturation=-0.10,contrast=0.04},
	chuva={density=0.35,haze=1.56,cover=0.91,cloudDensity=0.7,light=1.57,rain=70,saturation=-0.13,contrast=0.05},
	neblina={density=0.48,haze=2.42,cover=0.58,cloudDensity=0.48,light=1.82,rain=0,saturation=-0.16,contrast=-0.03},
	tempestade={density=0.42,haze=1.87,cover=0.97,cloudDensity=0.81,light=1.2,rain=120,saturation=-0.19,contrast=0.07},
}
for _, item in pairs(weather) do table.freeze(item) end
table.freeze(weather)
local function weatherFor(state: unknown): Weather
	return if type(state)=="string" then weather[state] or weather.sol else weather.sol
end

local function daylight(hour: number): (number,number)
	local height=math.cos((hour-12)*math.pi/12)
	local light=math.clamp((height+0.18)/1.18,0,1)
	local twilight=math.clamp(1-math.abs(height)/0.34,0,1)
	return light,twilight
end

local function ease(current: number, target: number, speed: number, dt: number): number
	return current+(target-current)*(1-math.exp(-speed*math.max(0,dt)))
end

return table.freeze({resolve=resolve,nextQuality=nextQuality,weather=weatherFor,daylight=daylight,ease=ease})
