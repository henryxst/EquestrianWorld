--!strict

local Workspace = game:GetService("Workspace")
local Layout = require(game:GetService("ReplicatedStorage").EquestrianShared.world.RuralLayout)
local Pieces = require(script.Parent.RuralPieces)
local box,part,sign,lamp=Pieces.box,Pieces.part,Pieces.sign,Pieces.lamp
local WOOD,WHITE,ROOF=Pieces.wood,Pieces.white,Pieces.roof
local PLANKS=Enum.Material.WoodPlanks
local BRICK=Enum.Material.Brick

local function installDoor(door: Part, world: Folder, title: string, initiallyOpen: boolean, allowed: ((Player)->boolean)?)
	local prompt=Instance.new("ProximityPrompt")
	prompt.ObjectText,prompt.MaxActivationDistance,prompt.HoldDuration=title,7,0.15
	prompt.Parent=door
	local closed=door.CFrame
	local open=closed*CFrame.new(-door.Size.X/2,0,0)*CFrame.Angles(0,math.pi/2,0)*CFrame.new(door.Size.X/2,0,0)
	local function setOpen(value: boolean)
		door.CanCollide,door.CFrame=not value,if value then open else closed
		prompt.ActionText=if value then "Fechar" else "Abrir"
	end
	setOpen(initiallyOpen)
	local last=-1
	prompt.Triggered:Connect(function(player)
		if allowed and not allowed(player) then return end
		local character=player.Character
		local root=character and character:FindFirstChild("HumanoidRootPart")
		local humanoid=character and character:FindFirstChildOfClass("Humanoid")
		local now=os.clock()
		if not root or not root:IsA("BasePart") or not humanoid
			or not Layout.mayOperate((root.Position-closed.Position).Magnitude,now-last,humanoid.Health>0) then return end
		last=now
		if not door.CanCollide then
			local params=OverlapParams.new()
			params.FilterType=Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances={door}
			for _, hit in ipairs(Workspace:GetPartBoundsInBox(closed,door.Size+Vector3.new(0,1,2.2),params)) do
				local model=hit:FindFirstAncestorWhichIsA("Model")
				if model and model:FindFirstChildOfClass("Humanoid") then return end
			end
			-- Placeholder horse parts are deliberately non-queryable.
			local threshold={x=closed.X,z=closed.Z,w=door.Size.X,d=door.Size.Z+2.2}
			for _, child in ipairs(world:GetChildren()) do
				if child:IsA("Model") and child:GetAttribute("EquestrianHorseId") then
					local base=child.PrimaryPart
					if base and math.abs(base.Position.Y-closed.Y)<4
						and Layout.overlaps(threshold,{x=base.Position.X,z=base.Position.Z,w=6,d=6},0) then return end
				end
			end
		end
		setOpen(door.CanCollide)
	end)
end

