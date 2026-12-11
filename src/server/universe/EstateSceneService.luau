--!strict

local Players=game:GetService("Players")
local Shared=game:GetService("ReplicatedStorage").EquestrianShared
local Plan=require(Shared.universe.TerritoryPlan)
local Build=require(Shared.world.BuildingPlan)
local Vale=require(Shared.world.Vale)
local Model=require(Shared.interface.InterfaceModel)
local Territory=require(Shared.universe.TerritoryState)
local Pieces=require(script.Parent.Parent.world.RuralPieces)
local Rural=require(script.Parent.Parent.world.RuralBuildings)

local colors={natural=Pieces.wood,oliva=Color3.fromRGB(108,122,75),terracota=Color3.fromRGB(153,86,56),creme=Pieces.white}
local materials={madeira=Enum.Material.WoodPlanks,pedra=Enum.Material.Cobblestone,tijolo=Enum.Material.Brick}
local function place(root: Folder, parent: Model, parcel: Plan.Plot, item: Plan.Piece,allowed:(Player)->boolean)
	local d=Build.designs[item.kind]
	local cf=CFrame.new(parcel.x+item.x,18,parcel.z+item.z)*CFrame.Angles(0,item.rotation*math.pi/2,0)
	local model=Instance.new("Model")
	model.Name=d.label
	model:SetAttribute("EstatePieceId",item.id)
	model:SetAttribute("EstateKind",item.kind)
	model.Parent=parent
	local color=colors[item.color]
	local material=materials[item.material]
	local function part(name:string,size:Vector3,x:number,y:number,z:number,collide:boolean?):Part
		return Pieces.part(model,name,size,cf*CFrame.new(x,y,z),color,material,collide)
	end
	if item.kind=="baia" or item.kind=="casa" or item.kind=="galpao" or item.kind=="enfermaria" then
		part("Piso",Vector3.new(d.x,.24,d.z),0,.12,0,false)
		for _, side in ipairs({-1,1}) do
			part("Lateral",Vector3.new(.42,d.y,d.z),side*(d.x/2-.21),d.y/2,0)
		end
		part("Fundo",Vector3.new(d.x,d.y,.42),0,d.y/2,d.z/2-.21)
		local roof=part("Cobertura",Vector3.new(d.x,.42,d.z),0,d.y-.21,0)
		roof.Color,roof.Material=Pieces.roof,Enum.Material.Slate
		if item.kind=="baia" then
			local door=part("Porta",Vector3.new(d.x-.88,2.6,.34),0,1.3,-d.z/2+.27)
			Rural.installDoor(door,root,"Baia do haras",true,allowed)
		end
	elseif item.kind=="cerca" then
		for _, y in ipairs({.82,2.11}) do part("Travessa",Vector3.new(d.x,.32,d.z),0,y,0) end
		for _, x in ipairs({-d.x/2+.2,d.x/2-.2}) do part("Mourão",Vector3.new(.42,d.y,.48),x,d.y/2,0) end
	elseif item.kind=="porteira" then
		local door=part(d.label,Vector3.new(d.x,d.y,d.z),0,d.y/2,0)
		Rural.installDoor(door,root,"Porteira do haras",true,allowed)
	elseif item.kind=="lampiao" then
		part("Poste",Vector3.new(.32,d.y,.32),0,d.y/2,0,false)
		Pieces.lamp(model,(cf*CFrame.new(0,d.y,0)).Position)
	else
		local object=part(d.label,Vector3.new(d.x,d.y,d.z),0,d.y/2,0,item.kind~="jardim" and item.kind~="piso" and item.kind~="piso_pista")
		object.CanQuery=true
	end
end

