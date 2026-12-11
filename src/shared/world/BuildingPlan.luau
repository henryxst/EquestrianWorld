--!strict

export type Piece = { read id: string, read kind: string, read x: number, read z: number, read rotation: number }
export type Design = { label: string, x: number, y: number, z: number, price: number }
local designs: { [string]: Design } = {
	cerca={label="Cerca",x=6,y=2.8,z=.5,price=12}, baia={label="Abrigo",x=8,y=6,z=7,price=40},
	piso={label="Piso",x=4,y=.3,z=4,price=10}, lampiao={label="Lampião",x=1.4,y=4,z=1.4,price=18},
	comedouro={label="Comedouro",x=3,y=1.5,z=2,price=14}, bebedouro={label="Bebedouro",x=3,y=1.5,z=2,price=14},
	jardim={label="Jardineira",x=3,y=1.2,z=3,price=9},
	casa={label="Sede rural",x=10,y=8,z=9,price=90}, galpao={label="Galpão",x=11,y=7,z=8,price=75},
	porteira={label="Porteira",x=7,y=3,z=.6,price=18}, banco={label="Banco",x=4,y=2,z=1.5,price=14},
	piso_pista={label="Piso de treino",x=10,y=.3,z=8,price=32}, enfermaria={label="Área de manejo",x=8,y=6,z=7,price=65},
}
for _, d in pairs(designs) do table.freeze(d) end

local function decode(token: string): (number?, number?, number?)
	local sx,sz,rot = token:match("^([pm]%d%d)_([pm]%d%d)_([0-3])$")
	if not sx or not sz then return nil,nil,nil end
	local function value(s: string): number return assert(tonumber(s:sub(2))) * (if s:sub(1,1)=="m" then -1 else 1) end
	return value(sx),value(sz),tonumber(rot)
end
local function encode(x: number, z: number, rot: number): string
	local function value(v: number): string return string.format("%s%02d",if v<0 then "m" else "p",math.abs(v)) end
	return value(x).."_"..value(z).."_"..rot
end
local function bounds(piece: Piece): (number,number)
	local d = assert(designs[piece.kind])
	if piece.rotation%2==1 then return d.z/2,d.x/2 end
	return d.x/2,d.z/2
end
local function allowed(entries: { Piece }, piece: Piece, area: number): boolean
	if not designs[piece.kind] or #entries>=24 or piece.x%2~=0 or piece.z%2~=0
		or piece.rotation%1~=0 or piece.rotation<0 or piece.rotation>3 then return false end
	local w,d = bounds(piece)
	local limit = math.min(20,area)
	if math.abs(piece.x)+w>limit or math.abs(piece.z)+d>14 then return false end
	for _, item in ipairs(entries) do
		local ow,od = bounds(item)
		if item.id==piece.id or (math.abs(piece.x-item.x)<w+ow and math.abs(piece.z-item.z)<d+od) then return false end
	end
	return true
end
return table.freeze({ designs=table.freeze(designs),decode=decode,encode=encode,bounds=bounds,allowed=allowed })
