--!strict

local Shared=game:GetService("ReplicatedStorage").EquestrianShared
local Vale=require(Shared.world.Vale)
local Parcels=require(Shared.universe.TerritoryPlan)
local Model=require(Shared.interface.InterfaceModel)
local Components=require(script.Parent.Components)
local Theme=require(script.Parent.Theme)

local function draw(parent: Instance,cards:{Model.Card},focus: string?,current: Vector3?,choose:(string)->())
	local surface=Components.surface(parent,"Planta do Vale",Color3.fromRGB(116,135,87),12)
	surface.Size=UDim2.new(1,0,0,290)
	surface.ClipsDescendants=true
	local function mark(x:number,z:number):Vector2 return Vector2.new((x+192)/384,(z+192)/384) end
	local function line(ax:number,az:number,bx:number,bz:number,thickness:number,color:Color3)
		local start,finish=mark(ax,az),mark(bx,bz)
		-- Render in the measured aspect ratio so rotated segments join across different screens.
		task.defer(function()
			local size=surface.AbsoluteSize
			if not surface.Parent or size.X<=0 or size.Y<=0 then return end
			local from,to=start*size,finish*size
			local d=to-from
			local shape=Instance.new("Frame")
			shape.AnchorPoint=Vector2.new(.5,.5)
			shape.Position=UDim2.fromOffset((from.X+to.X)/2,(from.Y+to.Y)/2)
			shape.Size=UDim2.fromOffset(d.Magnitude+2,thickness)
			shape.Rotation=math.deg(math.atan2(d.Y,d.X))
			shape.BackgroundColor3,shape.BorderSizePixel,shape.ZIndex,shape.Parent=color,0,1,surface
		end)
	end
	for z=-192,184,8 do line(Vale.river(z),z,Vale.river(z+8),z+8,7,Color3.fromRGB(88,132,145)) end
	for _, segment in ipairs(Vale.paths) do line(segment.a.x,segment.a.z,segment.b.x,segment.b.z,2,Color3.fromRGB(216,182,137)) end
	local lake=Instance.new("Frame")
	local at=mark(Vale.lake.x,Vale.lake.z)
	lake.AnchorPoint,lake.Position,lake.Size=Vector2.new(.5,.5),UDim2.fromScale(at.X,at.Y),
		UDim2.fromScale(Vale.lake.a/192,Vale.lake.b/192)
	lake.BackgroundColor3,lake.BorderSizePixel,lake.ZIndex,lake.Parent=Color3.fromRGB(88,132,145),0,1,surface
	local rounded=Instance.new("UICorner")
	rounded.CornerRadius,rounded.Parent=UDim.new(.5,0),lake
	for _, point in ipairs(Vale.interest) do
		local position=mark(point.x,point.z)
		local dot=Instance.new("Frame")
		dot.AnchorPoint,dot.Position,dot.Size=Vector2.new(.5,.5),UDim2.fromScale(position.X,position.Y),UDim2.fromOffset(5,5)
		dot.BackgroundColor3,dot.BorderSizePixel,dot.ZIndex,dot.Parent=Theme.paper,0,2,surface
	end
	local available: {[string]: string}={}
	for _, card in ipairs(cards) do available[card.id]=card.subtitle or "" end
	for i,parcel in ipairs(Parcels.parcels) do
		local at=mark(parcel.x,parcel.z)
		local plot=Instance.new("TextButton")
		plot.Name,plot.Text,plot.Font,plot.TextSize="Mapa_"..parcel.id,tostring(i),Theme.strong,15
		plot.AnchorPoint,plot.Position,plot.Size=Vector2.new(.5,.5),UDim2.fromScale(at.X,at.Y),UDim2.fromOffset(37,37)
		plot.BackgroundColor3=if focus==parcel.id then Theme.terracotta elseif available[parcel.id]=="À venda" then Theme.paper else Theme.dark
		plot.TextColor3=if plot.BackgroundColor3==Theme.dark then Theme.onDark else Theme.ink
		plot.ZIndex,plot.Parent=3,surface
		local corner=Instance.new("UICorner")
		corner.CornerRadius,corner.Parent=UDim.new(0,8),plot
		plot.Activated:Connect(function() choose(parcel.id) end)
	end
	if current and math.abs(current.X)<192 and math.abs(current.Z)<192 then
		local at=mark(current.X,current.Z)
		local pin=Instance.new("TextLabel")
		pin.AnchorPoint,pin.Position,pin.Size=Vector2.new(.5,.5),UDim2.fromScale(at.X,at.Y),UDim2.fromOffset(22,22)
		pin.Text,pin.BackgroundColor3,pin.TextColor3,pin.ZIndex,pin.Parent="EU",Theme.dark,Theme.onDark,4,surface
	end
end
return table.freeze({draw=draw})
