--!strict

local Shared = game:GetService("ReplicatedStorage").EquestrianShared
local Mount = require(script.Parent.Parent.mount.MountState)
local Registry = require(script.Parent.Parent.horses.HorseRegistryService)
local Training = require(script.Parent.Parent.training.TrainingService)
local Care = require(script.Parent.Parent.care.HorseCareService)
local Breeding = require(script.Parent.Parent.breeding.BreedingService)
local Rules = require(Shared.world.PilotRules)
local Vale = require(Shared.world.Vale)
local Map = require(script.Parent.ValeService)
local Input = require(script.Parent.PilotInput)

local Simulation=require(Shared.living.Simulation)

local speeds = table.freeze({8, 16, 23, 32})
local names = table.freeze({"Passo", "Marcha picada (piloto)", "Marcha acelerada (piloto)", "Galope (piloto)"})
type Animal = { owner: number, model: Model, base: Part, home: Vector3 }
type Rider = {
	root: BasePart, humanoid: Humanoid, parts: { [BasePart]: boolean }, speed: number,
	autoRotate: boolean, anchored: boolean, direction: Vector3, gait: number, intentAt: number,
	safeHome: Vector3, token: number, death: RBXScriptConnection?,
}

local function visual(parent: Instance, id: string, cf: CFrame): (Model, Part)
	local model = Instance.new("Model")
	model.Name = "Cavalo provisório"
	model:SetAttribute("EquestrianHorseId",id)
	model:SetAttribute("Provisional",true)
	local coat, dark = Color3.fromRGB(108,57,34), Color3.fromRGB(45,31,25)
	local function limb(name: string, offset: Vector3, size: Vector3, color: Color3, angle: number?): Part
		local p = Map.part(model,name,size,cf*CFrame.new(offset)*CFrame.Angles(angle or 0,0,0),color,Enum.Material.SmoothPlastic,false)
		p.Shape = Enum.PartType.Ball
		return p
	end
	local base = limb("Corpo",Vector3.zero,Vector3.new(2.5,2.5,4.4),coat)
	for _, x in ipairs({-0.75,0.75}) do
		for _, z in ipairs({-1.42,1.38}) do
			limb("Membro",Vector3.new(x,-1.5,z),Vector3.new(0.57,2.85,0.68),coat)
			limb("Casco",Vector3.new(x,-2.62,z),Vector3.new(0.59,0.51,0.74),dark)
		end
		limb("Orelha",Vector3.new(x*0.48,2.36,-2.61),Vector3.new(0.20,0.58,0.29),dark)
	end
	limb("Pescoço",Vector3.new(0,1.0,-1.7),Vector3.new(1.27,2.7,1.28),coat,0.51)
	limb("Cabeça",Vector3.new(0,1.89,-2.61),Vector3.new(1.02,1.02,1.68),coat,-0.36)
	limb("Cauda",Vector3.new(0,-0.22,2.28),Vector3.new(0.45,2.9,0.60),dark,-0.32)
	model.PrimaryPart, model.Parent = base, parent
	return model, base
end

