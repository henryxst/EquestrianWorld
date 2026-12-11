--!strict

local Plan=require("./TerritoryPlan")
local Catalog=require("../world/BuildingPlan")
type Piece=Plan.Piece
type Role="editor"|"visitor"
type Estate={owner:number,receipt:string,pieces:{Piece},members:{[string]:Role}}
type Payment={read balance:(number)->number,read debit:(number,string,number)->()}
local function identity(owner: number): boolean
	return owner>=1 and owner<=9_007_199_254_740_991 and owner%1==0
end
local function token(id: string):boolean return #id<=48 and id:match("^[%w][%w_%-]*$")~=nil end

local function new(pay: Payment)
	local estates: {[string]:Estate}={}
	local function inspect(id:string): Estate?
		local row=estates[id]
		if not row then return nil end
		return {owner=row.owner,receipt=row.receipt,pieces=table.clone(row.pieces),members=table.clone(row.members)}
	end
	local function buy(owner:number,id:string,receipt:string): (boolean,string?)
		local plot=Plan.lookup(id)
		if not plot or not identity(owner) or not token(receipt) then return false,"blocked" end
		local existing=estates[id]
		if existing then
			if existing.owner==owner and existing.receipt==receipt then return true,nil end
			return false,"blocked"
		end
		if pay.balance(owner)<plot.price then return false,"insufficient_funds" end
		pay.debit(owner,"plot_"..id.."_"..receipt,plot.price)
		estates[id]={owner=owner,receipt=receipt,pieces={},members={}}
		return true,nil
	end
	local function buyNeighbor(owner:number,id:string,receipt:string): (boolean,string?)
		local plot=Plan.lookup(id)
		if plot then
			for _, linked in ipairs(plot.neighbors) do
				local neighbor=estates[linked]
				if neighbor and neighbor.owner==owner then return buy(owner,id,receipt) end
			end
		end
		return false,"not_owner"
	end
	local function assign(owner:number,id:string,member:number,role:string): boolean
		local row=estates[id]
		if not row or row.owner~=owner or not identity(member) or member==owner then return false end
		local key=string.format("%.0f",member)
		if role=="none" then row.members[key]=nil;return true end
		if role~="editor" and role~="visitor" then return false end
		local count=0
		for _ in pairs(row.members) do count+=1 end
		if count>=12 and row.members[key]==nil then return false end
		row.members[key]=role
		return true
	end
	local function permitted(owner:number,row:Estate):boolean
		return row.owner==owner or row.members[string.format("%.0f",owner)]=="editor"
	end
	local function construct(owner:number,id:string,piece:Piece): (boolean,string?)
		local row,plot=estates[id],Plan.lookup(id)
		if not plot or not row or not permitted(owner,row) then return false,"not_owner" end
		local design=Catalog.designs[piece.kind]
		if not design or not token(piece.id) or not Plan.allowed(plot,row.pieces,piece) then return false,"blocked" end
		if pay.balance(owner)<design.price then return false,"insufficient_funds" end
		pay.debit(owner,"piece_"..id.."_"..piece.id,design.price)
		table.insert(row.pieces,table.freeze(table.clone(piece)))
		return true,nil
	end
	local function change(owner:number,id:string,pieceId:string,variant:Piece?): (boolean,string?)
		local row,plot=estates[id],Plan.lookup(id)
		if not plot or not row or not permitted(owner,row) then return false,"not_owner" end
		for index,piece in ipairs(row.pieces) do
			if piece.id==pieceId then
				if not variant then table.remove(row.pieces,index);return true,nil end
				if variant.id~=pieceId or variant.kind~=piece.kind or not Plan.allowed(plot,row.pieces,variant,true) then return false,"blocked" end
				row.pieces[index]=table.freeze(table.clone(variant))
				return true,nil
			end
		end
		return false,"blocked"
	end
	local function snapshot()
		local result: {[string]:Estate}={}
		for id in pairs(estates) do result[id]=assert(inspect(id)) end
		return {schemaVersion=1,region=Plan.region,territorialVersion=Plan.version,estates=result}
	end
	local function restore(value:unknown?)
		if value==nil then estates={};return end
		assert(type(value)=="table","território inválido")
		local data=value :: typeof(snapshot())
		assert(data.schemaVersion==1 and data.territorialVersion==Plan.version and data.region==Plan.region and type(data.estates)=="table")
		local checked: {[string]:Estate}={}
		for id,row in pairs(data.estates) do
			local plot=assert(Plan.lookup(id))
			assert(type(row)=="table" and type(row.owner)=="number" and identity(row.owner) and type(row.receipt)=="string" and token(row.receipt))
			assert(type(row.pieces)=="table" and #row.pieces<=24 and type(row.members)=="table")
			local pieces: {Piece}={}
			local count=0
			for i in pairs(row.pieces) do count+=1;assert(count<=24 and type(i)=="number" and i%1==0 and i>=1 and i<=#row.pieces) end
			assert(count==#row.pieces)
			for _, piece in ipairs(row.pieces) do
				assert(type(piece)=="table" and type(piece.id)=="string" and token(piece.id) and Plan.allowed(plot,pieces,piece))
				table.insert(pieces,table.freeze({id=piece.id,kind=piece.kind,x=piece.x,z=piece.z,rotation=piece.rotation,material=piece.material,color=piece.color}))
			end
			local members: {[string]:Role}={}
			count=0
			for key,role in pairs(row.members) do
				count+=1
				local number=tonumber(key)
				assert(count<=12 and number and identity(number) and number~=row.owner and key==string.format("%.0f",number)
					and (role=="editor" or role=="visitor"))
				members[key]=role
			end
			checked[id]={owner=row.owner,receipt=row.receipt,pieces=pieces,members=members}
		end
		estates=checked
	end
	return table.freeze({buy=buy,buyNeighbor=buyNeighbor,inspect=inspect,assign=assign,construct=construct,change=change,snapshot=snapshot,restore=restore})
end
return table.freeze({new=new})
