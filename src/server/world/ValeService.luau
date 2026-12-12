--!strict

local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage").EquestrianShared.world
local Vale = require(Shared.Vale)
local Budget = require(Shared.ValeBudget)
local Layout = require(Shared.RuralLayout)
local Flora = require(Shared.ValeFlora)
local Pieces = require(script.Parent.RuralPieces)
local Rural = require(script.Parent.RuralBuildings)
local Foliage = require(script.Parent.FloraRenderer)
local MATERIALS = {
	capim=Enum.Material.Grass, terra=Enum.Material.Ground, terra_seca=Enum.Material.Sandstone,
	folhas=Enum.Material.LeafyGrass, lama=Enum.Material.Mud, areia=Enum.Material.Sand, rocha=Enum.Material.Rock,
}
local HEIGHT = 84

local function terrain(seed:number)
	local t, half, cell = Workspace.Terrain, Vale.size/2, 4
	local height = HEIGHT
	local regions: { Region3 } = {}
	for x=-half,half-1,32 do
		for z=-half,half-1,32 do
			local region = Region3.new(Vector3.new(x,0,z),Vector3.new(x+32,height,z+32))
			local channels=t:ReadVoxelChannels(region,cell,{"SolidOccupancy","LiquidOccupancy"})
			for _, channel in pairs(channels) do
				for _, column in ipairs(channel) do
					for _, layer in ipairs(column) do
						for _, used in ipairs(layer) do
							assert(used<=0,"Terreno preexistente no espaço reservado. Nenhum voxel foi escrito.")
						end
					end
				end
			end
			table.insert(regions,region)
		end
	end
	for _, region in ipairs(regions) do
		local lower = region.CFrame.Position-region.Size/2
		local materials, occupancies, liquids = {}, {}, {}
		for i=1,8 do
			materials[i],occupancies[i],liquids[i]={},{},{}
			for j=1,height/cell do materials[i][j],occupancies[i][j],liquids[i][j]={},{},{} end
			for k=1,8 do
				local c = Vale.sample(seed,lower.X+i*cell-2,lower.Z+k*cell-2)
				for j=1,height/cell do
					local base = (j-1)*cell
					local ground = math.clamp((c.height-base)/cell,0,1)
					local waterline = c.water
					local wet = waterline and math.clamp((waterline-base)/cell,0,1) or 0
					local groundMaterial=if not c.water and c.height-base>9 then Enum.Material.Ground else MATERIALS[c.material]
				materials[i][j][k]=if ground>0 then groundMaterial elseif wet>0 then Enum.Material.Water else Enum.Material.Air
					occupancies[i][j][k] = if ground > 0 then ground else wet
				end
			end
		end
		t:WriteVoxelChannels(region,cell,{SolidMaterial=materials,SolidOccupancy=occupancies,LiquidOccupancy=liquids})
	end
end

local function checkStructures()
	-- Spatial queries can omit preexisting objects with CanQuery=false.
	local reservation={x=0,z=0,w=Vale.size,d=Vale.size}
	for _, child in ipairs(Workspace:GetDescendants()) do
		if child:IsA("BasePart") and not child:IsA("Terrain") then
			local model=child:FindFirstAncestorOfClass("Model")
			if model and game:GetService("Players"):GetPlayerFromCharacter(model) then continue end
			local cf, half=child.CFrame,child.Size/2
			local right, up, forward=cf.RightVector,cf.UpVector,cf.LookVector
			local y=math.abs(right.Y)*half.X+math.abs(up.Y)*half.Y+math.abs(forward.Y)*half.Z
			if cf.Y+y>0 and cf.Y-y<HEIGHT then
				local footprint={x=cf.X,z=cf.Z,
					w=2*(math.abs(right.X)*half.X+math.abs(up.X)*half.Y+math.abs(forward.X)*half.Z),
					d=2*(math.abs(right.Z)*half.X+math.abs(up.Z)*half.Y+math.abs(forward.Z)*half.Z)}
				assert(not Layout.overlaps(reservation,footprint,0),
					"Há construções no volume reservado do Vale. Abra o place limpo.")
			end
		end
	end
