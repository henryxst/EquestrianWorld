--!strict
local Players=game:GetService("Players")
local Pathfinding=game:GetService("PathfindingService")
local Shared=game:GetService("ReplicatedStorage").EquestrianShared
local Sim=require(Shared.living.Simulation)
local Residents=require(Shared.living.Residents)
local Reserve=require(Shared.living.Reserve)
local Vale=require(Shared.world.Vale)
local Pieces=require(script.Parent.Parent.world.RuralPieces)
local Horses=require(script.Parent.Parent.world.PilotMountService)
export type Worker={read id:string,read title:string,read shift:number,read task:string,read x:number,read z:number}
type Actor={model:Model?,position:Vector3?,tier:number,due:number,goal:Vector3?,steps:{Vector3}?,retryAt:number,failures:number,status:string?}
local function createResident(folder:Folder,id:string,name:string,role:string):Model
	local model=Instance.new("Model")
	model.Name=name
	model:SetAttribute("ResidentId",id)
	model:SetAttribute("Profession",role)
	local coat=Color3.fromRGB(84,107,84)
	local clay=Color3.fromRGB(175,121,87)
	local body=Pieces.box(model,"Tronco",0,1.65,0,1.5,1.65,.78,coat,Enum.Material.SmoothPlastic,false)
	Pieces.box(model,"Cabeça",0,2.8,0,.91,.88,.75,clay,Enum.Material.SmoothPlastic,false)
	Pieces.box(model,"Chapéu",0,3.26,0,1.45,.17,1.09,Pieces.wood,Enum.Material.Wood,false)
	Pieces.box(model,"Perna A",-.33,.49,0,.47,.98,.53,Pieces.wood,Enum.Material.SmoothPlastic,false)
	Pieces.box(model,"Perna B",.33,.49,0,.47,.98,.53,Pieces.wood,Enum.Material.SmoothPlastic,false)
	model.PrimaryPart=body
	model.Parent=folder
	return model
