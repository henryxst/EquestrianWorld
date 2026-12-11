--!strict
-- Layout original do piloto, coordenadas horizontais em studs.
export type Point = { read x: number, read z: number }
export type Pad = { read id: string, read x: number, read z: number, read a: number, read b: number, read y: number }
export type Segment = { read a: Point, read b: Point, read width: number, read name: string }
export type Cell = { height: number, water: number?, biome: string, path: boolean }
local SIZE = 384
local WATER = 8
local PADS: { Pad } = {
	{ id = "haras", x = -112, z = 48, a = 39, b = 30, y = 18 },
	{ id = "vila", x = -110, z = -100, a = 40, b = 33, y = 18 },
	{ id = "pista", x = -42, z = 96, a = 25, b = 28, y = 18 },
	{ id = "pastagem", x = -126, z = 124, a = 38, b = 20, y = 18 },
	{ id = "selvagem", x = 107, z = 37, a = 41, b = 35, y = 18 },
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
route("Caminho do Haras", 5, {{x=-126,z=124},{x=-112,z=48},{x=-72,z=68},{x=-42,z=96}})
route("Trilha dos Marchadores", 6, {{x=-92,z=8},{x=-45,z=16},{x=-22,z=16},{x=25,z=16},{x=55,z=21},{x=107,z=37}})
route("Estrada dos Lotes", 5, {{x=55,z=21},{x=96,z=-22},{x=103,z=-144}})
for _, lot in ipairs(LOTS) do route(lot.id, 4, {{ x = 103, z = lot.z }, { x = lot.x, z = lot.z }}) end
local bridge = table.freeze({ x = 1.5, z = 16, length = 47, width = 14, height = 18 })

local function distanceSquared(x: number, z: number, line: Segment): number
	local dx, dz = line.b.x - line.a.x, line.b.z - line.a.z
	local t = math.clamp(((x - line.a.x)*dx + (z - line.a.z)*dz)/(dx*dx + dz*dz), 0, 1)
	return (x - line.a.x - t*dx)^2 + (z - line.a.z - t*dz)^2
end
local function hash(seed: number, x: number, z: number): number
	local n = bit32.bxor(seed, (x * 73856093) % 4294967296, (z * 19349663) % 4294967296)
	n = bit32.bxor(n, bit32.lshift(n, 13))
	n = bit32.bxor(n, bit32.rshift(n, 17))
	n = bit32.bxor(n, bit32.lshift(n, 5))
	return n / 4294967296
end
local function river(z: number): number return math.sin((z - 16)/61)*9 end
local function smooth(t: number): number return t*t*(3-2*t) end
local function sample(seed: number, x: number, z: number): Cell
	local phase = (seed % 997) / 997 * 6.28
	local edge = math.max(math.abs(x), math.abs(z))
	local height = 16 + 5*math.sin(x/37+phase)*math.cos(z/47) + 5*math.cos((x+z)/71)
		+ math.max(edge-156,0)*0.9 + 17*math.exp(-((x+128)^2 + (z+146)^2)/3000)
	local road, closest = false, math.huge
	for _, line in ipairs(paths) do closest = math.min(closest, math.sqrt(distanceSquared(x,z,line)) - line.width) end
	road = closest <= 0
	local level = 1 - smooth(math.clamp(closest/9,0,1))
	for _, p in ipairs(PADS) do
		local offset = math.max(math.abs(x-p.x)-p.a, math.abs(z-p.z)-p.b)
		level = math.max(level, 1 - smooth(math.clamp(offset/12,0,1)))
	end
	height += (18-height)*level
	local riverDistance = math.abs(x-river(z))
	local lake = math.sqrt(((x+38)/27)^2 + ((z-154)/21)^2)
	local water: number? = nil
	if riverDistance < 12 or lake < 1 then
		height = WATER-2-math.max((1-riverDistance/12)*5,(1-lake)*10)
		water = WATER
	end
	local biome = if water then "agua" elseif road then "trilha" elseif edge>153 then "mata"
		elseif riverDistance<23 or lake<1.22 then "margem" else "campo"
	return { height = height, water = water, biome = biome, path = road }
end

local function vegetation(seed: number, x: number, z: number): string?
	local c = sample(seed,x,z)
	if c.water or c.path or math.max(math.abs(x),math.abs(z))>187 then return nil end
	for _, p in ipairs(PADS) do
		if math.abs(x-p.x)<p.a+6 and math.abs(z-p.z)<p.b+6 then return nil end
	end
	for _, road in ipairs(paths) do if distanceSquared(x,z,road)<(road.width+5)^2 then return nil end end
	if math.abs(c.height-sample(seed,x+4,z).height)>2.6 or math.abs(c.height-sample(seed,x,z+4).height)>2.6 then return nil end
	local r = hash(seed,x,z)
	if r<0.05 then return "pedra" end
	if c.biome=="mata" and r<0.46 then return "arvore" end
	if c.biome=="margem" and r<0.41 then return "margem" end
	if r<0.15 then return "arvore" end
	if r<0.25 then return "arbusto" end
	if r>0.89 then return "capim" end
	return nil
end

for _, p in ipairs(PADS) do table.freeze(p) end
return table.freeze({ size = SIZE, seed = 72151, pads = table.freeze(PADS), lots = table.freeze(LOTS),
	paths = table.freeze(paths), bridge = bridge, sample = sample, vegetation = vegetation, river = river })
