--!strict

local Workspace = game:GetService("Workspace")
local Vale = require(game:GetService("ReplicatedStorage").EquestrianShared.world.Vale)
local MATERIALS = { campo = Enum.Material.Grass, trilha = Enum.Material.Ground,
	mata = Enum.Material.LeafyGrass, margem = Enum.Material.Mud, agua = Enum.Material.Mud }
local WOOD = Color3.fromRGB(113, 73, 48)
local WHITE = Color3.fromRGB(234, 219, 182)
local ROOF = Color3.fromRGB(139, 65, 43)
local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3,
	material: Enum.Material, collidable: boolean?): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color, p.Material = name, size, cf, color, material
	p.Anchored, p.CanCollide, p.CanTouch, p.CastShadow = true, collidable ~= false, false, collidable ~= false
	p.CanQuery = p.CanCollide
	p.Parent = parent
	return p
end

local function box(parent: Instance, name: string, x: number, y: number, z: number, w: number, h: number, d: number,
	color: Color3, material: Enum.Material, collidable: boolean?): Part
	return part(parent,name,Vector3.new(w,h,d),CFrame.new(x,y,z),color,material,collidable)
end

local function sign(parent: Instance, at: Vector3, title: string)
	local display = Instance.new("BillboardGui")
	display.Name, display.Size, display.MaxDistance, display.StudsOffset = "Placa", UDim2.fromOffset(220,38), 62, Vector3.new(0,2,0)
	local support = part(parent, "Marco", Vector3.new(0.7,4,0.7), CFrame.new(at), WOOD, Enum.Material.Wood, false)
	local label = Instance.new("TextLabel")
	label.Text, label.Font, label.TextScaled = title, Enum.Font.GothamBold, true
	label.Size, label.BackgroundColor3, label.TextColor3 = UDim2.fromScale(1,1), Color3.fromRGB(43,33,24), WHITE
	local round = Instance.new("UICorner")
	round.CornerRadius, round.Parent = UDim.new(0,8), label
	label.Parent, display.Parent = display, support
end

local function house(parent: Instance, x: number, z: number, w: number, d: number, stable: boolean?)
	box(parent,"Piso",x,18,z,w,0.7,d,WOOD,Enum.Material.WoodPlanks)
	box(parent,"Parede traseira",x,22,z+d/2,w,8,0.5,WHITE,Enum.Material.Brick)
	for _, side in ipairs({-1,1}) do
		box(parent,"Lateral",x+side*w/2,22,z,0.5,8,d,WHITE,Enum.Material.Brick)
		part(parent,"Telhado de barro",Vector3.new(w/2+2,0.55,d+3),
			CFrame.new(x+side*w/4,27,z)*CFrame.Angles(0,0,-side*0.18),ROOF,Enum.Material.Slate)
		box(parent,"Coluna",x+side*(w/2-1),22,z-d/2,1,8,1,WOOD,Enum.Material.Wood)
	end
	if stable then
		for i = -1,1 do
			local center = x+i*10
			box(parent,"Divisória",center-4.8,20,z+3,0.45,4,9,WOOD,Enum.Material.WoodPlanks)
			box(parent,"Comedouro",center-3.3,19,z+5,2,1,2,WOOD,Enum.Material.Wood)
			box(parent,"Bebedouro",center+2.9,19,z+5,2,1,2,Color3.fromRGB(62,123,136),Enum.Material.SmoothPlastic)
			local door = box(parent,"Porta da baia",center,20,z-2,8.8,3,0.38,WOOD,Enum.Material.WoodPlanks)
			local prompt = Instance.new("ProximityPrompt")
			prompt.ActionText, prompt.ObjectText, prompt.MaxActivationDistance = "Abrir / fechar", "Baia do haras", 7
			prompt.Parent = door
			local closed, last = door.CFrame, 0
			prompt.Triggered:Connect(function(player)
				local char = player.Character
				local root = char and char:FindFirstChild("HumanoidRootPart")
				if not root or not root:IsA("BasePart") or (root.Position-closed.Position).Magnitude > 8 or os.clock()-last<0.8 then return end
				-- The door only closes when its sweep/threshold is empty.
				if not door.CanCollide then
					local params = OverlapParams.new()
					params.FilterType = Enum.RaycastFilterType.Exclude
					params.FilterDescendantsInstances = {door}
					for _, hit in ipairs(Workspace:GetPartBoundsInBox(closed,Vector3.new(9,3,2),params)) do
						if hit.Parent and hit.Parent:FindFirstChildOfClass("Humanoid") then return end
					end
				end
				last = os.clock()
				if door.CanCollide then
					door.CanCollide = false
					door.CFrame = closed*CFrame.new(-4.2,0,0)*CFrame.Angles(0,math.pi/2,0)*CFrame.new(4.2,0,0)
				else door.CFrame, door.CanCollide = closed, true end
			end)
		end
	end
end

local function fence(parent: Instance, x: number, z: number, width: number, depth: number)
	for _, side in ipairs({-1,1}) do
		for _, h in ipairs({1,2.6}) do
			box(parent,"Cerca",x+side*width/2,18+h,z,0.32,0.45,depth,WOOD,Enum.Material.Wood)
			local front = z+side*depth/2
			-- An opening flanked by two rails leaves a safe path into the paddock.
			for _, half in ipairs({-1,1}) do box(parent,"Cerca",x+half*(width+6)/4,18+h,front,(width-6)/2,0.45,0.32,WOOD,Enum.Material.Wood) end
		end
		for i = 0,4 do
			box(parent,"Mourão",x+side*width/2,19.6,z-depth/2+i*depth/4,0.55,3.2,0.55,WOOD,Enum.Material.Wood)
		end
	end
