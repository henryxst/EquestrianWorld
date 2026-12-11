--!strict

local Flora = require(game:GetService("ReplicatedStorage").EquestrianShared.world.ValeFlora)
local Pieces = require(script.Parent.RuralPieces)
local green = Color3.fromRGB(56,90,46)
local yellow = Color3.fromRGB(112,133,64)

local function place(parent: Folder, plant: Flora.Spec)
	local origin=CFrame.new(plant.x,plant.y,plant.z)*CFrame.Angles(0,plant.yaw,0)
	local shade=green:Lerp(yellow,plant.tint*0.72)
	local s=plant.scale
	local function form(name: string,dx: number,y: number,dz: number,w: number,h: number,d: number,
		color: Color3,material: Enum.Material,shape: Enum.PartType,collide: boolean,shadow: boolean,lean: number?)
		local part=Pieces.part(parent,name,Vector3.new(w,h,d)*s,
			origin*CFrame.new(dx*s,y*s,dz*s)*CFrame.Angles(0,0,lean or 0),color,material,collide)
		part.Shape,part.CastShadow=shape,shadow
	end
	local ball,cylinder=Enum.PartType.Ball,Enum.PartType.Cylinder
	if plant.kind=="arvore" then
		local h=5.8+plant.variant*2.5
		local radius=2.6+plant.variant*1.1
		form("Tronco",0,h/2,0,h,0.74+plant.variant*0.18,0.74+plant.variant*0.18,
			Pieces.wood,Enum.Material.Wood,cylinder,plant.collidable,plant.shadow,math.pi/2)
		for i=0,plant.variant do
			local angle=i*2.39
			form("Copa",math.cos(angle)*radius*0.46,h+(i%2)*0.75,math.sin(angle)*radius*0.46,
				radius*1.42,radius*(0.80+plant.tint*0.25),radius*1.47,
				shade:Lerp(yellow,i*0.09),Enum.Material.LeafyGrass,ball,false,plant.shadow and i==0)
		end
	elseif plant.kind=="pedra" then
		form("Afloramento",0,0.46,0,2.3+plant.tint*1.4,1.2,2.5,
			Color3.fromRGB(107,107,94):Lerp(Color3.fromRGB(148,131,109),plant.tint),
			Enum.Material.Rock,ball,false,plant.shadow)
	elseif plant.kind=="tronco" then
		form("Madeira caída",0,0.55,0,5.2,0.86,0.90,Pieces.wood,Enum.Material.Wood,cylinder,false,false,0.09)
	elseif plant.kind=="capim" then
		for i=-1,1 do
			form("Touceira",i*0.43,0.64,i*0.12,0.34,1.75,0.37,
				shade:Lerp(yellow,0.27+i*0.11),Enum.Material.Grass,ball,false,false,-i*0.29)
		end
	else
		local tall=if plant.kind=="margem" then 2 else 1.36
		local wide=if plant.kind=="margem" then 1.25 else 1.65
		local leaf=if plant.kind=="subbosque" then Color3.fromRGB(54,100,67) else shade
		for i=0,1 do
			form(plant.kind,-0.39+i*0.88,tall*0.39,-i*0.24,wide,tall+plant.tint,wide,leaf,
				Enum.Material.LeafyGrass,ball,false,false,(i-0.5)*0.3)
		end
	end
end

return table.freeze({place=place})
