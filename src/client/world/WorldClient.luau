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

local layout = {"cerca","baia","piso","lampiao","comedouro","bebedouro","jardim"}
local function start(root: Instance, remote: RemoteEvent, adapter: Controller.Adapter)
	local stopEnvironment = Environment.start(root)
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "ValeControles", false, 3
	gui.Parent = PlayersLocal:WaitForChild("PlayerGui")
	local panel = Instance.new("Frame")
	panel.Name, panel.AnchorPoint = "Controles",Vector2.new(1,0)
	panel.Position, panel.Size = UDim2.new(1,-16,0,18),UDim2.fromOffset(if Input.TouchEnabled then 174 else 257,0)
	panel.BackgroundColor3,panel.BackgroundTransparency,panel.AutomaticSize,panel.Parent = Color3.fromRGB(46,34,25),0.11,Enum.AutomaticSize.Y,gui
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
		b.Size,b.BackgroundColor3,b.BorderSizePixel=UDim2.new(1,0,0,32),Color3.fromRGB(103,74,48),0
		b.Font,b.TextColor3,b.TextSize,b.TextWrapped = Enum.Font.GothamMedium,Color3.fromRGB(255,246,218),13,true
		b.Text,b.Parent=title,panel
		local curve=Instance.new("UICorner");curve.CornerRadius,curve.Parent=UDim.new(0,6),b
		table.insert(controls,b.Activated:Connect(function() clicked() end))
		return b
	end
	label("Vale dos Marchadores",24)
	local hud=label("",40)
	local status=label("",32)
	status.Visible=false
	local function message(text: string)
		status.Text,status.Visible=text,true
		task.delay(4,function() if status.Text==text then status.Visible=false end end)
	end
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
	local function dismount() send("dismount") end
	local mountButtons={button("Aumentar andamento",function() send("gait",1) end),
		button("Reduzir andamento",function() send("gait",-1) end),button("Desmontar",dismount)}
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
		hud.Text=string.format("%s · %s\n%d studs/s · Saúde %s · Energia %s",tostring(horse or "Cavalo"),tostring(gait or "Parado"),
			if type(speed)=="number" then speed else 0,tostring(PlayersLocal:GetAttribute("ValeHorseHealth") or "—"),
			tostring(PlayersLocal:GetAttribute("ValeHorseEnergy") or "—"))
		for i,b in ipairs(mountButtons) do b.Visible=on and (mobile or i==3) end
		if on==controlsActive then return end
		controlsActive=on
		if not on then Context:UnbindAction("ValeAndamento");restoreCamera();return end
		Context:BindActionAtPriority("ValeAndamento",handle,false,Enum.ContextActionPriority.High.Value+1,
			Enum.KeyCode.LeftShift,Enum.KeyCode.LeftControl,Enum.KeyCode.X,Enum.KeyCode.Space)
		PlayersLocal.CameraMinZoomDistance,PlayersLocal.CameraMaxZoomDistance=6,20
		local ch=PlayersLocal.Character
		local human=ch and ch:FindFirstChildOfClass("Humanoid")
		if human then
			offsetOwner,oldOffset=human,human.CameraOffset
			cameraTween=Tween:Create(human,TweenInfo.new(0.24),{CameraOffset=Vector3.new(0,1.4,0)})
			cameraTween:Play()
		end
	end
	for _, key in ipairs({"ValeMounted","ValeSpeed","ValeGait","ValeHorse","ValeHorseHealth","ValeHorseEnergy"}) do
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
		local look=Vector3.new(camera.CFrame.LookVector.X,0,camera.CFrame.LookVector.Z)
		local right=Vector3.new(camera.CFrame.RightVector.X,0,camera.CFrame.RightVector.Z)
		local world=(if look.Magnitude>0.001 then look.Unit*(-raw.Z) else Vector3.zero)+(if right.Magnitude>0.001 then right.Unit*raw.X else Vector3.zero)
		if world.Magnitude>1 then world=world.Unit end
		send("move",world.X,world.Z)
	end))
	local pending: (() -> ())?=nil
	local retry: Model.Intent?=nil
	local function act(kind: "avatar" | "decorate" | "remove_decor", target: string, ref: string)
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
	local avatarChoices: { TextButton }={}
	for _, option in ipairs({{"lara","terra","Lara · Terra"},{"caio","verde","Caio · Verde"},{"joana","azul","Joana · Azul"},{"bento","terra","Bento · Terra"}}) do
		table.insert(avatarChoices,button(option[3],function() act("avatar",option[1],option[2]) end))
	end
	local function avatarReady()
		for _, item in ipairs(avatarChoices) do item.Visible=PlayersLocal:GetAttribute("ValeCharacter")==nil end
	end
	table.insert(controls,PlayersLocal:GetAttributeChangedSignal("ValeCharacter"):Connect(avatarReady))
	avatarReady()
	local qualityButton: TextButton?=nil
	qualityButton=button("Qualidade visual · Automática",function()
		local mode=Looks.nextQuality(PlayersLocal:GetAttribute("ValeVisualQuality"))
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
			local folder=hit.Instance.Parent
			local plot=folder and folder.Parent
			if folder and folder.Name=="Personalizacao" and plot and plot:GetAttribute("OwnerUserId")==PlayersLocal.UserId then
				waitingRemove=hit.Instance.Name:gsub("_parede$",""):gsub("_telhado$","")
				message("Objeto selecionado · confirme remoção")
			end
			return
		end
		local dx,dz=2*math.round((hit.Position.X-x)/2),2*math.round((hit.Position.Z-z)/2)
		if math.abs(dx)>20 or math.abs(dz)>14 then message("Aponte para dentro do seu lote.");return end
		local origin=Plan.designs[layout[index]]
		ghost.Size,ghost.CFrame,ghost.Transparency=Vector3.new(origin.x,origin.y,origin.z),
			CFrame.new(x+dx,18+origin.y/2,z+dz)*CFrame.Angles(0,math.pi/2*rotation,0),0.45
		selected=Plan.encode(dx,dz,rotation)
	end
	local editButtons: { TextButton }={}
	local picker=button("Escolher: Cerca",function()
		index=index%#layout+1
		selected=nil;ghost.Transparency=1
		editButtons[1].Text="Escolher: "..Plan.designs[layout[index]].label
	end)
	editButtons[1]=picker
	editButtons[2]=button("Girar 90°",function() rotation=(rotation+1)%4;aim() end)
	editButtons[3]=button("Marcar posição da prévia",function() aim() end)
	editButtons[4]=button("Confirmar construção",function()
		local property=PlayersLocal:GetAttribute("ValePropertyId")
		if type(property)=="string" and selected then act("decorate",property,layout[index].."_"..selected) end
	end)
	editButtons[5]=button("Selecionar objeto para remoção",function() aim(true) end)
	editButtons[6]=button("Confirmar remoção",function()
		local property=PlayersLocal:GetAttribute("ValePropertyId")
		if type(property)=="string" and waitingRemove then act("remove_decor",property,waitingRemove) end
	end)
	button("Personalizar lote",function()
		building=not building
		for _, item in ipairs(editButtons) do item.Visible=building end
		if not building then ghost.Transparency=1;selected=nil;waitingRemove=nil end
	end)
	for _, item in ipairs(editButtons) do item.Visible=false end
	mounted()
	return function()
		if pending then pending() end
		for _, connection in ipairs(controls) do connection:Disconnect() end
		Context:UnbindAction("ValeAndamento")
		restoreCamera();stopEnvironment()
		ghost:Destroy();gui:Destroy()
	end
end
return table.freeze({start=start})