end
local function new(root:Folder,map:string)
	local folder=Instance.new("Folder")
	folder.Name,folder.Parent="Mundo Vivo",root
	local entities: {[string]:Actor}={}
	local fear: {[string]:number}={}
	local herdState: {[string]:string}={}
	local pathBusy=false
	local pathDue=0
	local clock=0
	local ray=RaycastParams.new()
	ray.RespectCanCollide=true
	ray.FilterType=Enum.RaycastFilterType.Exclude
	local function ground(at:Vector3): Vector3?
		local hit=workspace:Raycast(at+Vector3.yAxis*3.5,-Vector3.yAxis*12,ray)
		if not hit or hit.Material==Enum.Material.Water or hit.Normal.Y<0.75 then return nil end
		return hit.Position
	end
	local function nearest(at:Vector3,positions:{Vector3}):(number,Vector3?)
		local close=math.huge
		local who:Vector3?=nil
		for _, player in ipairs(positions) do
			local distance=(at-player).Magnitude
			if distance<close then close,who=distance,player end
		end
		return close,who
	end
	local function askPath(actor:Actor,at:Vector3,goal:Vector3)
		if pathBusy or clock<pathDue or clock<actor.retryAt then return end
		pathBusy,pathDue=true,clock+1.25
		task.spawn(function()
			local path=Pathfinding:CreatePath({AgentRadius=1.8,AgentHeight=4,AgentCanJump=false,WaypointSpacing=7})
			local ok=pcall(function() path:ComputeAsync(at,goal) end)
			if actor.goal==goal and actor.model then
				if ok and path.Status==Enum.PathStatus.Success then
					local route={}
					for _, node in ipairs(path:GetWaypoints()) do table.insert(route,node.Position) end
					actor.steps=route
					actor.failures=0
				else
					actor.failures+=1
					actor.retryAt=Sim.retry(clock,actor.failures)
				end
			end
			path:Destroy()
			pathBusy=false
		end)
	end
	local function tickActor(id:string,goal:Vector3,state:string,positions:{Vector3},make:()->Model,isHorse:boolean)
		local actor:Actor=entities[id] or {tier=3,due=0,retryAt=0,failures=0,model=nil,position=nil,goal=nil,steps=nil,status=nil}
		entities[id]=actor
		local elevation=if map=="WORLD_MARKET" then 18 else Vale.sample(if map=="WORLD_WILD" then 1834 else Vale.seed,goal.X,goal.Z).height
		local approximate=Vector3.new(goal.X,elevation,goal.Z)
		local distance=math.min(nearest(approximate,positions),(nearest(actor.position or approximate,positions)))
		actor.tier=Sim.relevance(distance,actor.tier)
		if actor.tier==3 then
			if actor.model then actor.model:Destroy();actor.model,actor.position,actor.steps=nil,nil,nil end
			actor.goal=nil
			return
		end
		if clock<actor.due then return end
		local interval=if actor.tier==1 then .4 else 1.2
		actor.due=clock+interval
		if not actor.model then
			local at=ground(approximate)
			if not at then return end
			actor.model,actor.position=make(),at
		end
		local model=assert(actor.model)
		model:SetAttribute("LivingState",state)
		model:SetAttribute("SimulationTier",actor.tier)
		local at=assert(actor.position)
		if not actor.goal or (actor.goal-approximate).Magnitude>1 then actor.goal,actor.steps=approximate,nil end
		local target=actor.steps and actor.steps[1]
		while target and (Vector3.new(target.X,at.Y,target.Z)-at).Magnitude<2 do
			table.remove(assert(actor.steps),1)
			target=assert(actor.steps)[1]
		end
		local finish=target or approximate
		local delta=Vector3.new(finish.X-at.X,0,finish.Z-at.Z)
		local lift=if isHorse then 2.9 else 1.65
		if delta.Magnitude<.7 then
			model:PivotTo(CFrame.new(at+Vector3.yAxis*lift)*model:GetPivot().Rotation)
			return
		end
		local speed=if state=="fugir" then 9 elseif isHorse then 4 else 3.5
		local step=delta.Unit*math.min(delta.Magnitude,speed*interval)
		local hit=workspace:Raycast(at+Vector3.yAxis*1.65,step,ray)
		local nextPoint=ground(at+step)
		if hit or not nextPoint or math.abs(nextPoint.Y-at.Y)>2.5 then
			actor.steps=nil
			if actor.tier==1 then askPath(actor,at,approximate) end
			return
		end
		actor.position=nextPoint
		local pivot=nextPoint+Vector3.yAxis*lift
		local frame=CFrame.lookAt(pivot,pivot+delta.Unit)
		model:PivotTo(frame)
		if not isHorse and actor.tier==1 then
			local swing=math.sin(clock*7)*.25
			for index, name in ipairs({"Perna A","Perna B"}) do
				local leg=model:FindFirstChild(name)
				if leg and leg:IsA("BasePart") then
					leg.CFrame=frame*CFrame.new(if index==1 then -.33 else .33,-1.16,0)*CFrame.Angles(if index==1 then swing else -swing,0,0)
				end
			end
		end
	end
	local workers:{Worker}={}
	local previousWorkers:{[string]:boolean}={}
	local fauna: {Part}={}
	if map~="WORLD_MARKET" then
		for _=1,3 do
			table.insert(fauna,Pieces.box(folder,"Ave silvestre",0,0,0,1.05,.12,.44,
				Color3.fromRGB(72,76,66),Enum.Material.SmoothPlastic,false))
		end
	end
	local function setWorkers(nextWorkers:{Worker})
		local active:{[string]:boolean}={}
		for _, worker in ipairs(nextWorkers) do active[worker.id]=true end
		for id in pairs(previousWorkers) do
			if not active[id] then
				local actor=entities[id]
				if actor and actor.model then actor.model:Destroy() end
				entities[id]=nil
			end
		end
		previousWorkers,workers=active,nextWorkers
	end
	local lastHerd=0
	local lastPlayers: {[number]:Vector3}={}
	local function update(now:number)
		if now<clock+.39 then return end
		clock=now
		local time=Sim.calendar(workspace:GetServerTimeNow())
		local weather=tostring(root:GetAttribute("Weather") or "sol")
		if root:GetAttribute("LivingWeather")~=weather then
			root:SetAttribute("LivingWeather",weather)
			root:SetAttribute("EnvironmentalEvent",if weather=="tempestade" then "Tempestade regional" elseif weather=="neblina" then "Visibilidade reduzida" else nil)
			workspace.GlobalWind=if weather=="tempestade" then Vector3.new(21,0,12) elseif weather=="chuva" then Vector3.new(9,0,4) else Vector3.new(3,0,1)
		end
		local disabled: {Instance}={folder}
		local positions: {Vector3}={}
		for _, p in ipairs(Players:GetPlayers()) do
			if p.Character then table.insert(positions,p.Character:GetPivot().Position);table.insert(disabled,p.Character) end
		end
		ray.FilterDescendantsInstances=disabled
		for _, resident in ipairs(Residents.people) do
			if resident.map~=map then continue end
			local state,x,z=Residents.plan(resident,time.hour,time.minute,weather)
			-- Only the active shift works in the commercial scene; the other identities stay logical.
			if resident.market and resident.shift~=(math.floor(((time.hour-6)%24)/8)+1) then
				local old=entities[resident.id]
				if old and old.model then old.model:Destroy();entities[resident.id]=nil end
				continue
			end
			tickActor(resident.id,Vector3.new(x,18,z),state,positions,function()
				return createResident(folder,resident.id,resident.name,resident.role)
			end,false)
		end
		for _, w in ipairs(workers) do
			local active=math.floor(((time.hour-6)%24)/8)+1==w.shift
			local outside=weather~="chuva" and weather~="tempestade"
			local state=if not outside then "abrigo" elseif not active then "descanso" else w.task
			local z=w.z+(if outside and active and time.minute>=20 and time.minute<40 then 3 else -2)
			tickActor(w.id,Vector3.new(w.x,18,z),state,positions,function() return createResident(folder,w.id,w.title,"Funcionário do haras") end,false)
		end
		for i,bird in ipairs(fauna) do
			local fly=time.hour>=6 and time.hour<=19 and weather~="chuva" and weather~="tempestade"
			local focus=if map=="WORLD_WILD" then Vector3.new(-83,31,25) else Vector3.new(-107,32,81)
			bird.Transparency=if fly and nearest(focus,positions)<105 then 0 else 1
			if bird.Transparency==0 then
				local angle=now*.34+i*1.6
				bird.CFrame=CFrame.new(focus+Vector3.new(math.cos(angle)*18,math.sin(angle*4)*2+i,math.sin(angle)*18))
					*CFrame.Angles(0,-angle,math.sin(angle*3)*.23)
			end
		end
		if map~="WORLD_WILD" then return end
		local speed=0
		if now-lastHerd>=2 then
			for _, p in ipairs(Players:GetPlayers()) do
				if p.Character then
					local position=p.Character:GetPivot().Position
					local previous=lastPlayers[p.UserId]
					if previous then speed=math.max(speed,(position-previous).Magnitude/math.max(2,now-lastHerd)) end
					lastPlayers[p.UserId]=position
				end
			end
			lastHerd=now
			for _, herd in ipairs(Reserve.herds) do
				local center=herd.pasture
				local lead=entities[herd.members[1]]
				local current=if lead and lead.position then lead.position else Vector3.new(center.x,18,center.z)
				local distance=nearest(current,positions)
				local _, value=Sim.approach(distance,speed,#positions,fear[herd.id] or 0)
				fear[herd.id]=value
			end
		end
		for _, herd in ipairs(Reserve.herds) do
			local state,goal=Reserve.state(herd,time.hour,fear[herd.id] or 0,herdState[herd.id],weather)
			herdState[herd.id]=state
			for index,id in ipairs(herd.members) do
				local point=Reserve.member(goal,index)
				tickActor(id,Vector3.new(point.x,18,point.z),state,positions,function()
					local visual=Horses.visual(folder,id,CFrame.identity)
					visual:SetAttribute("HerdId",herd.id)
					visual:SetAttribute("ObserveOnly",true)
					return visual
				end,true)
			end
		end
	end
	return table.freeze({update=update,setWorkers=setWorkers})
end
return table.freeze({new=new})