local function new(parent: Folder, available: (number) -> boolean, ownerOf: (Player) -> number?, playerFor: (number) -> Player?)
	local horses: { [string]: Animal } = {}
	local byOwner: { [number]: string } = {}
	local riders: { [number]: Rider } = {}
	local lastCommand: { [number]: number } = {}
	local sequence: { [number]: number } = {}
	local function rootFor(owner: number): (BasePart?, Humanoid?)
		local player = playerFor(owner)
		local character = player and player.Character
		local part = character and character:FindFirstChild("HumanoidRootPart")
		local human = character and character:FindFirstChildOfClass("Humanoid")
		return if part and part:IsA("BasePart") then part else nil, human
	end
	local function ray(animal: Animal, root: BasePart, target: Vector3): RaycastResult?
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = {animal.model, assert(root.Parent)}
		params.RespectCanCollide = true
		return workspace:Raycast(target+Vector3.yAxis*5,-Vector3.yAxis*13,params)
	end
	local function exitFor(animal: Animal, root: BasePart): Vector3?
		for _, side in ipairs({1,-1}) do
			local pos = animal.base.Position+animal.base.CFrame.RightVector*4*side
			local hit = ray(animal,root,pos)
			if hit and hit.Material ~= Enum.Material.Water and hit.Normal.Y>0.85 and math.abs(hit.Position.Y-pos.Y)<5.3 then
				local target = hit.Position+Vector3.yAxis*3
				local params = OverlapParams.new()
				params.FilterType = Enum.RaycastFilterType.Exclude
				params.FilterDescendantsInstances = {animal.model,assert(root.Parent)}
				params.RespectCanCollide = true
				if #workspace:GetPartBoundsInBox(CFrame.new(target),Vector3.new(2,4,2),params)==0 then return target end
			end
		end
		return nil
	end
	local mounts = Mount.new({
		now = os.clock,
		inspect = function(owner, id)
			local horse = Registry.get(owner,id)
			local animal = horses[id]
			local root,human = rootFor(owner)
			local care = if horse and Care.getBodyCondition(owner,id) then Care.get(owner,id) else nil
			return {exists = horse ~= nil, allowed = horse ~= nil and animal ~= nil and animal.owner == owner,
				mature = horse ~= nil and Breeding.growth(owner,id).canRide,
				canWork = care ~= nil and care.canWork, hasSaddle = false,
				alive = root ~= nil and human ~= nil and human.Health > 0,
				visualReady = animal ~= nil and animal.model.Parent ~= nil,
				health = if care then care.vitals.health else 0,
				energy = if care then care.vitals.energy else 0,
				trust = if care then care.vitals.trust else 0,
				distance = if root and animal then (root.Position-animal.base.Position).Magnitude else nil }
		end,
		attached = function(owner, _, token)
			local item = riders[owner]
			return item ~= nil and item.token == token and item.root.Anchored
		end,
		safeExit = function(owner,id,token)
			local rider, animal = riders[owner],horses[id]
			return rider ~= nil and animal ~= nil and rider.token==token and rider.speed<1 and exitFor(animal,rider.root)~=nil
		end,
		detached = function(owner,_,token)
			-- The root is kinematically attached, so absence of a movement tick during
			-- "dismounting" makes the detach and cleanup one server transaction.
			local r = riders[owner]
			return r ~= nil and r.token==token
		end,
		cleanup = function(owner,id,_,emergency)
			local item, animal = riders[owner],horses[id]
			local player = playerFor(owner)
			if item then
				if item.death then item.death:Disconnect() end
				if item.root.Parent then
					local exit = if animal then exitFor(animal,item.root) else nil
					if item.humanoid.Health>0 and (exit or emergency) then
						item.root.CFrame = CFrame.new(exit or item.safeHome)
						item.root.AssemblyLinearVelocity = Vector3.zero
					end
					item.root.Anchored = item.anchored
				end
				if item.humanoid.Parent then item.humanoid.AutoRotate = item.autoRotate end
				for part, collide in pairs(item.parts) do if part.Parent then part.CanCollide = collide end end
				riders[owner] = nil
			end
			if player then
				player:SetAttribute("ValeMounted",false)
				player:SetAttribute("ValeSpeed",nil)
			end
			return true
		end,
	}, {maxDistance=9,minHealth=55,minEnergy=20,minTrust=25,timeout=8,requiresSaddle=false})
	local function mount(player: Player, id: string)
		local owner = ownerOf(player)
		if not owner or not available(owner) then return end
		local root,human = rootFor(owner)
		local horse = horses[id]
		if not root or root.Anchored or not human or human.Sit or not horse then return end
		local seat = horse.base.CFrame*CFrame.new(0,2,0)
		local reserved = mounts.requestMount(owner,id)
		if not reserved then return end
		local parts: { [BasePart]: boolean } = {}
		for _, descendant in ipairs(assert(root.Parent):GetDescendants()) do
			if descendant:IsA("BasePart") then parts[descendant] = descendant.CanCollide; descendant.CanCollide = false end
		end
		player:SetAttribute("ValeHorseEnergy",assert(Registry.get(owner,id)).state.energy)
		player:SetAttribute("ValeHorseHealth",assert(Registry.get(owner,id)).state.health)
		local item: Rider = { root=root,humanoid=human,parts=parts,speed=0,autoRotate=human.AutoRotate,anchored=root.Anchored,
			direction=Vector3.zero,gait=1,intentAt=0,safeHome=root.Position,token=reserved.token }
		riders[owner] = item
		root.Anchored, human.AutoRotate, root.CFrame = true,false,seat
		if mounts.confirmMount(owner,reserved.token) then
			item.death = human.Died:Connect(function() mounts.invalidateRider(owner,"death") end)
			player:SetAttribute("ValeMounted",true)
			player:SetAttribute("ValeHorse",assert(Registry.get(owner,id)).profile.name)
			player:SetAttribute("ValeGait","Parado")
		else mounts.invalidateRider(owner,"ineligible") end
	end
	local function add(owner: number, at: Vector3, allowed: ((string)->boolean)?)
		if byOwner[owner] then return end
		local entry: (typeof(Registry.list(owner)[1]))? = nil
		for _, row in ipairs(Registry.list(owner)) do
			if not allowed or allowed(row.id) then entry=row;break end
		end
		if not entry then return end
		local horseId=entry.id
		local model, base = visual(parent,entry.id,CFrame.new(at+Vector3.yAxis*2.9))
		horses[entry.id], byOwner[owner] = { owner=owner,model=model,base=base,home=at },entry.id
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText,prompt.ObjectText,prompt.MaxActivationDistance,prompt.KeyboardKeyCode = "Montar", "Cavalo provisório · "..entry.profile.name,8,Enum.KeyCode.E
		prompt.Parent = base
		prompt.Triggered:Connect(function(player) mount(player,horseId) end)
	end
	local function remove(owner: number, reason: Mount.Reason)
		mounts.invalidateRider(owner,reason)
		lastCommand[owner],sequence[owner] = nil,nil
		if reason=="disconnected" or reason=="shutdown" then
			local id = byOwner[owner]
			local horse = id and horses[id]
			if id and horse then mounts.invalidateHorse(id,"horse_removed"); horse.model:Destroy(); horses[id] = nil end
			byOwner[owner] = nil
		end
	end
	local function command(player: Player, seq: unknown, kind: unknown, a: unknown, b: unknown, c: unknown)
		local owner = ownerOf(player)
		if not owner then return end
		local item = riders[owner]
		if not item or not available(owner) or type(seq)~="number" then return end
		local now = os.clock()
		if not Rules.fresh(now,lastCommand[owner] or -1,seq,sequence[owner] or 0) then return end
		local intent = Input.decode(kind,a,b,c)
		if not intent then return end
		lastCommand[owner], sequence[owner] = now,seq
		if intent.kind=="move" then
			item.direction, item.intentAt = Vector3.new(intent.x or 0,0,intent.z or 0),now
		elseif intent.kind=="gait" then item.gait = math.clamp(item.gait+(intent.step or 0),1,#speeds)
		elseif intent.kind=="dismount" then
			item.direction = Vector3.zero
			if mounts.requestDismount(owner,item.token) then mounts.confirmDismount(owner,item.token) end
		end
		-- Jump remains unavailable until collision and landing can be tested in Studio.
	end
	local function step(dt: number)
		local now = os.clock()
		for owner,item in pairs(riders) do
			local entry = mounts.rider(owner)
			local animal = entry and horses[entry.horse]
			if not entry or entry.phase~="mounted" or not animal or not animal.model.Parent or not item.root.Parent or item.humanoid.Health<=0 then
				mounts.invalidateRider(owner,"horse_removed")
				continue
			end
			local direction = if now-item.intentAt<0.45 then item.direction else Vector3.zero
			local length = direction.Magnitude
			local goal = speeds[item.gait] * length
			item.speed = Rules.speed(item.speed,goal,dt)
			local forward = animal.base.CFrame.LookVector
			if length>0.025 then
				local target = direction.Unit
				local angle = math.atan2(forward:Cross(target).Y,forward:Dot(target))
				forward = CFrame.Angles(0,math.clamp(angle,-3.2*dt,3.2*dt),0):VectorToWorldSpace(forward)
			end
			local pos = animal.base.Position
			local mantle = forward * item.speed * dt
			local dest = pos+mantle
			local floor = ray(animal,item.root,dest)
			local valid = floor and floor.Material~=Enum.Material.Water and floor.Normal.Y>0.84
				and math.abs(floor.Position.Y+2.9-pos.Y)<1.25 and math.max(math.abs(dest.X),math.abs(dest.Z))<Vale.size/2-5
			if valid and item.speed>0.03 then
				local params = RaycastParams.new()
				params.FilterType = Enum.RaycastFilterType.Exclude
				params.FilterDescendantsInstances = {animal.model, assert(item.root.Parent)}
				params.RespectCanCollide = true
				local obstacle = workspace:Blockcast(CFrame.lookAt(pos+Vector3.yAxis*0.9,pos+Vector3.yAxis*0.9+forward),
					Vector3.new(2.2,4,3.4),mantle+forward*0.65,params)
				if obstacle or not floor then item.speed = 0
				else
					dest = Vector3.new(dest.X,floor.Position.Y+2.9,dest.Z)
					animal.model:PivotTo(CFrame.lookAt(dest,dest+forward))
					local exit = exitFor(animal,item.root)
					if exit then item.safeHome = exit end
				end
			elseif not valid then item.speed = 0 end
			item.root.CFrame = animal.base.CFrame*CFrame.new(0,2,0)
			local player = playerFor(owner)
			if player then
				player:SetAttribute("ValeSpeed",math.round(item.speed))
				player:SetAttribute("ValeGait",if item.speed<0.4 then "Parado" else names[item.gait])
			end
		end
	end
	local function rideFor(owner: number, id: string): (number?, number?)
		local record, rider = mounts.rider(owner), riders[owner]
		if record and record.horse==id and record.phase=="mounted" and rider then
			return rider.gait,rider.speed
		end
		return nil,nil
	end
	local function refreshVitals(owner: number)
		local rider = mounts.rider(owner)
		local player = playerFor(owner)
		if not rider or not player or not Care.getBodyCondition(owner,rider.horse) then return end
		local projection = Care.get(owner,rider.horse)
		player:SetAttribute("ValeHorseHealth",math.round(projection.vitals.health))
		player:SetAttribute("ValeHorseEnergy",math.round(projection.vitals.energy))
		player:SetAttribute("ValeHorseSatiety",math.round(projection.state.needs.satiety))
		player:SetAttribute("ValeHorseHydration",math.round(projection.state.needs.hydration))
		local active=Training.projection(owner,rider.horse).active
		player:SetAttribute("ValeHorseTraining",if active then string.gsub(active.activity,"_"," ") else "Sem treino ativo")
		if not projection.canWork then mounts.invalidateRider(owner,"ineligible") end
	end
	local idleDue=0
	local function idle(now:number,weather:string,hour:number)
		if now<idleDue then return end
		idleDue=now+1.4
		local rs=RaycastParams.new()
		rs.RespectCanCollide=true
		rs.FilterType=Enum.RaycastFilterType.Exclude
		for id,animal in pairs(horses) do
			local owner=animal.owner
			if mounts.rider(owner) or not animal.model.Parent then continue end
			local horse=Registry.get(owner,id)
			if not horse or not Care.getBodyCondition(owner,id) then continue end
			local player=playerFor(owner)
			local character=player and player.Character
			if not character then continue end
			local at=animal.base.Position
			local distance=(character:GetPivot().Position-at).Magnitude
			if distance>144 then continue end
			local projection=Care.get(owner,id)
			local other=math.huge
			for _, neighbor in pairs(horses) do if neighbor~=animal then other=math.min(other,(neighbor.base.Position-at).Magnitude) end end
			local state=Simulation.horse({satiety=projection.state.needs.satiety,hydration=projection.state.needs.hydration,
				energy=projection.vitals.energy,health=projection.vitals.health,trust=horse.state.trust},
				{weather=weather,training=Training.projection(owner,id).active~=nil,temper=horse.profile.temperamentId,
					warm=weather=="sol",proximity=math.min(distance,other)},hour)
			animal.model:SetAttribute("LivingState",state)
			if state=="treino" or state=="repouso" or state=="observar" or (at-animal.home).Magnitude>10 then continue end
			local goal=animal.home
			if state~="abrigo" and state~="sombra" then
				local angle=math.floor(now/5)*.8
				goal+=Vector3.new(math.cos(angle)*2.8,0,math.sin(angle)*2.8)
			end
			local delta=Vector3.new(goal.X-at.X,0,goal.Z-at.Z)
			if delta.Magnitude<.65 then continue end
			local step=delta.Unit*math.min(delta.Magnitude,1.05)
			rs.FilterDescendantsInstances={animal.model,character}
			local floor=workspace:Raycast(at+step+Vector3.yAxis*3,-Vector3.yAxis*9,rs)
			local obstruction=workspace:Blockcast(CFrame.new(at),Vector3.new(2.2,3.1,3.4),step,rs)
			if floor and not obstruction and floor.Material~=Enum.Material.Water and floor.Normal.Y>.8 and math.abs(floor.Position.Y+2.9-at.Y)<1.25 then
				local pivot=floor.Position+Vector3.yAxis*2.9
				animal.model:PivotTo(CFrame.lookAt(pivot,pivot+delta.Unit))
			end
		end
	end
	local function horsePosition(owner: number, id: string): Vector3?
		local animal = horses[id]
		return if animal and animal.owner==owner and animal.model.Parent then animal.base.Position else nil
	end
	return table.freeze({ add = add, remove = remove, command = command, step = step, sweep = mounts.tick, horsePosition = horsePosition,
		rideFor = rideFor, refreshVitals=refreshVitals,idle=idle })
end

return table.freeze({ new = new, visual = visual })