local trims: {[string]:Color3} = {
	alimentos=Color3.fromRGB(105,125,81),selaria=Color3.fromRGB(48,82,97),cavalos=Color3.fromRGB(127,74,53),
	sede=Color3.fromRGB(60,87,73),haras=WOOD,varanda=WOOD,
}
local function house(world: Folder, house: Layout.House): Model
	local building=Instance.new("Model")
	building.Name,building.Parent=house.title,world
	building:SetAttribute("ValeBuildingId",house.id)
	local x,z,w,d=house.x,house.z,house.w,house.d
	local front=z-d/2
	local height=if house.style=="haras" then 8.7 else 7.5
	local plaster=if house.style=="selaria" then Color3.fromRGB(215,222,208) else WHITE
	local trim=trims[house.style]
	box(building,"Piso de manejo",x,18,z,w,0.66,d,Color3.fromRGB(137,113,87),Enum.Material.Pavement)
	local roofY=18+height
	box(building,"Parede de fundo",x,18+height/2,z+d/2,w,height,0.5,plaster,BRICK)
	for _, side in ipairs({-1,1}) do
		if house.style~="varanda" then
			box(building,"Parede caiada",x+side*w/2,18+height/2,z,0.5,height,d,plaster,BRICK)
		end
		part(building,"Água do telhado",Vector3.new(w/2+1.5,0.45,d+2.6),
			CFrame.new(x+side*w/4,roofY+0.6,z)*CFrame.Angles(0,0,-side*0.23),ROOF,Enum.Material.Slate)
		box(building,"Coluna de madeira",x+side*(w/2-0.55),18+height/2,front,0.68,height,0.75,WOOD,PLANKS)
		box(building,"Beiral",x+side*(w/2+0.36),roofY-w*0.065,z,0.17,0.25,d+2.6,trim,PLANKS,false)
		lamp(building,Vector3.new(x+side*(w/2-1),22.9,front-0.55))
	end
	box(building,"Cumeeira",x,roofY+0.63+w*0.057,z,0.55,0.4,d+2.8,ROOF,Enum.Material.Slate,false)
	box(building,"Viga de fachada",x,roofY-0.45,front,w,0.55,0.65,trim,PLANKS)
	if house.style=="haras" then
		box(building,"Faixa de manejo",x,18,front-1,w,0.3,2,Color3.fromRGB(151,128,93),Enum.Material.Cobblestone,false)
		for i=-1,1 do
			local center=x+i*10
			box(building,"Divisória de baia",center-4.8,20,z+3,0.45,4,9,WOOD,PLANKS)
			box(building,"Comedouro",center-3.3,19,z+5,2,1,2,WOOD,PLANKS)
			box(building,"Bebedouro",center+2.9,19,z+5,2,1,2,Color3.fromRGB(66,110,116),Enum.Material.Metal)
			local door=box(building,"Porta de baia",center,20,z-2,8.8,2.7,0.38,WOOD,PLANKS)
			installDoor(door,world,"Baia "..tostring(i+2),true)
		end
	else
		local opening=if house.style=="cavalos" then 8 else 5
		box(building,"Varanda coberta",x,18,front-1.5,w,0.30,3,WOOD,PLANKS,false)
		box(building,"Verga",x,24,front,opening,0.42,0.58,trim,PLANKS)
		for _, side in ipairs({-1,1}) do
			local half=(w-opening)/2
			local pane=x+side*(opening/2+half/2)
			if house.style~="varanda" then
				box(building,"Peitoril",pane,19.5,front,half,3,0.34,plaster,BRICK)
				box(building,"Caixilho",pane,22,front,math.min(3,half-1),2,0.42,trim,PLANKS)
				box(building,"Vidro fosco",pane,22,front-0.23,math.min(2.55,half-1.5),1.55,0.13,
					Color3.fromRGB(137,165,157),Enum.Material.Glass,false)
			else
				box(building,"Banco de varanda",pane,19,front+2,4.6,0.55,1.5,WOOD,PLANKS)
			end
		end
	end
	sign(building,Vector3.new(x,23,front-0.8),house.title)
	return building
end

local function paddock(world: Folder,id: string,x: number,z: number,width: number,depth: number,gate: boolean)
	local pen=Instance.new("Model")
	pen.Name,pen.Parent=id,world
	local gap=if gate then 8 else 10
	for _, side in ipairs({-1,1}) do
		for _, h in ipairs({1.15,2.65}) do
			box(pen,"Régua de cerca",x+side*width/2,18+h,z,0.36,0.45,depth,WOOD,PLANKS)
			for _, half in ipairs({-1,1}) do
				box(pen,"Travessa",x+half*(width+gap)/4,18+h,z+side*depth/2,(width-gap)/2,0.45,0.36,WOOD,PLANKS)
			end
		end
		for i=0,4 do
			box(pen,"Mourão",x+side*width/2,19.6,z-depth/2+i*depth/4,0.62,3.2,0.62,WOOD,PLANKS)
		end
		for _, edge in ipairs({-1,1}) do
			box(pen,"Mourão de passagem",x+side*(gap/2+0.32),19.6,z+edge*depth/2,0.58,3.2,0.58,WOOD,PLANKS)
		end
	end
	if gate then
		local gatePart=box(pen,"Portão de pastagem",x,19.65,z-depth/2,gap,2.65,0.35,WOOD,PLANKS)
		installDoor(gatePart,world,"Porteira do pasto",true)
	end
end

local function bridge(parent: Folder,x: number,z: number,length: number,width: number,height: number)
	local model=Instance.new("Model")
	model.Name,model.Parent="Ponte dos Marchadores",parent
	box(model,"Tablado contínuo",x,height-0.31,z,length,0.62,width,WOOD,PLANKS)
	for _, side in ipairs({-1,1}) do
		local rail=z+side*(width/2-0.36)
		box(model,"Guarda-corpo",x,height+2.05,rail,length,0.40,0.46,WOOD,PLANKS)
		box(model,"Travessa inferior",x,height+0.95,rail,length,0.22,0.32,WOOD,PLANKS,false)
		for i=0,5 do
			local px=x+(i/5-0.5)*(length-1)
			box(model,"Poste da ponte",px,height+1.2,rail,0.52,2.4,0.52,WOOD,PLANKS)
		end
	end
	for i=1,14 do
		box(model,"Emenda do tablado",x+(i/15-0.5)*length,height+0.018,z,0.06,0.028,width-1,
			Color3.fromRGB(91,58,37),PLANKS,false)
	end
end

return table.freeze({house=house,paddock=paddock,bridge=bridge,installDoor=installDoor})
