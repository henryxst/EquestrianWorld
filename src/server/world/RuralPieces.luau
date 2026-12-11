--!strict

local WOOD = Color3.fromRGB(104,67,43)
local WHITE = Color3.fromRGB(237,222,192)
local ROOF = Color3.fromRGB(142,70,47)

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3,
	material: Enum.Material, collidable: boolean?): Part
	local p=Instance.new("Part")
	p.Name,p.Size,p.CFrame,p.Color,p.Material=name,size,cf,color,material
	p.Anchored,p.CanCollide,p.CanTouch,p.CastShadow=true,collidable~=false,false,collidable~=false
	p.CanQuery=p.CanCollide
	p.Parent=parent
	return p
end

local function box(parent: Instance,name: string,x: number,y: number,z: number,w: number,h: number,d: number,
	color: Color3,material: Enum.Material,collidable: boolean?): Part
	return part(parent,name,Vector3.new(w,h,d),CFrame.new(x,y,z),color,material,collidable)
end

local function sign(parent: Instance, at: Vector3, title: string)
	local display=Instance.new("BillboardGui")
	display.Name,display.Size,display.MaxDistance,display.StudsOffset="Placa",UDim2.fromOffset(220,38),80,Vector3.new(0,1.5,0)
	local support=part(parent,"Marco",Vector3.new(0.62,3,0.62),CFrame.new(at),WOOD,Enum.Material.Wood,false)
	local label=Instance.new("TextLabel")
	label.Text,label.Font,label.TextScaled=title,Enum.Font.GothamBold,true
	label.Size,label.BackgroundColor3,label.TextColor3=UDim2.fromScale(1,1),Color3.fromRGB(51,38,27),WHITE
	label.Parent,display.Parent=display,support
end

local function lamp(parent: Instance,at: Vector3)
	local lantern=part(parent,"Lampião",Vector3.new(0.65,0.85,0.65),CFrame.new(at),
		Color3.fromRGB(255,208,142),Enum.Material.Neon,false)
	local light=Instance.new("PointLight")
	light.Color,light.Brightness,light.Range,light.Shadows=lantern.Color,0.7,11,false
	light.Parent=lantern
end

return table.freeze({part=part,box=box,sign=sign,lamp=lamp,wood=WOOD,white=WHITE,roof=ROOF})
