--!strict

local Shared = game:GetService("ReplicatedStorage").EquestrianShared
local Rules = require(Shared.world.PilotRules)
local Vale = require(Shared.world.Vale)
local Layout = require(Shared.world.RuralLayout)
local Budget = require(Shared.world.ValeBudget)
local Market = require(Shared.universe.MarketPlan)
local World = require(Shared.universe.WorldCatalog)
local Specialty=require(Shared.career.SpecialtyPlan)
local Residents=require(Shared.living.Residents)
local Sim=require(Shared.living.Simulation)
local Plan = require(Shared.world.BuildingPlan)
local Items = require(Shared.catalog.ItemCatalog)
local Map = require(script.Parent.ValeService)
local Mount = require(script.Parent.PilotMountService)
local Clock = require(script.Parent.ClockService)
local Profiles = require(Shared.world.PilotProfiles)
local Training = require(script.Parent.Parent.training.TrainingService)
local Property = require(script.Parent.Parent.properties.PropertyService)
local Registry = require(script.Parent.Parent.horses.HorseRegistryService)
local Care = require(script.Parent.Parent.care.HorseCareService)
local Breeding = require(script.Parent.Parent.breeding.BreedingService)
local Economy = require(script.Parent.Parent.economy.EconomyService)

export type Intent = { read kind: string, read target: string, read reference: string?, read requestId: string }
local skins: { [string]: Color3 } = { terra=Color3.fromRGB(155,103,75), verde=Color3.fromRGB(224,174,134), azul=Color3.fromRGB(91,59,45) }
table.freeze(skins)
local function new(root: Folder, available: (number) -> boolean, navigate: (Player,string,string?) -> (),
	experimentalCapture: boolean, ownerOf: (Player) -> number?, playerFor: (number) -> Player?,
	context: World.Map?, horseHere: ((string)->boolean)?)
	local rides = Mount.new(root,available,ownerOf,playerFor)
	local isMarket=context~=nil and context.id=="WORLD_MARKET"
	local isWild=context~=nil and context.id=="WORLD_WILD"
	local specialty = if context then Specialty.get(context.id) else nil
	local isTrainingCenter = context ~= nil and context.id == "WORLD_TRAINING"
	type Vendor = {read title:string,read key:string,read route:string,read x:number,read z:number}
	local shops: {Vendor}={}
	if isMarket then
		for _, row in ipairs(Market.vendors) do table.insert(shops,row) end
	elseif not context then
		for _, row in ipairs(Layout.vendors) do table.insert(shops,row) end
	end
	local function positionFor(owner: number): Vector3?
		local player = playerFor(owner)
		local character = player and player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local human = character and character:FindFirstChildOfClass("Humanoid")
		return if root and root:IsA("BasePart") and human and human.Health>0 then root.Position else nil
	end
	local function near(owner: number, x: number, z: number, length: number): boolean
		local p = positionFor(owner)
		return p~=nil and math.abs(p.Y-20)<13 and (Vector2.new(p.X-x,p.Z-z)).Magnitude<=length
	end
	local profiles = Profiles.new()
	local clock = Clock.start(root,if context then context.seed else Vale.seed,context~=nil,if context then context.climate else nil)
	local owners: { [number]: number } = {}
	local slots: { [number]: number } = {}
	local plots: { [number]: Folder } = {}
	local homes: { [number]: number } = {}
	local occupied: { [number]: number } = {}
	local horseSlots=Budget.configure(nil,root:GetAttribute("ValeHorseSlots"),nil).horses
	local wildModels: { [string]: Model } = {}
	local last = 0
	local course: { [number]: { horse: string, id: string, activity: string, last: Vector3?, meters: number, ticks: number } } = {}
	local function material(p: Plan.Piece): (Color3, Enum.Material)
		if p.kind=="bebedouro" then return Color3.fromRGB(60,111,123),Enum.Material.Metal end
		if p.kind=="lampiao" then return Color3.fromRGB(251,200,109),Enum.Material.Wood end
		if p.kind=="jardim" then return Color3.fromRGB(86,109,57),Enum.Material.Grass end
		if p.kind=="piso" then return Color3.fromRGB(163,128,91),Enum.Material.Slate end
		return Color3.fromRGB(101,66,42),Enum.Material.WoodPlanks
	end
	local function draw(owner: number)
		local slot = owners[owner]
		local plot = plots[owner]
		if not slot or not plot then return end
		local folder = plot:FindFirstChild("Personalizacao")
		if folder then folder:Destroy() end
		folder = Instance.new("Folder")
		folder.Name,folder.Parent = "Personalizacao",plot
		local lot = Vale.lots[slot]
		for _, p in ipairs(profiles.snapshot(owner).pieces) do
			local d = Plan.designs[p.kind]
			local color, mat = material(p)
			local cf = CFrame.new(lot.x+p.x,18+d.y/2,lot.z+p.z)*CFrame.Angles(0,p.rotation*math.pi/2,0)
			local prop = Map.part(folder,p.id,Vector3.new(d.x,d.y,d.z),cf,color,mat,p.kind~="jardim")
			prop.CanQuery = true
			if p.kind=="lampiao" then
				local light = Instance.new("PointLight")
				light.Color,light.Range,light.Brightness,light.Parent = color,12,1,prop
			elseif p.kind=="baia" then
				prop.CanCollide = false
				prop.Transparency = 1
				for _, side in ipairs({-1,1}) do
					Map.part(folder,p.id.."_parede",Vector3.new(0.45,5.5,d.z),cf*CFrame.new(side*(d.x/2-0.22),-0.2,0),color,mat,true)
				end
				Map.part(folder,p.id.."_telhado",Vector3.new(d.x,.42,d.z),cf*CFrame.new(0,d.y/2-0.22,0),Color3.fromRGB(141,72,54),Enum.Material.Slate,true)
			end
		end
	end
	local function appearance(player: Player)
		local owner = ownerOf(player)
		if not owner then return end
		local data = profiles.snapshot(owner)
		local character = player.Character
		if not data.name or not data.look or not character then return end
		player:SetAttribute("ValeCharacter",Profiles.names[data.name])
		local body = character:FindFirstChildOfClass("BodyColors") or Instance.new("BodyColors")
		local skin = skins[data.look] or skins.terra
		body.HeadColor3,body.LeftArmColor3,body.RightArmColor3 = skin,skin,skin
		body.TorsoColor3 = if data.look=="verde" then Color3.fromRGB(76,105,70) elseif data.look=="azul" then Color3.fromRGB(65,97,145) else Color3.fromRGB(141,73,50)
		body.LeftLegColor3,body.RightLegColor3,body.Parent = Color3.fromRGB(64,53,43),Color3.fromRGB(64,53,43),character
		local hum = character:FindFirstChildOfClass("Humanoid")
		if hum then hum.DisplayName = Profiles.names[data.name] end
	end
	local function assign(player: Player)
		local owner = ownerOf(player)
		if not owner or owners[owner] then return end
		local i = if context then nil else Rules.slot(slots,#Vale.lots)
		if i then
			local lot = Vale.lots[i]
				owners[owner],slots[i] = i,owner
				local folder = Instance.new("Folder")
				folder.Name = lot.id
				folder:SetAttribute("OwnerUserId",player.UserId)
				folder:SetAttribute("PropertyId",Property.findId(owner))
				folder.Parent, plots[owner] = root,folder
				player:SetAttribute("ValePropertyId",Property.findId(owner))
				player:SetAttribute("ValeLotX",lot.x)
				player:SetAttribute("ValeLotZ",lot.z)
				Map.sign(folder,Vector3.new(lot.x,20,lot.z+lot.b+2),"Haras de "..player.DisplayName)
				draw(owner)
		end
		appearance(player)
		if not isWild and (not specialty or isTrainingCenter) and not homes[owner] then
			local home = Rules.slot(occupied,horseSlots)
			if home then
				local x,z = Rules.home(home)
				if isMarket then x=-61+(home-1)%3*6;z=19+math.floor((home-1)/3)*7 end
				if isTrainingCenter then
					x,z = -54 + (home-1)%4*7, 89 + math.floor((home-1)/4)*7
				end
				occupied[home],homes[owner] = owner,home
				rides.add(owner,Vector3.new(x,if home<=3 and not isMarket then 18.35 else 18,z),horseHere)
			end
		end
	end
	local servicePrompts: {[string]:ProximityPrompt}={}
	for _, npc in ipairs(shops) do
		local body = Map.box(root,npc.title,npc.x,20,npc.z,1.6,2.4,0.9,Color3.fromRGB(83,112,89),Enum.Material.SmoothPlastic,true)
		if isMarket then
			body.Transparency,body.CanCollide,body.CanQuery=1,false,false
		else
			Map.box(root,"Chapéu",npc.x,21.9,npc.z,1.45,.32,1.25,Color3.fromRGB(105,71,40),Enum.Material.Wood,true)
			Map.box(root,"Cabeça",npc.x,21.35,npc.z,1.05,1.0,.88,Color3.fromRGB(191,133,95),Enum.Material.SmoothPlastic,true)
		end
		Map.sign(root,Vector3.new(npc.x,22,npc.z),npc.title)
		local prompt=Instance.new("ProximityPrompt")
		prompt.ActionText,prompt.ObjectText,prompt.MaxActivationDistance=if isMarket then "Atendimento 24 h" else "Conversar",npc.title,10
		prompt.Parent=body
		servicePrompts[npc.key]=prompt
		prompt.Triggered:Connect(function(player)
			local owner = ownerOf(player)
			if owner and available(owner) and near(owner,npc.x,npc.z,11) then navigate(player,npc.route,npc.key) end
		end)
	end
	local depot=Layout.site.deposito
	local depotEntrance=Vector3.new(depot.x,20,depot.z-depot.d/2-1.5)
	if specialty then
		local post=Map.box(root,specialty.title,specialty.x+4,19,specialty.z,0.65,2,0.65,
			Color3.fromRGB(105,71,40),Enum.Material.Wood,false)
		local prompt=Instance.new("ProximityPrompt")
		prompt.ActionText,prompt.ObjectText,prompt.MaxActivationDistance="Abrir painel",specialty.title,9
		prompt.Parent=post
		prompt.Triggered:Connect(function(player)
			local owner = ownerOf(player)
			if owner and available(owner) and near(owner,specialty.x+4,specialty.z,10) then
				navigate(player,specialty.route,nil)
			end
		end)
	end
	if not isMarket and not isWild and not specialty then
		local post=Map.part(root,"Acesso ao depósito",Vector3.new(1,2,1),CFrame.new(depotEntrance),
			Color3.fromRGB(105,71,40),Enum.Material.Wood,false)
		local depotPrompt=Instance.new("ProximityPrompt")
		depotPrompt.ActionText,depotPrompt.ObjectText,depotPrompt.MaxActivationDistance="Abrir estoque","Depósito de alimentos",9
		depotPrompt.Parent=post
		depotPrompt.Triggered:Connect(function(player)
			local owner=ownerOf(player)
			if owner and available(owner) and near(owner,depotEntrance.X,depotEntrance.Z,10) then navigate(player,"property",nil) end
		end)
	end
	local function merchant(owner: number, item: string): boolean
		local rule=Items.get(item)
		if not rule then return false end
		local key=if rule.category=="food" then "food" elseif isMarket and rule.category=="care" then "care" else "gear"
		for _, vendor in ipairs(shops) do
			if vendor.key==key then return near(owner,vendor.x,vendor.z,14) end
		end
		return false
	end
	local function atSpecialtyDesk(owner: number): boolean
		return specialty ~= nil and near(owner, specialty.x+4, specialty.z, 13)
	end

	local function atProperty(owner: number): boolean
		if isMarket then return false end
		local slot = owners[owner]
		local lot = if slot then Vale.lots[slot] else nil
		return near(owner,-112,52,31) or near(owner,depotEntrance.X,depotEntrance.Z,12) or (lot~=nil and near(owner,lot.x,lot.z,27))
	end
	local mountedActivities: { [string]: boolean } = {resistencia=true,velocidade=true,marcha_picada=true}
	table.freeze(mountedActivities)
	local function trainingPosition(owner: number, horse: string, mounted: boolean): Vector3?
		local position,playerPosition = rides.horsePosition(owner,horse),positionFor(owner)
		if not position or not playerPosition or not near(owner,-42,96,24)
			or (Vector2.new(position.X+42,position.Z-96)).Magnitude>24 then return nil end
		local gait = rides.rideFor(owner,horse)
		if mounted then return if gait then position else nil end
		return if not gait and (position-playerPosition).Magnitude<=12 then playerPosition else nil
	end
	local function trainAllowed(owner: number, kind: string, horse: string, reference: string?): boolean
		local row = course[owner]
		if kind=="train" then
			return reference~=nil and trainingPosition(owner,horse,mountedActivities[reference]==true)~=nil
		end
		return row~=nil and row.horse==horse and row.id==reference and Rules.completed(row)
			and trainingPosition(owner,horse,mountedActivities[row.activity]==true)~=nil
	end
	local function apply(owner: number, input: Intent): (boolean, string?)
		local player = playerFor(owner)
		if not player then return false,"unavailable" end
		local target, reference = input.target, input.reference
		if input.kind=="avatar" then
			if not reference or not profiles.choose(owner,target,reference) then return false,"blocked" end
			appearance(player)
			return true,nil
		end
		if input.kind=="purchase_prospect" then
			local seller=shops[3]
			if target~="potro_vale" or not seller or not near(owner,seller.x,seller.z,14) or profiles.snapshot(owner).prospect
				or not Registry.canAcquire(owner) then return false,"blocked" end
			if Economy.balance(owner)<380 then return false,"insufficient_funds" end
			Economy.debit(owner,"potro_"..input.requestId,"improvement",380)
			local row = Registry.create(owner,{name="Brisa",breedId="mangalarga_marchador",sex="mare",
				bornAt=math.max(0,os.time()-90*86400),coatId="castanho",markings={},heightCm=150,weightKg=420,
				temperamentId="calmo",attributes={speed=27,endurance=33,agility=28}})
			Breeding.enroll(owner,row.id)
			Care.create(owner,row.id)
			profiles.recordProspect(owner,row.id)
			return true,nil
		end
		local slot = owners[owner]
		if not slot or target~=Property.findId(owner) then return false,"not_owner" end
		local lot = Vale.lots[slot]
		if not near(owner,lot.x,lot.z,27) then return false,"blocked" end
		if input.kind=="remove_decor" then
			if not reference or not profiles.remove(owner,reference) then return false,"blocked" end
		elseif input.kind=="decorate" then
			if not reference then return false,"blocked" end
			local kind, location=reference:match("^([a-z]+)_(.+)$")
			local design = kind and Plan.designs[kind]
			if not kind or not design or not location then return false,"blocked" end
			local x,z,rot = Plan.decode(location)
			if not x or not z or not rot then return false,"blocked" end
			local row = Property.dashboard(owner,owner)
			local area = 12+2*row.level
			local piece = {id=input.requestId,kind=kind,x=x,z=z,rotation=rot}
			if not Plan.allowed(profiles.snapshot(owner).pieces,piece,area) then return false,"blocked" end
			if Economy.balance(owner)<design.price then return false,"insufficient_funds" end
			local params = OverlapParams.new()
			params.FilterType=Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances={assert(plots[owner]),assert(player.Character)}
			params.RespectCanCollide=true
			local cf=CFrame.new(lot.x+x,18+design.y/2,lot.z+z)*CFrame.Angles(0,rot*math.pi/2,0)
			if #workspace:GetPartBoundsInBox(cf,Vector3.new(design.x,design.y,design.z),params)>0 then return false,"blocked" end
			Economy.debit(owner,"vale_"..input.requestId,"improvement",design.price)
			assert(profiles.add(owner,piece,area),"decoração alterada durante aplicação")
		else return false,"unavailable" end
		draw(owner)
		return true,nil
	end
	local function access(owner: number, region: string, _strict: boolean): boolean
		return experimentalCapture and region=="campos" and available(owner) and near(owner,107,37,49)
	end
	local function presence(owner: number, id: string, region: string): { distance: number, present: boolean, visible: boolean }?
		if not access(owner,region,true) then return nil end
		local model,p = wildModels[id],positionFor(owner)
		local base = model and model.PrimaryPart
		if not p or not base then return nil end
		local player = playerFor(owner)
		local character = player and player.Character
		if not character then return nil end
		local params=RaycastParams.new()
		params.FilterType=Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances={character,model}
		params.RespectCanCollide=true
		local delta = base.Position-p
		return {distance=delta.Magnitude,visible=workspace:Raycast(p,delta,params)==nil,present=true}
	end
	local function showWild(id: string, behavior: string, index: number, tick: number)
		local x = 102+index*8
		local z = 36+index*5
		if behavior=="fleeing" then x+=math.cos(tick)*13; z-=8
		elseif behavior=="walking" then z+=math.sin(tick/5)*5 end
		local cell = Vale.sample(Vale.seed,x,z)
		local pos = Vector3.new(x,cell.height+2.9,z)
		local model=wildModels[id]
		if model then model:PivotTo(CFrame.new(pos))
		else
			model = Mount.visual(root,id,CFrame.new(pos))
			wildModels[id] = model
			model.Name = "Cavalo selvagem provisório"
			assert(model.PrimaryPart):SetAttribute("ValeEncounter",id)
			local prompt=Instance.new("ProximityPrompt")
			prompt.ActionText,prompt.ObjectText,prompt.MaxActivationDistance="Observar","Cavalo selvagem provisório",12
			prompt.Parent=model.PrimaryPart
			prompt.Triggered:Connect(function(player)
				local owner = ownerOf(player)
				if owner and access(owner,"campos",true) then navigate(player,"exploration",id) end
			end)
		end
		model:SetAttribute("ValeBehavior",behavior)
	end
	local function sweepWild(keep: { [string]: boolean })
		for id,model in pairs(wildModels) do if not keep[id] then model:Destroy(); wildModels[id]=nil end end
	end
	local function step(dt: number)
		rides.step(dt)
		local now = workspace:GetServerTimeNow()
		if now-last<0.7 then return end
		last=now
		clock(now)
		local calendar=Sim.calendar(now)
		if root:GetAttribute("WorldDay")~=calendar.day then root:SetAttribute("WorldDay",calendar.day);root:SetAttribute("WorldSeason",calendar.season) end
		if isMarket then
			local anchor,cycle=root:GetAttribute("ClockAnchor"),root:GetAttribute("CycleSeconds")
			if type(anchor)=="number" and type(cycle)=="number" then
				local shift=World.shift(((now-anchor)%cycle)/cycle*24)
				if root:GetAttribute("ValeShift")~=shift then
					root:SetAttribute("ValeShift",shift)
					for _, vendor in ipairs(shops) do
						local resident=Residents.merchant(vendor.key,math.floor(((now-anchor)%cycle)/cycle*24))
						if resident then
							root:SetAttribute("Atendimento_"..vendor.key,resident.name)
							local prompt=servicePrompts[vendor.key]
							if prompt then prompt.ObjectText=resident.name.." · "..vendor.title end
						end
					end
				end
			end
		end
		if context and not isWild then rides.idle(now,tostring(root:GetAttribute("Weather") or "sol"),calendar.hour) end
		for owner in pairs(homes) do rides.refreshVitals(owner) end
		for owner,row in pairs(course) do
			local p = trainingPosition(owner,row.horse,mountedActivities[row.activity]==true)
			local gait,speed = rides.rideFor(owner,row.horse)
			if row.activity=="marcha_picada" and gait~=2 then p=nil end
			if row.activity=="velocidade" and (not speed or speed<16) then p=nil end
			if p and row.last then Rules.sample(row,(p-row.last).Magnitude,true) end
			row.last=p
		end
	end
	return table.freeze({
		rides=rides,profiles=profiles,assign=assign,appearance=appearance,merchant=merchant,atProperty=atProperty,
		atSpecialtyDesk = atSpecialtyDesk,
		atHorseMarket = function(owner: number): boolean
			for _, shop in ipairs(shops) do
				if shop.key == "horses" then return near(owner,shop.x,shop.z,14) end
			end
			return false
		end,
		apply=apply, trainAllowed=trainAllowed, mountedActivities=mountedActivities, access=access,presence=presence,showWild=showWild,sweepWild=sweepWild,
		step=step,captureEnabled=experimentalCapture,
		noteTraining=function(owner: number, horse: string)
			local current = Training.projection(owner,horse).active
			course[owner] = if current then {horse=horse,id=current.id,activity=current.activity,last=nil,meters=0,ticks=0} else nil
		end,
		release=function(owner: number)
			rides.remove(owner,"disconnected")
			if owners[owner] then slots[owners[owner]]=nil; owners[owner]=nil end
			if plots[owner] then plots[owner]:Destroy(); plots[owner]=nil end
			if homes[owner] then occupied[homes[owner]]=nil; homes[owner]=nil end
			course[owner]=nil
		end,
	})
end
export type Pilot = typeof(new(nil :: never,nil :: never,nil :: never,false,nil :: never,nil :: never,nil,nil))
return table.freeze({new=new})
