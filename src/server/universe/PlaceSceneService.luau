--!strict

local Shared=game:GetService("ReplicatedStorage").EquestrianShared
local Catalog=require(Shared.universe.WorldCatalog)
local Market=require(Shared.universe.MarketPlan)
local Specialty=require(Shared.career.SpecialtyPlan)
local Vale=require(script.Parent.Parent.world.ValeService)
local TerrainPlan=require(Shared.world.Vale)
local Rural=require(script.Parent.Parent.world.RuralBuildings)
local Pieces=require(script.Parent.Parent.world.RuralPieces)

local function build(map: Catalog.Map): Folder
	if map.id=="WORLD_HOME" then
		local root=Vale.build()
		root:SetAttribute("WorldId",map.id)
		root:SetAttribute("RegionId",map.region)
		return root
	end
	local root=if map.id=="WORLD_WILD" then Vale.build(true) else Instance.new("Folder")
	root.Name="ValeDosMarchadores"
	root:SetAttribute("WorldId",map.id)
	root:SetAttribute("Ready",false)
	root.Parent=workspace
	local plan = Specialty.get(map.id)
	if map.id=="WORLD_MARKET" then
		local grass=Color3.fromRGB(97,121,75)
		Pieces.box(root,"Campo comercial",0,16.5,0,140,3,118,grass,Enum.Material.Grass)
		for _, path in ipairs(Market.paving) do
			Pieces.box(root,path.title,path.x,17.94,path.z,path.w,0.19,path.d,Color3.fromRGB(151,114,83),Enum.Material.Ground)
		end
		for _,shop in ipairs(Market.shops) do
			Rural.house(root,shop)
			Pieces.sign(root,Vector3.new(shop.x,20,shop.z+shop.d/2+3),shop.role.." · atendimento 24 h")
		end
		Rural.house(root,Market.station)
		for _, x in ipairs({-59,-29,29,59}) do Pieces.lamp(root,Vector3.new(x,22,0)) end
		for _, x in ipairs({-60,-31,31,60}) do
			for _, z in ipairs({-43,45}) do
				Pieces.box(root,"Tronco",x,21.5,z,1.25,7,1.25,Pieces.wood,Enum.Material.Wood)
				local crown=Pieces.box(root,"Copa",x,25.5,z,8.5,6.5,8,Color3.fromRGB(66,98,58),Enum.Material.LeafyGrass,false)
				crown.Shape=Enum.PartType.Ball
			end
		end
	elseif plan then
		local land, arena = plan.ground, plan.arena
		local grass = Color3.fromRGB(97,121,75)
		local ground = Color3.fromRGB(151,114,83)
		Pieces.box(root,"Campo do centro",land.x,16.5,land.z,land.w,3,land.d,grass,Enum.Material.Grass)
		Pieces.box(root,"Caminho de manejo",plan.x,18.04,plan.z-12,11,.10,32,ground,Enum.Material.Ground)
		for _, row in ipairs(plan.facilities) do
			Rural.house(root,{id=row.id,title=row.title,pad=row.id,x=row.x,z=row.z,w=row.w,d=row.d,style="haras"})
			Pieces.sign(root,Vector3.new(row.x,20,row.z-row.d/2-3),row.title)
		end
		if arena then
			Pieces.box(root,"Piso de trabalho",arena.x,18.04,arena.z,arena.w-1,.10,arena.d-1,ground,Enum.Material.Ground)
			Rural.paddock(root,"arena",arena.x,arena.z,arena.w,arena.d,true)
		end
		Pieces.sign(root,Vector3.new(plan.x+6,20,plan.z),plan.title)
		Pieces.lamp(root,Vector3.new(plan.x-8,22,plan.z-8))
	elseif map.id~="WORLD_WILD" then
		Pieces.box(root,"Plataforma de revisão",0,17.5,0,40,1,40,Pieces.wood,Enum.Material.WoodPlanks)
		Pieces.sign(root,Vector3.new(0,22,-8),map.name.." · em desenvolvimento")
	end
	local spawn=Instance.new("SpawnLocation")
	spawn.Name,spawn.Anchored,spawn.Neutral,spawn.Transparency,spawn.Duration="Ponto de chegada",true,true,1,0
	local arrival=if map.id=="WORLD_WILD" then Vector3.new(map.arrival.x,TerrainPlan.sample(map.seed,map.arrival.x,map.arrival.z).height+0.65,map.arrival.z) elseif plan then Vector3.new(plan.x,18.65,plan.z-9) else Vector3.new(map.arrival.x,18.65,map.arrival.z)
	spawn.Size,spawn.Position,spawn.Parent=Vector3.new(8,0.5,8),arrival,root
	root:SetAttribute("Ready",true)
	return root
end

return table.freeze({build=build})