end

local function terrain()
	local t, half, cell = Workspace.Terrain, Vale.size/2, 4
	local height = 68
	local regions: { Region3 } = {}
	for x=-half,half-1,32 do
		for z=-half,half-1,32 do
			local region = Region3.new(Vector3.new(x,0,z),Vector3.new(x+32,height,z+32))
			local _, occupancy = t:ReadVoxels(region,cell)
			for _, column in ipairs(occupancy) do
				for _, layer in ipairs(column) do
					for _, used in ipairs(layer) do
						if used > 0 then error("Terreno preexistente no espaço reservado do Vale. Nenhum voxel foi escrito.") end
					end
				end
			end
			table.insert(regions,region)
		end
	end
	for _, region in ipairs(regions) do
		local lower = region.CFrame.Position-region.Size/2
		local materials, occupancies = {}, {}
		for i=1,8 do
			materials[i], occupancies[i] = {}, {}
			for j=1,height/cell do materials[i][j], occupancies[i][j] = {}, {} end
			for k=1,8 do
				local c = Vale.sample(Vale.seed,lower.X+i*cell-2,lower.Z+k*cell-2)
				for j=1,height/cell do
					local base = (j-1)*cell
					local ground = math.clamp((c.height-base)/cell,0,1)
					local waterline = c.water
					local wet = waterline and math.clamp((waterline-base)/cell,0,1) or 0
					materials[i][j][k] = if ground>0 then MATERIALS[c.biome] elseif wet>0 then Enum.Material.Water else Enum.Material.Air
					occupancies[i][j][k] = if ground > 0 then ground else wet
				end
			end
		end
		t:WriteVoxels(region,cell,materials,occupancies)
	end
end

local function build(): Folder
	local found = Workspace:FindFirstChild("ValeDosMarchadores")
	if found then
		assert(found:IsA("Folder") and found:GetAttribute("ValeSchema") == 1 and found:GetAttribute("Ready"), "Vale já existente ou geração incompleta")
		return found
	end
	local params = OverlapParams.new()
	params.MaxParts = 1
	assert(#Workspace:GetPartBoundsInBox(CFrame.new(0,30,0),Vector3.new(Vale.size,64,Vale.size),params)==0,
		"Há construções no volume reservado do Vale. Abra o place limpo.")
	local world = Instance.new("Folder")
	world.Name = "ValeDosMarchadores"
	world:SetAttribute("ValeSchema",1)
	world.Parent = Workspace
	terrain()
	local b = Vale.bridge
	box(world,"Ponte dos Marchadores",b.x,b.height-0.5,b.z,b.length,1,b.width,WOOD,Enum.Material.WoodPlanks)
	for _, signZ in ipairs({-1,1}) do
		box(world,"Guarda-corpo da ponte",b.x,b.height+1.7,b.z+signZ*(b.width/2-0.3),b.length,0.45,0.45,WOOD,Enum.Material.Wood)
	end
	house(world,-128,59,32,17,true)
	house(world,-132,-103,19,16,false)
	house(world,-104,-109,20,17,false)
	house(world,-74,-106,20,17,false)
	fence(world,-126,124,55,30)
	fence(world,-42,96,40,40)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name, spawn.Size, spawn.Position, spawn.Anchored, spawn.Transparency = "Entrada do Vale", Vector3.new(8,0.5,8), Vector3.new(-106,19,41), true, 1
	spawn.Neutral, spawn.Duration, spawn.Parent = true, 0, world
	sign(world,Vector3.new(-104,21,48),"Haras do Vale")
	box(world,"Depósito do Haras", -112,19.5,72,4,3,4,WOOD,Enum.Material.WoodPlanks)
	sign(world,Vector3.new(-112,21,72),"Depósito · menu Haras")
	sign(world,Vector3.new(-99,21,-90),"Vila Comercial")
	sign(world,Vector3.new(-45,21,74),"Pista de Treinamento")
	sign(world,Vector3.new(91,21,24),"Campos Selvagens")
	sign(world,Vector3.new(-35,21,16),"Trilha dos Marchadores")
	local count = 0
	for x=-176,176,12 do
		for z=-176,176,12 do
			local kind = Vale.vegetation(Vale.seed,x,z)
			if kind and count < 190 then
				count += 1
				local y = Vale.sample(Vale.seed,x,z).height
				if kind=="arvore" then
					box(world,"Tronco",x,y+4,z,1.4,8,1.4,WOOD,Enum.Material.Wood)
					box(world,"Copa",x,y+9,z,8,8,7,Color3.fromRGB(57,94,46),Enum.Material.LeafyGrass,false).Shape = Enum.PartType.Ball
				else
					box(world,kind,x,y+0.5,z,3,2,3,if kind=="pedra" then Color3.fromRGB(122,121,115)
						else Color3.fromRGB(84,111,55),if kind=="pedra" then Enum.Material.Slate else Enum.Material.Grass,false).Shape = Enum.PartType.Ball
				end
			end
		end
	end
	world:SetAttribute("Ready",true)
	return world
end

return table.freeze({ build = build, part = part, box = box, sign = sign })
