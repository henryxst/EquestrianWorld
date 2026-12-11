--!strict
local Plan = require("./BuildingPlan")

local names: { [string]: string } = {lara="Lara",caio="Caio",joana="Joana",bento="Bento"}
table.freeze(names)
local appearance: { [string]: boolean } = {terra=true,verde=true,azul=true}
table.freeze(appearance)
type Data = { schemaVersion: number, name: string?, look: string?, prospect: string?, pieces: { Plan.Piece } }
local function new()
	local rows: { [number]: Data } = {}
	local function get(owner: number): Data
		local current = rows[owner]
		if current then return current end
		return {schemaVersion=1,pieces={}}
	end
	local function choose(owner: number, name: string, look: string): boolean
		if not names[name] or not appearance[look] then return false end
		local row = get(owner)
		row.name,row.look = name,look
		rows[owner] = row
		return true
	end
	local function add(owner: number, piece: Plan.Piece, area: number): boolean
		local row = get(owner)
		if not Plan.allowed(row.pieces,piece,area) then return false end
		local copy = table.clone(piece)
		table.freeze(copy)
		table.insert(row.pieces,copy)
		rows[owner] = row
		return true
	end
	local function remove(owner: number, id: string): boolean
		local row = get(owner)
		for i,p in ipairs(row.pieces) do
			if p.id==id then table.remove(row.pieces,i); return true end
		end
		return false
	end
	local function recordProspect(owner: number, id: string)
		local row = get(owner)
		assert(not row.prospect,"oferta já utilizada")
		row.prospect=id
		rows[owner]=row
	end
	local function snapshot(owner: number): Data
		local row = get(owner)
		return {schemaVersion=1,name=row.name,look=row.look,prospect=row.prospect,pieces=table.clone(row.pieces)}
	end
	local function restore(owner: number, payload: unknown?)
		if payload==nil then return end
		assert(type(payload)=="table","perfil Vale inválido")
		local raw = payload :: Data
		assert(raw.schemaVersion==1 and type(raw.pieces)=="table" and #raw.pieces<=24,"versão Vale inválida")
		assert((raw.name==nil and raw.look==nil) or (raw.name and raw.look and names[raw.name] and appearance[raw.look]),"personagem inválido")
		assert(raw.prospect==nil or (type(raw.prospect)=="string" and #raw.prospect<=80 and raw.prospect:match("^[%w%-]+$")),"oferta inválida")
		local row: Data = {schemaVersion=1,name=raw.name,look=raw.look,prospect=raw.prospect,pieces={}}
		local count = 0
		for key in pairs(raw.pieces) do
			count += 1
			assert(type(key)=="number" and key%1==0 and key>=1 and key<=#raw.pieces and count<=24,"lista de construções inválida")
		end
		assert(count==#raw.pieces,"lista de construções incompleta")
		for _, p in ipairs(raw.pieces) do
			assert(type(p)=="table" and type(p.id)=="string" and p.id:match("^[%w%-]+$") and #p.id<=80
				and type(p.kind)=="string" and type(p.x)=="number" and type(p.z)=="number" and type(p.rotation)=="number"
				and Plan.allowed(row.pieces,p,20),"construção inválida")
			local entry: Plan.Piece = {id=p.id,kind=p.kind,x=p.x,z=p.z,rotation=p.rotation}
			table.freeze(entry)
			table.insert(row.pieces,entry)
		end
		rows[owner]=row
	end
	return table.freeze({ recordProspect=recordProspect,choose=choose,add=add,remove=remove,snapshot=snapshot,restore=restore })
end
return table.freeze({new=new,names=names})
