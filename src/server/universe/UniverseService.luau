--!strict

local Http=game:GetService("HttpService")
local Players=game:GetService("Players")
local Shared=game:GetService("ReplicatedStorage").EquestrianShared
local World=require(Shared.universe.WorldCatalog)
local Plan=require(Shared.universe.TerritoryPlan)
local Model=require(Shared.interface.InterfaceModel)
local Economy=require(script.Parent.Parent.economy.EconomyService)
local Registry=require(script.Parent.Parent.horses.HorseRegistryService)
local Care=require(script.Parent.Parent.care.HorseCareService)
local Training=require(script.Parent.Parent.training.TrainingService)
local Estate=require(Shared.universe.TerritoryState)
local Travel=require(Shared.universe.TravelState)
local Scene=require(script.Parent.EstateSceneService)
local Pieces=require(script.Parent.Parent.world.RuralPieces)

local function field(label:string,value:string|number):Model.Field return {label=label,value=tostring(value)} end
local function action(kind:Model.ActionKind,target:string,label:string,reference:string?,confirmation:string?):Model.Action
	return {kind=kind,target=target,label=label,reference=reference,confirmation=confirmation,blocked="Aguarda autorização."}
end

local Vale = require(Shared.world.Vale)

local function new(world: World.Map,root: Folder, places:{[string]:number}, durable: boolean, playerFor:(number)->Player?,
	navigate:(Player,Model.Route,string?)->(),ready:(number)->boolean,ownerOf:(Player)->number?)
	local territory=Estate.new({balance=Economy.balance,debit=function(owner,id,amount) Economy.debit(owner,id,"improvement",amount) end})
	local travel=Travel.new({now=function() return os.time() end,id=function() return Http:GenerateGUID(false) end,
		owns=function(owner,id) return Registry.get(owner,id)~=nil end,
		eligible=function(owner,id)
			local entry=Registry.get(owner,id)
			return entry~=nil and entry.state.health>=50 and Care.getBodyCondition(owner,id)~=nil
				and Training.projection(owner,id).active==nil
		end})
	local scene=if world.id=="WORLD_HOME" then Scene.new(root,territory,ownerOf) else nil

	local ground = if world.id=="WORLD_WILD" then Vale.sample(world.seed,world.exit.x,world.exit.z).height else 18
	local position=Vector3.new(world.exit.x,ground+1,world.exit.z)
	local station=Pieces.part(root,"Embarque",Vector3.new(2,3,.55),CFrame.new(position),Pieces.wood,Enum.Material.Wood,false)
	Pieces.sign(root,position+Vector3.new(0,2,0),"Transporte regional")
	Pieces.box(root,"Estrutura do reboque",position.X+8,position.Y,position.Z,4,2,8,Pieces.wood,Enum.Material.WoodPlanks)
	for _, offset in ipairs({-2.4,2.4}) do
		for _, side in ipairs({-1,1}) do
			local wheel=Pieces.part(root,"Roda",Vector3.new(.5,1.6,1.6),CFrame.new(position.X+8+side*2.1,position.Y-0.35,position.Z+offset),
				Color3.fromRGB(56,51,43),Enum.Material.SmoothPlastic,false)
			wheel.Shape=Enum.PartType.Cylinder
		end
	end
	local function atStation(player:Player):boolean
		local character=player.Character
		local humanoid=character and character:FindFirstChildOfClass("Humanoid")
		return character~=nil and humanoid~=nil and humanoid.Health>0
			and (character:GetPivot().Position-position).Magnitude<=13 and player:GetAttribute("ValeMounted")~=true
	end
	local prompt=Instance.new("ProximityPrompt")
	prompt.ActionText,prompt.ObjectText,prompt.MaxActivationDistance,prompt.Parent="Planejar viagem","Estação",10,station
	prompt.Triggered:Connect(function(player)
		local owner=ownerOf(player)
		if owner and ready(owner) and atStation(player) then navigate(player,"worldmap",nil) end
	end)

	local function restore(value:unknown?)
		if value==nil then territory.restore(nil);travel.restore(nil);return end
		assert(type(value)=="table","agregado de universo inválido")
		local data=value :: {schemaVersion:number,territory:unknown?,travel:unknown?}
		assert(data.schemaVersion==1,"versão do universo inválida")
		territory.restore(data.territory)
		travel.restore(data.travel)
	end

	local function apply(owner:number,request:Model.Intent):(boolean,string?)
		local player=playerFor(owner)
		if not player then return false,"unavailable" end
		if request.kind=="travel_request" then
			if not durable or #Players:GetPlayers()~=1 or not atStation(player) then return false,"blocked" end
			local horses: {string}={}
			if request.reference then
				local first,second=request.reference:match("^([%w%-]+)_([%w%-]+)$")
				table.insert(horses,first or request.reference)
				if second then table.insert(horses,second) end
			end
			local ticket,reason=travel.prepare(owner,world.id,request.target,horses,places)
			return ticket~=nil,reason
		end
		if not scene then return false,"unavailable" end
		return scene.apply(owner,player,request)
	end

	local function read(owner:number,query:Model.Query):Model.Dataset
		local cards: {Model.Card}={}
		if query.route=="worldmap" then
			for _, map in ipairs(World.destinations) do
				local state=if map.id==world.id then "Local atual" elseif not durable or not places[map.id] then "Viagem indisponível nesta sessão"
					else "Embarque na estação"
				local commands: {Model.Action}={}
				if durable and World.canTravel(world.id,map.id,map.region,places) then
					table.insert(commands,action("travel_request",map.id,"Viajar sem cavalo",nil,"Preparar transferência para "..map.name.."?"))
					if query.active and Registry.get(owner,query.active) and travel.horseAt(query.active)==world.id then
						table.insert(commands,action("travel_request",map.id,"Levar cavalo ativo",query.active,"Viajar com o cavalo ativo?"))
						local second=query.subject
						if second and second~=query.active and not string.find(second,"_") and not string.find(query.active,"_")
							and #second+#query.active<=79 and Registry.get(owner,second) and travel.horseAt(second)==world.id then
							table.insert(commands,action("travel_request",map.id,"Levar os dois cavalos",query.active.."_"..second,
								"Viajar com o cavalo ativo e o selecionado na ficha?"))
						end
					end
				end
				table.insert(cards,{id=map.id,title=map.name,subtitle=state,fields={field("Sobre",map.description),
					field("Atividades",table.concat(map.activities," · ")),field("Capacidade prevista",map.capacity)},actions=commands})
			end
			local location=travel.where(owner)
			return {cards=cards,summary={field("Você está em",world.name),
				field("Haras de origem",if location=="WORLD_HOME" then "Vale Central" else "Vale Central · acesso pela estação")}}
		end
		if query.route=="territory" then
			if query.subject=="materials" then
				local designs=require(Shared.world.BuildingPlan).designs
				for code,spec in pairs(designs) do
					table.insert(cards,{id=code,title=spec.label,subtitle="Catálogo para construção no terreno",
						fields={field("Preço",Model.currency(spec.price)),field("Dimensões",string.format("%g × %g studs",spec.x,spec.z))}})
				end
				table.sort(cards,function(a:Model.Card,b:Model.Card) return a.title<b.title end)
				return {cards=cards}
			end
			for _, plot in ipairs(Plan.parcels) do
				if query.subject and query.subject~=plot.id then continue end
				local estate=territory.inspect(plot.id)
				local mine=estate~=nil and estate.owner==owner
				local canEdit=estate~=nil and (mine or estate.members[string.format("%.0f",owner)]=="editor")
				local commands: {Model.Action}={}
				if scene and not estate then
					table.insert(commands,action("plot_buy",plot.id,"Comprar terreno",nil,"Pagar "..Model.currency(plot.price).." pelo terreno?"))
					for _, neighbor in ipairs(plot.neighbors) do
						local nextDoor=territory.inspect(neighbor)
						if nextDoor and nextDoor.owner==owner then
							table.insert(commands,action("plot_expand",plot.id,"Expandir para este terreno",nil,"Adquirir parcela contígua?"))
							break
						end
					end
				elseif scene and canEdit then
					table.insert(commands,action("plot_select",plot.id,"Abrir modo de construção",nil,nil))
				end
				table.insert(cards,{id=plot.id,title=plot.name,link=if mine then ("property" :: Model.Route) else nil,
					subtitle=if mine then "Minha propriedade" elseif estate then "Ocupado" else "À venda",
					fields={field("Região","Vale Central"),field("Área territorial",math.floor(Plan.area(plot)).." studs²"),
						field("Área edificável",math.floor(Plan.buildableArea(plot)).." studs²"),field("Posição",string.format("X %d · Z %d",plot.x,plot.z)),field("Terreno",plot.terrain),
						field("Água",plot.water),field("Preço",Model.currency(plot.price)),field("Obras",if estate then #estate.pieces else 0)},
					actions=commands})
			end
			return {cards=cards,summary={field("Vale Central","Limites marcados no local. Compre ou construa estando no terreno.")}}
		end
		return {}
	end
	return table.freeze({apply=apply,read=read,restore=restore,territory=territory,travel=travel,durable=durable,world=world,
		rebuild=function() if scene then scene.rebuild() end end,
		snapshot=function() return {schemaVersion=1,territory=territory.snapshot(),travel=travel.snapshot()} end})
end

export type Universe=typeof(new(nil :: never,nil :: never,{},false,nil :: never,nil :: never,nil :: never,nil :: never))
return table.freeze({new=new})
