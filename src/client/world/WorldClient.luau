--!strict

local Players = game:GetService("Players")
local PlayersLocal = Players.LocalPlayer
local Input = game:GetService("UserInputService")
local Context = game:GetService("ContextActionService")
local Run = game:GetService("RunService")
local Tween = game:GetService("TweenService")
local Http = game:GetService("HttpService")
local Shared = game:GetService("ReplicatedStorage").EquestrianShared
local Plan = require(Shared.world.BuildingPlan)
local Looks = require(Shared.world.ValeEnvironment)
local Environment = require(script.Parent.Environment)
local Model = require(Shared.interface.InterfaceModel)
local Controller = require(Shared.interface.InterfaceController)
local Land=require(Shared.universe.TerritoryPlan)
local Worlds=require(Shared.universe.WorldCatalog)
local Time=require(Shared.world.WorldTime)
local Preview=require(script.Parent.Parent.interface.ModelPreview)

local layout = {"cerca","baia","piso","lampiao","comedouro","bebedouro","jardim"}
local function start(root: Instance, remote: RemoteEvent, adapter: Controller.Adapter)
	local stopEnvironment = Environment.start(root)
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "ValeControles", false, 3
	gui.Parent = PlayersLocal:WaitForChild("PlayerGui")
	local worldId=root:GetAttribute("WorldId")
	local world=if type(worldId)=="string" then Worlds.get(worldId) else nil
	local estate=world~=nil and world.id=="WORLD_HOME"
	local options=if estate then {"cerca","baia","piso","lampiao","comedouro","bebedouro","jardim","casa","galpao","porteira","banco","piso_pista","enfermaria"} else layout
	local panel = Instance.new("ScrollingFrame")
	gui.ScreenInsets=Enum.ScreenInsets.CoreUISafeInsets
	panel.AutomaticCanvasSize,panel.CanvasSize,panel.ScrollBarThickness=Enum.AutomaticSize.Y,UDim2.fromOffset(0,0),4
	panel.Name, panel.AnchorPoint = "Controles",Vector2.new(1,0)
	panel.Position, panel.Size = UDim2.new(1,-16,0,18),UDim2.new(0,if Input.TouchEnabled then 176 else 250,if Input.TouchEnabled then .47 else .69,0)
	panel.BackgroundColor3,panel.BackgroundTransparency,panel.AutomaticSize,panel.Parent = Color3.fromRGB(34,53,43),0.10,Enum.AutomaticSize.None,gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius,corner.Parent = UDim.new(0,10),panel
	local pad=Instance.new("UIPadding")
	pad.PaddingTop,pad.PaddingBottom,pad.PaddingLeft,pad.PaddingRight = UDim.new(0,8),UDim.new(0,8),UDim.new(0,8),UDim.new(0,8)
	pad.Parent=panel
	local list=Instance.new("UIListLayout")
	list.Padding,list.SortOrder,list.Parent = UDim.new(0,4),Enum.SortOrder.LayoutOrder,panel
	local controls: { RBXScriptConnection } = {}
	local order=0
	local function label(title: string, height: number): TextLabel
		local l=Instance.new("TextLabel")
		order+=1; l.LayoutOrder=order
		l.Size,l.BackgroundTransparency=UDim2.new(1,0,0,height),1
		l.Font,l.TextColor3,l.TextWrapped,l.TextSize=Enum.Font.Gotham,Color3.fromRGB(252,239,208),true,13
		l.Text,l.Parent=title,panel
		return l
	end
	local function button(title: string, clicked: () -> ()): TextButton
		local b=Instance.new("TextButton")
		order+=1; b.LayoutOrder=order
		b.Size,b.BackgroundColor3,b.BorderSizePixel=UDim2.new(1,-2,0,if Input.TouchEnabled then 42 else 33),Color3.fromRGB(70,89,62),0
		b.Font,b.TextColor3,b.TextSize,b.TextWrapped = Enum.Font.GothamMedium,Color3.fromRGB(255,246,218),13,true
		b.Text,b.Parent=title,panel
		local curve=Instance.new("UICorner");curve.CornerRadius,curve.Parent=UDim.new(0,6),b
		table.insert(controls,b.Activated:Connect(function() clicked() end))
		return b
	end
	label(if world then world.name else "Vale dos Marchadores",24)
	local climate=label("",28)
	local hud=label("",68)
	local status=label("",32)
	status.Visible=false
	local function message(text: string)
		status.Text,status.Visible=text,true
		task.delay(4,function() if status.Text==text then status.Visible=false end end)
	end
	table.insert(controls,PlayersLocal:GetAttributeChangedSignal("ValeRoutineNotice"):Connect(function()
		local notice=PlayersLocal:GetAttribute("ValeRoutineNotice")
		if type(notice)=="string" then message(notice) end
	end))
	local seq=0
	local function send(kind: string, a: number?, b: number?)
		seq+=1
		remote:FireServer(seq,kind,a,b)
	end
	local oldMin,oldMax = PlayersLocal.CameraMinZoomDistance,PlayersLocal.CameraMaxZoomDistance
	local cameraTween: Tween? = nil
	local offsetOwner: Humanoid? = nil
	local oldOffset = Vector3.zero
	local function restoreCamera()
		if cameraTween then cameraTween:Cancel();cameraTween=nil end
		if offsetOwner and offsetOwner.Parent then offsetOwner.CameraOffset=oldOffset end
		offsetOwner=nil
		PlayersLocal.CameraMinZoomDistance,PlayersLocal.CameraMaxZoomDistance=oldMin,oldMax
	end
	local controlsActive = false
	local mobile = Input.TouchEnabled
	local holdingBrake=false
	local function dismount() send("dismount") end
	local mountButtons={button("Aumentar andamento",function() send("gait",1) end),
		button("Reduzir andamento",function() send("gait",-1) end),button("Desmontar",dismount),
		button("Parar",function() holdingBrake=true;send("move",0,0) end)}
	local function handle(_, inputState: Enum.UserInputState, key: InputObject): Enum.ContextActionResult
		if Input:GetFocusedTextBox() then return Enum.ContextActionResult.Pass end
		if inputState==Enum.UserInputState.Begin then
			if key.KeyCode==Enum.KeyCode.X then dismount()
			elseif key.KeyCode==Enum.KeyCode.LeftShift then send("gait",1)
			elseif key.KeyCode==Enum.KeyCode.LeftControl then send("gait",-1)
			else message("Salto indisponível no piloto.") end
		end
		return Enum.ContextActionResult.Sink
	end
	local function mounted()
		local on=PlayersLocal:GetAttribute("ValeMounted")==true
		local speed,gait=PlayersLocal:GetAttribute("ValeSpeed"),PlayersLocal:GetAttribute("ValeGait")
		local horse=PlayersLocal:GetAttribute("ValeHorse")
		hud.Visible=on
		hud.Text=string.format("%s · %s\n%d studs/s · Saúde %s · Energia %s\nSaciedade %s · Hidratação %s\n%s",tostring(horse or "Cavalo"),tostring(gait or "Parado"),
			if type(speed)=="number" then speed else 0,tostring(PlayersLocal:GetAttribute("ValeHorseHealth") or "—"),
			tostring(PlayersLocal:GetAttribute("ValeHorseEnergy") or "—"),tostring(PlayersLocal:GetAttribute("ValeHorseSatiety") or "—"),
			tostring(PlayersLocal:GetAttribute("ValeHorseHydration") or "—"),tostring(PlayersLocal:GetAttribute("ValeHorseTraining") or ""))
		for i,b in ipairs(mountButtons) do b.Visible=on and (mobile or i==3) end
		if on==controlsActive then return end
		controlsActive=on
		holdingBrake=false
		if not on then Context:UnbindAction("ValeAndamento");restoreCamera();return end
		Context:BindActionAtPriority("ValeAndamento",handle,false,Enum.ContextActionPriority.High.Value+1,
			Enum.KeyCode.LeftShift,Enum.KeyCode.LeftControl,Enum.KeyCode.X,Enum.KeyCode.Space)
		PlayersLocal.CameraMinZoomDistance,PlayersLocal.CameraMaxZoomDistance=6,20
		local ch=PlayersLocal.Character
		local human=ch and ch:FindFirstChildOfClass("Humanoid")
		if human then
			offsetOwner,oldOffset=human,human.CameraOffset
			if PlayersLocal:GetAttribute("ValeReduceMotion")==true then human.CameraOffset=Vector3.new(0,1.4,0)
			else
				cameraTween=Tween:Create(human,TweenInfo.new(0.24),{CameraOffset=Vector3.new(0,1.4,0)})
				cameraTween:Play()
			end
		end
	end
	for _, key in ipairs({"ValeMounted","ValeSpeed","ValeGait","ValeHorse","ValeHorseHealth","ValeHorseEnergy","ValeHorseSatiety","ValeHorseHydration","ValeHorseTraining"}) do
		table.insert(controls,PlayersLocal:GetAttributeChangedSignal(key):Connect(mounted))
	end
	table.insert(controls,PlayersLocal.CharacterRemoving:Connect(restoreCamera))
	local accessor: (() -> Vector3)?=nil
	task.spawn(function()
		local scripts=PlayersLocal:WaitForChild("PlayerScripts",5)
		local module=scripts and scripts:WaitForChild("PlayerModule",5)
		if module and module:IsA("ModuleScript") then
			local ok,native=pcall(require,module)
			if ok and type(native)=="table" then
				local found,controller=pcall(function() return native:GetControls() end)
				if found then accessor=function(): Vector3 return controller:GetMoveVector() end end
			end
		end
	end)
	local last=0
	table.insert(controls,Run.Heartbeat:Connect(function()
		if not controlsActive or os.clock()-last<0.115 then return end
		last=os.clock()
		local camera=workspace.CurrentCamera
		if not camera or Input:GetFocusedTextBox() then send("move",0,0);return end
		local raw=if accessor then accessor() else Vector3.new((if Input:IsKeyDown(Enum.KeyCode.D) then 1 else 0)-(if Input:IsKeyDown(Enum.KeyCode.A) then 1 else 0),0,
			(if Input:IsKeyDown(Enum.KeyCode.S) then 1 else 0)-(if Input:IsKeyDown(Enum.KeyCode.W) then 1 else 0))
		if holdingBrake then
			if raw.Magnitude<=0.08 then holdingBrake=false end
			send("move",0,0)
			return
		end
		local look=Vector3.new(camera.CFrame.LookVector.X,0,camera.CFrame.LookVector.Z)
		local right=Vector3.new(camera.CFrame.RightVector.X,0,camera.CFrame.RightVector.Z)
		local world=(if look.Magnitude>0.001 then look.Unit*(-raw.Z) else Vector3.zero)+(if right.Magnitude>0.001 then right.Unit*raw.X else Vector3.zero)
		if world.Magnitude>1 then world=world.Unit end
		send("move",world.X,world.Z)
	end))
	local pending: (() -> ())?=nil
	local retry: Model.Intent?=nil
	local function act(kind: Model.ActionKind, target: string, ref: string)
		if pending then return end
		local version=PlayersLocal:GetAttribute("ValeRevision")
		local call=adapter.act
		if not call or type(version)~="number" then message("Aguarde o perfil carregar.");return end
		if retry and (retry.kind~=kind or retry.target~=target or retry.reference~=ref) then
			message("Repita a seleção anterior para conferir a confirmação.");return
		end
		local intent: Model.Intent = retry or {kind=kind,target=target,reference=ref,version=version,requestId=Http:GenerateGUID(false)}
		local done=false
		local cancel=call(intent,function(payload,errorCode)
			done,pending=true,nil
			local reply = if type(payload)=="table" then payload :: { [string]: unknown } else nil
			if errorCode or not reply or reply.requestId~=intent.requestId then
				retry=intent
				message("Confirmação pendente. Repita o mesmo comando.")
			elseif reply.ok==true then
				retry=nil;message(if reply.pending==true then "Aplicado · aguardando salvamento" else "Confirmado")
			else
				retry=nil;message(if reply.code=="insufficient_funds" then "Saldo insuficiente" else "Ação recusada · "..tostring(reply.code))
			end
		end)
		if not done then pending=cancel end
	end
	local avatarUi: {GuiObject}={}
	local choiceName,choiceLook="lara","terra"
	local yaw=0
	local view:ViewportFrame?=nil
	local pose: ((number,Color3?)->())?=nil
	local function redrawAvatar()
		if view then view:Destroy() end
		local widget,rotate=Preview.draw(panel,PlayersLocal.Character,126)
		view,pose=widget,rotate
		widget.LayoutOrder=4
	end
	for _, option in ipairs({{"lara","terra","Lara · Terra"},{"caio","verde","Caio · Verde"},{"joana","azul","Joana · Azul"},{"bento","terra","Bento · Terra"}}) do
		table.insert(avatarUi,button(option[3],function()
			choiceName,choiceLook=option[1],option[2]
			if pose then pose(yaw,if choiceLook=="verde" then Color3.fromRGB(76,105,70) elseif choiceLook=="azul" then Color3.fromRGB(65,97,145) else Color3.fromRGB(141,73,50)) end
			message(option[3].." · confirme a seleção")
		end))
	end
	table.insert(avatarUi,button("Girar personagem",function()
		yaw+=math.pi/4
		if pose then pose(yaw,nil) end
	end))
	table.insert(avatarUi,button("Confirmar personagem",function() act("avatar",choiceName,choiceLook) end))
	local function avatarReady()
		local requesting=PlayersLocal:GetAttribute("ValeCharacterPanel")==true
		local visible=requesting or PlayersLocal:GetAttribute("ValeCharacter")==nil
		for _, item in ipairs(avatarUi) do item.Visible=visible end
		if visible then redrawAvatar() elseif view then view:Destroy();view,pose=nil,nil end
	end
	button("Editar personagem",function()
		PlayersLocal:SetAttribute("ValeCharacterPanel",PlayersLocal:GetAttribute("ValeCharacterPanel")~=true)
	end)
	table.insert(controls,PlayersLocal:GetAttributeChangedSignal("ValeCharacter"):Connect(function()
		if PlayersLocal:GetAttribute("ValeCharacter")~=nil then PlayersLocal:SetAttribute("ValeCharacterPanel",false) end
		avatarReady()
	end))
	table.insert(controls,PlayersLocal:GetAttributeChangedSignal("ValeCharacterPanel"):Connect(avatarReady))
	table.insert(controls,PlayersLocal.CharacterAdded:Connect(avatarReady))
	avatarReady()
	local qualityButton: TextButton?=nil
	qualityButton=button("Qualidade visual · Automática",function()
		local mode=Looks.nextQuality(PlayersLocal:GetAttribute("ValeVisualQuality"),world~=nil)
		PlayersLocal:SetAttribute("ValeVisualQuality",mode)
		local current=qualityButton
		if current then current.Text="Qualidade visual · "..(if mode=="auto" then "Automática" else Looks.resolve(mode,false,0).title) end
	end)
	local building=false
	local index,rotation=1,0
	local ghost=Instance.new("Part")
	ghost.Name,ghost.Anchored,ghost.CanCollide,ghost.CanTouch,ghost.CanQuery="PreviaVale",true,false,false,false
	ghost.Material,ghost.Color,ghost.Transparency=Enum.Material.ForceField,Color3.fromRGB(129,208,140),1
	ghost.Parent=workspace
	local selected: string?=nil
	local waitingRemove: string?=nil
	local materialIndex,colorIndex=1,1
	local materials={"madeira","pedra","tijolo"}
	local tones={"natural","oliva","terracota","creme"}
	local grid=true
	local function aim(remove: boolean?)
		if remove then waitingRemove=nil
		else selected=nil;ghost.Transparency=1 end
		local camera=workspace.CurrentCamera
		local x,z=PlayersLocal:GetAttribute("ValeLotX"),PlayersLocal:GetAttribute("ValeLotZ")
		if not camera or type(x)~="number" or type(z)~="number" then return end
		local point=if mobile then camera.ViewportSize/2 else Input:GetMouseLocation()-game:GetService("GuiService"):GetGuiInset()
		local ray=camera:ViewportPointToRay(point.X,point.Y)
		local params=RaycastParams.new()
		params.FilterType=Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances=if PlayersLocal.Character then {ghost, PlayersLocal.Character} else {ghost}
		local hit=workspace:Raycast(ray.Origin,ray.Direction*100,params)
		if not hit then return end
		if remove then
			if estate then
				local candidate=hit.Instance:FindFirstAncestorWhichIsA("Model")
				local piece=if candidate then candidate:GetAttribute("EstatePieceId") else nil
				local land=candidate and candidate.Parent
				if type(piece)=="string" and land and land:GetAttribute("EstatePlotId")==PlayersLocal:GetAttribute("EstatePlot") then
					waitingRemove=piece
					local kind=candidate and candidate:GetAttribute("EstateKind")
					if type(kind)=="string" then index=table.find(options,kind) or index end
					message("Peça selecionada para mover ou remover.")
				end
				return
			end
			local folder=hit.Instance.Parent
			local plot=folder and folder.Parent
			if folder and folder.Name=="Personalizacao" and plot and plot:GetAttribute("OwnerUserId")==PlayersLocal.UserId then
				waitingRemove=hit.Instance.Name:gsub("_parede$",""):gsub("_telhado$","")
				message("Objeto selecionado · confirme remoção")
			end
			return
		end
		local increment=if grid or not estate then 2 else .5
		local dx,dz=increment*math.round((hit.Position.X-x)/increment),increment*math.round((hit.Position.Z-z)/increment)
		local origin=Plan.designs[options[index]]
		local id=PlayersLocal:GetAttribute("EstatePlot")
		local plot=if estate and type(id)=="string" then Land.lookup(id) else nil
		local valid=if plot then Land.allowed(plot,{}, {id="preview",kind=options[index],x=dx,z=dz,rotation=rotation,
			material=materials[materialIndex],color=tones[colorIndex]}) else math.abs(dx)<=20 and math.abs(dz)<=14
		if not valid then message("Posição fora da área edificável.");return end
		ghost.Size,ghost.CFrame,ghost.Transparency=Vector3.new(origin.x,origin.y,origin.z),
			CFrame.new(x+dx,18+origin.y/2,z+dz)*CFrame.Angles(0,math.pi/2*rotation,0),0.45
		selected=if estate then Land.encode(dx,dz,rotation) else Plan.encode(dx,dz,rotation)
	end
	local editButtons: { TextButton }={}
	local picker=button("Escolher: Cerca",function()
		index=index%#options+1
		selected=nil;ghost.Transparency=1
		local spec=Plan.designs[options[index]]
		editButtons[1].Text=string.format("%s · %d SEL · %g×%g",spec.label,spec.price,spec.x,spec.z)
	end)
	editButtons[1]=picker
	editButtons[2]=button("Girar 90°",function() rotation=(rotation+1)%4;aim() end)
	editButtons[3]=button("Marcar posição da prévia",function() aim() end)
	editButtons[4]=button("Confirmar construção",function()
		local property=PlayersLocal:GetAttribute(if estate then "EstatePlot" else "ValePropertyId")
		if type(property)=="string" and selected then
			local appearance=if estate then "_"..materials[materialIndex].."_"..tones[colorIndex] else ""
			act(if estate then "estate_place" else "decorate",property,options[index].."_"..selected..appearance)
		end
	end)
	editButtons[5]=button("Selecionar objeto para remoção",function() aim(true) end)
	editButtons[6]=button("Confirmar remoção",function()
		local property=PlayersLocal:GetAttribute(if estate then "EstatePlot" else "ValePropertyId")
		if type(property)=="string" and waitingRemove then act(if estate then "estate_remove" else "remove_decor",property,waitingRemove) end
	end)
	if estate then
		table.insert(editButtons,button("Material e cor",function()
			materialIndex=materialIndex%#materials+1
			if materialIndex==1 then colorIndex=colorIndex%#tones+1 end
			message(materials[materialIndex].." · "..tones[colorIndex])
		end))
		table.insert(editButtons,button("Alternar grade",function()
			grid=not grid
			selected=nil;ghost.Transparency=1
			message(if grid then "Grade de 2 studs" else "Ajuste em passos de 0,5 stud")
		end))
		local member=Instance.new("TextBox")
		order+=1
		member.Name,member.LayoutOrder,member.Size="ID do colaborador",order,UDim2.new(1,0,0,40)
		member.PlaceholderText,member.Text,member.TextSize,member.Font="ID Roblox do convidado","",13,Enum.Font.Gotham
		member.BackgroundColor3,member.TextColor3,member.PlaceholderColor3=Color3.fromRGB(70,89,62),Color3.new(1,1,1),Color3.fromRGB(235,225,197)
		member.Visible,member.Parent=false,panel
		table.insert(controls,PlayersLocal:GetAttributeChangedSignal("EstateEditorRevision"):Connect(function() member.Visible=true end))
		local roleList={"editor","visitor","none"}
		local roleNames={"Autorizar edição","Autorizar visita","Revogar acesso"}
		local role=1
		table.insert(editButtons,button("Alternar função do convidado",function()
			role=role%#roleList+1
			message(roleNames[role])
		end))
		table.insert(editButtons,button("Confirmar permissão",function()
			local id=PlayersLocal:GetAttribute("EstatePlot")
			if type(id)=="string" and #member.Text<=16 and member.Text:match("^%d+$") then
				act("plot_access",id,roleList[role].."_"..member.Text)
			else message("Use um ID Roblox numérico.") end
		end))
		table.insert(editButtons,button("Confirmar movimento",function()
			local id=PlayersLocal:GetAttribute("EstatePlot")
			if type(id)=="string" and waitingRemove and selected then
				act("estate_move",id,waitingRemove.."_"..selected.."_"..materials[materialIndex].."_"..tones[colorIndex])
			end
		end))
	end
	local buildingButton=button("Personalizar lote",function()
		building=not building
		for _, item in ipairs(editButtons) do item.Visible=building end
		local input=panel:FindFirstChild("ID do colaborador")
		if input and input:IsA("TextBox") then input.Visible=building end
		if not building then ghost.Transparency=1;selected=nil;waitingRemove=nil end
	end)
	buildingButton.Visible=not world or estate
	for _, item in ipairs(editButtons) do item.Visible=false end
	table.insert(controls,PlayersLocal:GetAttributeChangedSignal("EstateEditorRevision"):Connect(function()
		building=true
		for _, item in ipairs(editButtons) do item.Visible=true end
	end))
	local clockActive=true
	task.spawn(function()
		while clockActive and root.Parent do
			local anchor,cycle=root:GetAttribute("ClockAnchor"),root:GetAttribute("CycleSeconds")
			if type(anchor)=="number" and type(cycle)=="number" then
				local hour=Time.hour(workspace:GetServerTimeNow(),anchor,cycle)
				local weather=tostring(root:GetAttribute("Weather") or "—")
				local shift=root:GetAttribute("ValeShift")
				climate.Text=string.format("%02d:%02d · %s",math.floor(hour),math.floor(hour%1*60),weather)
					..(if type(shift)=="number" then " · Loja 24 h" else "")
			end
			task.wait(2)
		end
	end)
	mounted()
	return function()
		clockActive=false
		if pending then pending() end
		for _, connection in ipairs(controls) do connection:Disconnect() end
		Context:UnbindAction("ValeAndamento")
		restoreCamera();stopEnvironment()
		ghost:Destroy();gui:Destroy()
	end
end
return table.freeze({start=start})
