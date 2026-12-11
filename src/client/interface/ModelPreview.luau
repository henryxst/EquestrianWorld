--!strict

local Theme=require(script.Parent.Theme)
local function draw(parent:Instance,source:Model?,height:number): (ViewportFrame,((number,Color3?)->())?)
	local frame=Instance.new("ViewportFrame")
	frame.Name,frame.Size="Prévia 3D",UDim2.new(1,0,0,height)
	frame.BackgroundColor3,frame.BorderSizePixel=Theme.panel,0
	frame.Ambient,frame.LightColor=Color3.fromRGB(139,142,130),Color3.fromRGB(246,229,194)
	frame.LightDirection=Vector3.new(-1,-.7,-1)
	frame.Parent=parent
	if not source then return frame,nil end
	local archivable=source.Archivable
	source.Archivable=true
	local ok,model=pcall(function() return source:Clone() end)
	source.Archivable=archivable
	if not ok or not model then return frame,nil end
	for _, child in ipairs(model:GetDescendants()) do
		if child:IsA("BaseScript") or child:IsA("ModuleScript") or child:IsA("ProximityPrompt") or child:IsA("BillboardGui") then
			child:Destroy()
		elseif child:IsA("BasePart") then child.Anchored=true end
	end
	local world=Instance.new("WorldModel")
	world.Parent=frame
	model.Parent=world
	model:PivotTo(CFrame.identity)
	local center,dimensions=model:GetBoundingBox()
	local distance=math.max(dimensions.Magnitude,3)
	local camera=Instance.new("Camera")
	camera.CFrame=CFrame.lookAt(center.Position+Vector3.new(distance*.44,distance*.23,distance*.80),center.Position)
	camera.FieldOfView,camera.Parent=44,frame
	frame.CurrentCamera=camera
	return frame,function(yaw:number,color:Color3?)
		model:PivotTo(CFrame.Angles(0,yaw,0))
		if color then
			local body=model:FindFirstChildOfClass("BodyColors")
			if body then body.TorsoColor3=color end
		end
	end
end
return table.freeze({draw=draw})
