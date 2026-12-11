--!strict
-- Layout original do piloto, coordenadas horizontais em studs.
export type Point = { read x: number, read z: number, read y: number? }
export type Pad = { read id: string, read x: number, read z: number, read a: number, read b: number, read y: number }
export type Segment = { read a: Point, read b: Point, read width: number, read name: string }
export type Cell = { height: number, water: number?, biome: string, path: boolean, material: string }
local Budget = require("./ValeBudget")
local SIZE = Budget.currentSize
local WATER = 8
local PADS: { Pad } = {
	{ id = "haras", x = -112, z = 48, a = 39, b = 30, y = 18 },
	{ id = "vila", x = -107, z = -100, a = 45, b = 33, y = 18 },
	{ id = "pista", x = -42, z = 96, a = 25, b = 28, y = 18 },
	{ id = "pastagem", x = -126, z = 124, a = 38, b = 20, y = 18 },
	{ id = "selvagem", x = 107, z = 37, a = 41, b = 35, y = 18 },
	{ id = "exposicao", x = 137, z = 110, a = 19, b = 15, y = 18 },
	{ id = "fazenda", x = -143, z = -27, a = 14, b = 14, y = 18 },
}
local LOTS: { Pad } = {}
for i = 1, 6 do
	local lot = { id = "lote_" .. i, x = if i <= 3 then 73 else 132, z = -143 + (i-1)%3*43, a = 23, b = 17, y = 18 }
	LOTS[i] = lot
	table.insert(PADS, lot)
end

local paths: { Segment } = {}
local function route(name: string, width: number, points: { Point })
	for i = 1, #points-1 do
		local a,b = points[i],points[i+1]
		if not table.isfrozen(a) then table.freeze(a) end
		if not table.isfrozen(b) then table.freeze(b) end
		local segment: Segment = { a=a,b=b,width=width,name=name }
		table.freeze(segment)
		table.insert(paths,segment)
	end
end
route("Estrada da Vila", 6, {{x=-112,z=48},{x=-92,z=8},{x=-94,z=-46},{x=-110,z=-100}})
route("Caminho do Haras", 5, {{x=-126,z=124},{x=-126,z=103},{x=-104,z=92},{x=-100,z=59},{x=-112,z=48},{x=-71,z=66},{x=-42,z=68},{x=-42,z=96}})
route("Trilha dos Marchadores", 6, {{x=-92,z=8},{x=-45,z=16},{x=-22,z=16},{x=25,z=16},{x=55,z=21},{x=107,z=37}})
route("Estrada dos Lotes", 5, {{x=55,z=21},{x=96,z=-22},{x=103,z=-57},{x=103,z=-100},{x=103,z=-143},{x=103,z=-144}})
for _, lot in ipairs(LOTS) do route(lot.id, 4, {{ x = 103, z = lot.z }, { x = lot.x, z = lot.z }}) end
route("Caminho da Fazenda", 4, {{x=-94,z=-46},{x=-118,z=-41},{x=-143,z=-27}})
route("Caminho das Exposições", 4, {{x=107,z=37},{x=126,z=73},{x=137,z=110}})
route("Trilha do Lago", 4, {{x=-42,z=96},{x=-42,z=120},{x=-78,z=129},{x=-77,z=145},{x=-72,z=167}})
route("Trilha da Serra", 4, {{x=-110,z=-100},{x=-118,z=-104},{x=-118,z=-122},{x=-139,z=-132},{x=-167,z=-158,y=33}})
local interest = {
	{id="mirante", title="Mirante da Serra", x=-167,z=-158},
	{id="trilha_serra", title="Trilha da Serra", x=-139,z=-132},
	{id="selvagem", title="Campos Selvagens", x=107,z=37},
	{id="lago", title="Lago da Vargem", x=-72,z=167},
	{id="fazenda", title="Fazenda da Vargem", x=-143,z=-27},
	{id="pista", title="Centro de Treinamento", x=-42,z=96},
	{id="exposicao", title="Área de Exposições", x=137,z=110},
}
for _, point in ipairs(interest) do table.freeze(point) end
table.freeze(interest)

local lake = table.freeze({x=-38,z=154,a=27,b=21})
local bridge = table.freeze({ x = 1.5, z = 16, length = 47, width = 14, height = 18 })

local function segmentDistance(x: number, z: number, line: Segment): (number,number)
	local dx, dz = line.b.x - line.a.x, line.b.z - line.a.z
	local t = math.clamp(((x - line.a.x)*dx + (z - line.a.z)*dz)/(dx*dx + dz*dz), 0, 1)
	return math.sqrt((x-line.a.x-t*dx)^2+(z-line.a.z-t*dz)^2)-line.width,t
end
local function hash(seed: number, x: number, z: number): number
	local n = bit32.bxor(seed, (x * 73856093) % 4294967296, (z * 19349663) % 4294967296)
	n = bit32.bxor(n, bit32.lshift(n, 13))
	n = bit32.bxor(n, bit32.rshift(n, 17))
	n = bit32.bxor(n, bit32.lshift(n, 5))
	return n / 4294967296
end
local function river(z: number): number
	local d=z-16
	return math.sin(d/61)*8.5+math.sin(d/29)*1.7
end
local function smooth(t: number): number return t*t*(3-2*t) end