local function new(root: Folder, state: typeof(Territory.new(nil :: never)),ownerOf:(Player)->number?)
	local models: {[string]:Model}={}
	local function draw(id:string)
		local plot=assert(Plan.lookup(id))
		local existing=models[id]
		if existing then existing:Destroy() end
		local folder=Instance.new("Model")
		folder.Name=plot.name
		folder:SetAttribute("EstatePlotId",id)
		local record=state.inspect(id)
		folder:SetAttribute("EstateOwnerId",if record then record.owner else nil)
		local label=if record then "Haras particular" else "Terreno disponível"
		Pieces.sign(folder,Vector3.new(plot.x,20.5,plot.z-3),plot.name.." · "..label)
		for _, dx in ipairs({-plot.a+plot.cut,plot.a-plot.cut}) do
			for _, dz in ipairs({-plot.territoryZ,plot.territoryZ}) do
				local y=Vale.sample(Vale.seed,plot.x+dx,plot.z+dz).height
				Pieces.box(folder,"Marco territorial",plot.x+dx,y+.65,plot.z+dz,.48,1.3,.48,Pieces.wood,Enum.Material.Wood,false)
			end
		end
		if record then
			local function allowed(p:Player):boolean
				local owner=ownerOf(p)
				local current=state.inspect(id)
				return owner~=nil and current~=nil and (current.owner==owner or current.members[string.format("%.0f",owner)]~=nil)
			end
			for _, item in ipairs(record.pieces) do place(root,folder,plot,item,allowed) end
		end
		models[id],folder.Parent=folder,root
	end
	local function rebuild()
		for _, plot in ipairs(Plan.parcels) do draw(plot.id) end
	end
	local function near(player: Player,id:string,limit:number):boolean
		local plot=Plan.lookup(id)
		local char=player.Character
		local rootPart=char and char:FindFirstChild("HumanoidRootPart")
		local humanoid=char and char:FindFirstChildOfClass("Humanoid")
		if not plot or not rootPart or not rootPart:IsA("BasePart") or not humanoid or humanoid.Health<=0 then return false end
		local at=rootPart.Position
		return math.abs(at.Y-18)<=10 and math.abs(at.X-plot.x)<=plot.a+limit and math.abs(at.Z-plot.z)<=plot.b+limit
	end
	local function selectPlot(player: Player,id:string)
		local plot=assert(Plan.lookup(id))
		player:SetAttribute("EstatePlot",id)
		local prior=player:GetAttribute("EstateEditorRevision")
		player:SetAttribute("EstateEditorRevision",if type(prior)=="number" then prior+1 else 1)
		player:SetAttribute("ValeLotX",plot.x)
		player:SetAttribute("ValeLotZ",plot.z)
	end
	local function volumeFree(id:string,piece:Plan.Piece):boolean
		local plot=Plan.lookup(id)
		if not plot or not Build.designs[piece.kind] then return false end
		local w,d=Build.bounds(piece)
		local design=Build.designs[piece.kind]
		local center=Vector3.new(plot.x+piece.x,18+design.y/2,plot.z+piece.z)
		for _, visitor in ipairs(Players:GetPlayers()) do
			local humanoid=visitor.Character and visitor.Character:FindFirstChildOfClass("Humanoid")
			if humanoid and humanoid.Health>0 and visitor.Character then
				local at=visitor.Character:GetPivot().Position-center
				if math.abs(at.X)<w+1 and math.abs(at.Z)<d+1 and math.abs(at.Y)<design.y/2+2 then return false end
			end
		end
		local params=OverlapParams.new()
		params.FilterType=Enum.RaycastFilterType.Exclude
		params.RespectCanCollide=true
		local own=models[id]
		params.FilterDescendantsInstances=if own then {own} else {}
		params.MaxParts=1
		return #workspace:GetPartBoundsInBox(CFrame.new(center),Vector3.new(w*2,design.y,d*2),params)==0
	end
	local function apply(owner:number,player:Player,request:Model.Intent):(boolean,string?)
		local id= request.target
		if not near(player,id,5) then return false,"blocked" end
		local ok, reason = false,nil :: string?
		local ref=request.reference
		if request.kind=="plot_buy" or request.kind=="plot_expand" then
			if request.kind=="plot_buy" then ok,reason=state.buy(owner,id,request.requestId)
			else ok,reason=state.buyNeighbor(owner,id,request.requestId) end
			if ok then selectPlot(player,id) end
		elseif request.kind=="plot_access" and ref then
			local role,member=ref:match("^(%a+)_(%d+)$")
			local target=tonumber(member)
			ok=role~=nil and target~=nil and state.assign(owner,id,target,role)
		elseif request.kind=="plot_select" then
			local row=state.inspect(id)
			ok=row~=nil and (row.owner==owner or row.members[string.format("%.0f",owner)]=="editor")
			if ok then selectPlot(player,id) end
			return ok,if ok then nil else "not_owner"
		elseif request.kind=="estate_place" and ref then
			local kind,placement,mat,tone=ref:match("^([a-z_]+)_([pm]%d%d%d_[pm]%d%d%d_[0-3])_(%a+)_(%a+)$")
			local x,z,rotation=Plan.decode(placement or "")
			if kind and x and z and rotation and mat and tone then
				local piece={id=request.requestId,kind=kind,x=x,z=z,rotation=rotation,material=mat,color=tone}
				if volumeFree(id,piece) then ok,reason=state.construct(owner,id,piece) end
			end
		elseif request.kind=="estate_remove" and ref then
			ok,reason=state.change(owner,id,ref,nil)
		elseif request.kind=="estate_move" and ref then
			local element,placement,mat,tone=ref:match("^([%w%-]+)_([pm]%d%d%d_[pm]%d%d%d_[0-3])_(%a+)_(%a+)$")
			local x,z,rotation=Plan.decode(placement or "")
			local row=state.inspect(id)
			if element and x and z and rotation and mat and tone and row then
				for _, old in ipairs(row.pieces) do
					if old.id==element then
						local piece={id=element,kind=old.kind,x=x,z=z,rotation=rotation,material=mat,color=tone}
						if volumeFree(id,piece) then ok,reason=state.change(owner,id,element,piece) end
						break
					end
				end
			end
		end
		if ok then draw(id) end
		return ok,if ok then nil else reason or "blocked"
	end
	return table.freeze({rebuild=rebuild,apply=apply,near=near})
end
return table.freeze({new=new})