end

local function build(reserve: boolean?): Folder
	local found=Workspace:FindFirstChild("ValeDosMarchadores")
	if found then
		assert(found:IsA("Folder") and found:GetAttribute("ValeSchema")==2 and found:GetAttribute("Ready"),
			"Vale incompatível ou geração incompleta. Reinicie em um place limpo.")
		return found
	end
	checkStructures()
	local started=os.clock()
	local budget=Budget.configure(game:GetAttribute("EquestrianValePlants"),game:GetAttribute("EquestrianValeHorses"),
		game:GetAttribute("EquestrianValeGenerationBudgetMs"))
	local world=Instance.new("Folder")
	world.Name="ValeDosMarchadores"
	world:SetAttribute("ValeSchema",2)
	world.Parent=Workspace
	local seed=if reserve then 1834 else Vale.seed
	terrain(seed)
	local b=Vale.bridge
	Rural.bridge(world,b.x,b.z,b.length,b.width,b.height)
	if reserve then
		for _, marker in ipairs({{x=-94,z=18,name="Mirante da Reserva"},{x=94,z=42,name="Vargem · observação"},{x=-128,z=-12,name="Encosta · observação"}}) do
			Pieces.sign(world,Vector3.new(marker.x,Vale.sample(seed,marker.x,marker.z).height+2,marker.z),marker.name)
		end
	else
	for _, house in ipairs(Layout.houses) do Rural.house(world,house) end
	for _, pen in ipairs(Layout.paddocks) do Rural.paddock(world,pen.id,pen.x,pen.z,pen.w,pen.d,pen.gate) end
	local location=Layout.spawn
	local spawn=Instance.new("SpawnLocation")
	spawn.Name,spawn.Size,spawn.Position,spawn.Anchored,spawn.Transparency="Entrada do Vale",
		Vector3.new(location.w,0.5,location.d),Vector3.new(location.x,19,location.z),true,1
	spawn.Neutral,spawn.Duration,spawn.Parent=true,0,world
	for _, point in ipairs(Layout.signs) do
		Pieces.sign(world,Vector3.new(point.x,Vale.sample(Vale.seed,point.x,point.z).height+2,point.z),point.title)
	end
	for _, point in ipairs(Vale.interest) do
		local elevation=Vale.sample(Vale.seed,point.x,point.z).height
		Pieces.sign(world,Vector3.new(point.x+3,elevation+2,point.z),point.title)
	end
	end
	local ruralParts=0
	for _, instance in ipairs(world:GetDescendants()) do
		if instance:IsA("BasePart") then ruralParts+=1 end
	end
	if ruralParts>budget.ruralParts then warn("Vale excedeu o orçamento de peças rurais:",ruralParts) end
	local plants=Flora.plan(seed,budget)
	local groups: {[string]:Folder}={}
	local plantParts=0
	for _, plant in ipairs(plants) do
		local key=string.format("Vegetação %d %d",math.floor(plant.x/48),math.floor(plant.z/48))
		local group=groups[key]
		if not group then
			group=Instance.new("Folder")
			group.Name,group.Parent=key,world
			groups[key]=group
		end
		Foliage.place(group,plant)
		plantParts+=plant.parts
	end
	local elapsed=math.floor((os.clock()-started)*1000)
	world:SetAttribute("ValeRuralParts",ruralParts)
	world:SetAttribute("ValePlants",#plants)
	world:SetAttribute("ValePlantParts",plantParts)
	world:SetAttribute("ValeGenerationMs",elapsed)
	world:SetAttribute("ValeHorseSlots",budget.horses)
	if elapsed>budget.generationMs then warn("Vale excedeu o orçamento de geração (ms):",elapsed) end
	world:SetAttribute("Ready",true)
	return world
end

return table.freeze({build=build,part=Pieces.part,box=Pieces.box,sign=Pieces.sign})