local function clearance(x: number, z: number): (number, number, number)
	local routeDistance, padDistance = math.huge, math.huge
	local routeHeight=18
	for _, line in ipairs(paths) do
		local distance, ratio=segmentDistance(x,z,line)
		if distance<routeDistance then
			routeDistance=distance
			local start, finish=line.a.y or 18,line.b.y or 18
			routeHeight=start+(finish-start)*ratio
		end
	end
	for _, p in ipairs(PADS) do
		padDistance = math.min(padDistance,math.max(math.abs(x-p.x)-p.a,math.abs(z-p.z)-p.b))
	end
	return routeDistance,padDistance,routeHeight
end

local function sample(seed: number, x: number, z: number): Cell
	local phase = (seed % 997)/997*6.28
	local edge = math.max(math.abs(x),math.abs(z))
	local shoulder = math.max(edge-150,0)/42
	local southernHill = 13*math.exp(-((x+120)^2+(z-157)^2)/1700)
	local ridge = 33*math.exp(-((x+153)^2+(z+153)^2)/2100)
	local folded = 4.8*math.sin(x/38+phase)*math.cos(z/42) + 3.5*math.cos((x+z)/66)
		+ 1.1*math.sin(x/13+z/19+phase)*math.sin(z/21)
	local height = 17+folded+8*smooth(shoulder)+9*shoulder^2+ridge+southernHill
	local routeDistance,padDistance,routeHeight=clearance(x,z)
	local road=routeDistance<=0
	local roadBlend=1-smooth(math.clamp(routeDistance/16,0,1))
	local padBlend=1-smooth(math.clamp(padDistance/15,0,1))
	local width=10.6+1.25*math.cos((z-16)/31)
	local channel=math.abs(x-river(z))
	local lakeDistance=math.sqrt(((x-lake.x)/lake.a)^2+((z-lake.z)/lake.b)^2)
	local bankDepth=math.min(channel-width,(lakeDistance-1)*lake.b)
	local water: number? = nil
	if bankDepth<0 then
		local bed=math.clamp(3.6+bankDepth*0.28,0.25,4)
		height=bed+(WATER-bed)*smooth(math.clamp(1+bankDepth/5,0,1))
		water=WATER
	else
		height=WATER+(height-WATER)*smooth(math.clamp(bankDepth/14,0,1))
		local bankBlend=smooth(math.clamp(bankDepth/8,0,1))
		height+=(routeHeight-height)*roadBlend*bankBlend
		height+=(18-height)*padBlend*(if padDistance<=0 then 1 else bankBlend)
	end
	local shade=math.sin(x/47+phase)*math.cos(z/57)+math.cos((x-z)/68)*0.55
	local biome=if water then "agua" elseif road then "trilha" elseif bankDepth<11 and math.max(roadBlend,padBlend)<0.99 then "margem"
		elseif height>34 then "serra" elseif (edge>135 or shade>0.72) and padDistance>4 then "mata" else "campo"
	local grain=math.sin(x/9+phase)*math.cos(z/14)
	local material=if water then (if bankDepth> -2.4 then "areia" else "lama")
		elseif road then (if grain>0.57 then "terra_seca" else "terra")
		elseif biome=="margem" then (if bankDepth<4.5 then "areia" elseif grain< -0.20 then "lama" else "folhas")
		elseif biome=="serra" then (if shade+grain>0.65 then "rocha" else "folhas")
		elseif biome=="mata" then "folhas" else "capim"
	return {height=height,water=water,biome=biome,path=road,material=material}
end

local function voxelOccupancy(cell: Cell, base: number): (number,number)
	local soil=math.clamp((cell.height-base)/4,0,1)
	local water=cell.water
	local liquid=if water then math.max(0,math.clamp((water-base)/4,0,1)-soil) else 0
	return soil,liquid
end

local function vegetation(seed: number, x: number, z: number): string?
	local c = sample(seed,x,z)
	if c.water or c.path or math.max(math.abs(x),math.abs(z))>187 then return nil end
	local routeDistance,padDistance=clearance(x,z)
	if routeDistance<7 or padDistance<7 then return nil end
	if math.abs(c.height-sample(seed,x+4,z).height)>3.2 or math.abs(c.height-sample(seed,x,z+4).height)>3.2 then return nil end
	local r = hash(seed,x,z)
	if r<0.06 then return "pedra" end
	if c.biome=="mata" and r<0.39 then return "arvore" end
	if c.biome=="mata" and r<0.49 then return "tronco" end
	if c.biome=="mata" and r<0.59 then return "subbosque" end
	if c.biome=="serra" and r<0.30 then return "pedra" end
	if c.biome=="margem" and r<0.56 then return "margem" end
	if r<0.19 then return "arvore" end
	if r<0.32 then return "arbusto" end
	if r>0.73 then return "capim" end
	return nil
end

for _, p in ipairs(PADS) do table.freeze(p) end
return table.freeze({ size = SIZE, seed = 72151, pads = table.freeze(PADS), lots = table.freeze(LOTS),
	paths = table.freeze(paths), bridge = bridge, lake=lake, waterline=WATER, interest=interest, sample = sample, vegetation = vegetation, river = river,
	clearance=clearance, hash=hash, voxelOccupancy=voxelOccupancy })
