--!strict

local Catalog=require("./WorldCatalog")
export type Ticket={read id:string,read owner:number, read origin:string,read destination:string,read region:string?,
	read horses:{string},read expires:number,read state:string}
type Ports={read owns:(number,string)->boolean,read eligible:(number,string)->boolean,read now:()->number,read id:()->string}
local function validId(id: string):boolean return #id<=80 and id:match("^[%w][%w_%-]*$")~=nil end
local function rowCopy(row:Ticket,state:string?):Ticket
	return table.freeze({id=row.id,owner=row.owner,origin=row.origin,destination=row.destination,region=row.region,
		horses=table.freeze(table.clone(row.horses)),expires=row.expires,state=state or row.state})
end
local function new(ports:Ports)
	local records: {[string]:Ticket}={}
	local players: {[string]:string}={}
	local horses: {[string]:string}={}
	local function key(owner:number):string return string.format("%.0f",owner) end
	local function where(owner:number):string return players[key(owner)] or "WORLD_HOME" end
	local function horseAt(horse:string):string return horses[horse] or "WORLD_HOME" end
	local function pending(owner:number):Ticket?
		local result=records[key(owner)]
		return if result and result.state=="transferindo" then result else nil
	end
	local function prepare(owner:number,origin:string,destination:string,list:{string},places:{[string]:number}): (Ticket?,string?)
		local target=Catalog.get(destination)
		if not target or not Catalog.canTravel(origin,destination,target.region,places) or where(owner)~=origin
			or pending(owner) or #list>2 then return nil,"blocked" end
		local seen: {[string]:boolean}={}
		for _, id in ipairs(list) do
			if seen[id] or not validId(id) or not ports.owns(owner,id) or not ports.eligible(owner,id) or horseAt(id)~=origin then
				return nil,"blocked"
			end
			seen[id]=true
		end
		local receipt=ports.id()
		assert(validId(receipt),"identificador de viagem inválido")
		local ticket=rowCopy({id=receipt,owner=owner,origin=origin,destination=destination,region=target.region,
			horses=list,expires=ports.now()+240,state="transferindo"})
		records[key(owner)]=ticket
		return ticket,nil
	end
	local function receive(owner:number,id:string,current:string):(boolean,string?)
		local known=records[key(owner)]
		if not known or known.id~=id or known.destination~=current then return false,"blocked" end
		if known.state=="concluida" then return true,nil end
		if known.state~="transferindo" or ports.now()>=known.expires or where(owner)~=known.origin then return false,"blocked" end
		for _, horse in ipairs(known.horses) do
			if not ports.owns(owner,horse) or horseAt(horse)~=known.origin then return false,"blocked" end
		end
		for _, horse in ipairs(known.horses) do horses[horse]=current end
		players[key(owner)]=current
		records[key(owner)]=rowCopy(known,"concluida")
		return true,nil
	end
	local function recover(owner:number,current:string,expiredOnly:boolean):boolean
		local row=pending(owner)
		if not row or row.origin~=current or (expiredOnly and ports.now()<row.expires) then return false end
		records[key(owner)]=rowCopy(row,"cancelada")
		return true
	end
	local function snapshot() return {schemaVersion=1,tickets=table.clone(records),players=table.clone(players),horses=table.clone(horses)} end
	local function restore(value:unknown?)
		if value==nil then records={};players={};horses={};return end
		assert(type(value)=="table","snapshot de viagem inválido")
		local data=value :: typeof(snapshot())
		assert(data.schemaVersion==1 and type(data.tickets)=="table" and type(data.players)=="table" and type(data.horses)=="table")
		local checked: {[string]:Ticket}={}
		local function knownMap(id:string):boolean
			local map=Catalog.get(id)
			return map~=nil and map.ready
		end
		for id,place in pairs(data.players) do assert(type(id)=="string" and id:match("^%d+$") and knownMap(place)) end
		for id,place in pairs(data.horses) do assert(type(id)=="string" and validId(id) and knownMap(place)) end
		for id,row in pairs(data.tickets) do
			assert(type(id)=="string" and id==key(row.owner) and row.owner>0 and row.owner%1==0 and validId(row.id))
			assert(knownMap(row.origin) and knownMap(row.destination) and row.origin~=row.destination
				and assert(Catalog.get(row.destination)).region==row.region and row.expires>=0 and row.expires%1==0)
			assert(row.state=="transferindo" or row.state=="concluida" or row.state=="cancelada")
			assert((data.players[id] or "WORLD_HOME")== (if row.state=="concluida" then row.destination else row.origin))
			assert(type(row.horses)=="table" and #row.horses<=2)
			local unique: {[string]:boolean}={}
			for index,horse in pairs(row.horses) do
				assert(type(index)=="number" and index%1==0 and index>=1 and index<=#row.horses and validId(horse) and not unique[horse])
				unique[horse]=true
			end
			checked[id]=rowCopy(row)
		end
		records,players,horses=checked,table.clone(data.players),table.clone(data.horses)
	end
	return table.freeze({prepare=prepare,receive=receive,recover=recover,pending=pending,where=where,horseAt=horseAt,snapshot=snapshot,restore=restore})
end
local function allowsWriter(value:unknown?,map:string,now:number):boolean
	if value==nil then return true end
	if type(value)~="table" then return false end
	local data=value :: {tickets: {[string]:Ticket}}
	if type(data.tickets)~="table" then return false end
	for _, row in pairs(data.tickets) do
		if type(row)~="table" or type(row.expires)~="number" then return false end
		if row.state=="transferindo" and row.expires>now and row.destination~=map then return false end
	end
	return true
end
return table.freeze({new=new,allowsWriter=allowsWriter})
