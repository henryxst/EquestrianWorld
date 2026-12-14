--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local TeleportService = game:GetService("TeleportService")
local Shared = ReplicatedStorage.EquestrianShared
local Protocol = require(Shared.interface.TransportProtocol)
local Model = require(Shared.interface.InterfaceModel)
local World = require(Shared.universe.WorldCatalog)
local Universe = require(script.Parent.Parent.universe.UniverseService)
local Travel = require(Shared.universe.TravelState)
local Transfer = require(script.Parent.Parent.universe.WorldTransferService)
local TerritoryPlan=require(Shared.universe.TerritoryPlan)
local Workforce=require(Shared.living.Workforce)
local Living=require(script.Parent.Parent.living.LivingSceneService)
local Scene = require(script.Parent.Parent.universe.PlaceSceneService)
local Gateway = require(script.Parent.RemoteGateway)
local Container = require(script.Parent.ServiceContainer)
local Vale = require(script.Parent.Parent.world.ValeService)
local PilotService = require(script.Parent.Parent.world.PilotService)
local Input = require(script.Parent.Parent.world.PilotInput)
local Memory = require(script.Parent.Parent.persistence.MemoryStorage)
local Session = require(script.Parent.Parent.persistence.WorldSession)

local function log(event: string, reason: string)
	print(string.format("[Equestrian] event=%s outcome=%s", event, reason))
end

local Flags = require(script.Parent.Parent.career.FeatureFlags)
local Specialty = require(game:GetService("ReplicatedStorage").EquestrianShared.career.SpecialtyPlan)

local function start()
	local id=ServerStorage:FindFirstChild("EquestrianWorldId")
	local context=if id and id:IsA("StringValue") then assert(World.get(id.Value),"mapa Rojo inválido") else nil
	local localPreview = RunService:IsStudio() and context ~= nil and not context.ready
		and (context.id == "WORLD_WILD" or Specialty.get(context.id) ~= nil)
	if context and not context.ready and not localPreview then
		if RunService:IsStudio() then Scene.build(context) end
		return
	end
	local legacyTest=game:GetAttribute("EquestrianPersistenceTest")==true
	local durable=game:GetAttribute("EquestrianMultiPlaceTest")==true
	assert(not legacyTest or (not context and RunService:IsStudio() and game.PlaceId>0),"persistência legado exige piloto de teste")
	assert(not durable or (not localPreview and context and game.GameId>0 and game.PlaceId>0 and (RunService:IsStudio()
		or (game.PrivateServerId~="" and game.PrivateServerOwnerId==0))),"multi-place de teste exige place autorizado e servidor reservado")
	local places: {[string]:number}=if durable then Transfer.configuration(assert(context)) else {}
	local persistent=legacyTest or durable
	local function makeStorage(): Session.Storage
		if not persistent then return Memory.new() end
		local DataStore = require(script.Parent.Parent.persistence.DataStoreAdapter)
		return if durable then DataStore.new("Equestrian_Test_"..game.GameId,"stage18_universe")
			else DataStore.new("Equestrian_Test_"..game.PlaceId,"stage13")
	end
	local storage = makeStorage()
	local folder = Instance.new("Folder")
	folder.Name = "EquestrianTransport"
	local function event(name: string): RemoteEvent
		local remote = Instance.new("RemoteEvent")
		remote.Name, remote.Parent = name, folder
		return remote
	end
	local request, reply, update = event("Request"), event("Reply"), event("Update")
	local eligible: (number) -> boolean = function() return false end
	local function navigate(player: Player,route: string,subject: string?)
		update:FireClient(player,{protocol=1,kind="navigate",route=route,subject=subject})
	end
	local usePilot=(RunService:IsStudio() or durable) and game:GetAttribute("EquestrianDisableVale")~=true
	assert(not persistent or usePilot,"execute armazenamento de teste com a restauração do mundo habilitada")
	local studioMemory=usePilot and not persistent
	local function ownerOf(player: Player): number? return Input.ownerId(player.UserId,studioMemory) end
	local function playerFor(owner: number): Player? return Players:GetPlayerByUserId(Input.rawId(owner,studioMemory)) end
	local root=if not usePilot then nil elseif context then Scene.build(context) else Vale.build()
	local living=if context and root then Living.new(root,context.id) else nil
	local universe=if context and root then Universe.new(context,root,places,durable,playerFor,navigate,
		function(owner) return eligible(owner) end,ownerOf) else nil
	local pilot=if root then PilotService.new(root,function(owner) return eligible(owner) end,navigate,
		not context and game:GetAttribute("EquestrianCaptureQA")==true and not persistent,ownerOf,playerFor,context,
		if universe and durable then function(horse) return universe.travel.horseAt(horse)==universe.world.id end else nil) else nil
	local flags = Flags.resolve(studioMemory, if context then context.id else nil, game:GetAttribute("EquestrianLocalShow") == true, game:GetAttribute("EquestrianLocalHorseMarket") == true)
	local runtime=Container.new(storage,persistent,log,pilot,universe,flags)
	local session=runtime.session
	local admitted: {[number]:boolean}={}
	local sealing=false
	eligible=function(owner)
		return session.available(owner) and (not durable or (admitted[owner]==true and
			(not universe or universe.travel.pending(owner)==nil)))
	end
	local gateway = Gateway.new({
		unpack = Protocol.unpack,
		pilot = pilot ~= nil, captureQA = pilot ~= nil and pilot.captureEnabled, universe=universe~=nil, localShow=flags.localShow, localHorseMarket=flags.localHorseMarket,
		available = eligible,
		unavailable = function()
			local phase = session.phase()
			if phase == "failed" then return "profile_failed" end
			if phase == "locked" then return "profile_locked" end
			return "profile_loading"
		end,
		read = function(owner: number, query)
			local player = playerFor(owner)
			if not player then return nil, "unavailable" end
			return runtime.read(player, query, owner)
		end,
		run = session.run, apply = function(owner,action) return runtime.apply(owner,Model.intent(action)) end,
		now = os.clock,
		log = function(event: string, reason: string)
			-- Repeated hostile input is limited at the gateway, and per-request payloads are never logged.
			if event ~= "rejected" then log(event, reason) end
		end,
	})
	local admissionCapacity=if context then context.capacity else math.huge
	local pending: { [Player]: boolean } = {}
	local characters: { [Player]: { RBXScriptConnection } } = {}
	local function track(player: Player)
		local owner = ownerOf(player)
		if not owner then return end
		pending[player] = true
		characters[player] = {
			player.CharacterRemoving:Connect(function()
				if pilot then pilot.rides.remove(owner,"respawn") end
			end),
			player.CharacterAppearanceLoaded:Connect(function()
				if pilot and session.available(owner) then pilot.appearance(player) end
			end),
		}
	end
	local stopping = false

	local function report(player: Player, state: string)
		if player.Parent == Players then update:FireClient(player, { protocol = 1, kind = "profile", state = state }) end
	end

	local function admitTravel(player:Player,owner:number):boolean
		local current=universe
		if not durable or not current then return true end
		local trip=current.travel.pending(owner)
		if not trip then return current.travel.where(owner)==current.world.id end
		local pass=Transfer.arrival(player,places,trip)
		local filing=if pass and trip.destination==current.world.id then "arrive_" else "recover_"
		if filing=="recover_" and (trip.origin~=current.world.id or os.time()<trip.expires) then return false end
		local version=session.revision(owner)
		if not version then return false end
		local result=session.run(owner,filing..trip.id,filing..trip.id,version,function()
			if filing=="arrive_" then return current.travel.receive(owner,trip.id,current.world.id) end
			return current.travel.recover(owner,current.world.id,true),"blocked"
		end)
		if not result.ok then return false end
		return session.save()
	end

	local function enterPending()
		if sealing then return end
		local occupants=0
		for _ in pairs(admitted) do occupants+=1 end
		for player in pairs(pending) do
			local owner = ownerOf(player)
			if player.Parent ~= Players or not owner then pending[player] = nil
			elseif occupants>=admissionCapacity then report(player,"locked")
			elseif session.enter(owner) then
				if not admitTravel(player,owner) then
					report(player,"locked")
					continue
				end
				admitted[owner]=true
				runtime.showPresence(owner, true)
				occupants+=1
				pending[player] = nil
				if pilot then
					assert(pilot).assign(player)
					player:SetAttribute("ValeRevision",session.revision(owner))
				end
				report(player, "ready")
			elseif session.phase() == "failed" or session.phase() == "locked" then
				report(player, session.phase())
				if session.phase() == "failed" then pending[player] = nil end
			end
		end
	end

	local inflight: {[Player]:{ticket:Travel.Ticket,place:number,attempts:number}}={}
	local function handoff(player:Player,owner:number)
		if not universe or sealing then return end
		local ticket=universe.travel.pending(owner)
		if not ticket then return end
		sealing=true
		task.defer(function()
			if not session.save() or not session.shutdown() then
				report(player,"failed")
				return
			end
			local place=places[ticket.destination]
			if not place or player.Parent~=Players then return end
			inflight[player]={ticket=ticket,place=place,attempts=1}
			if not Transfer.dispatch(player,ticket,place) then
				inflight[player]=nil
				report(player,"locked")
			end
		end)
	end
	local connections = {
		request.OnServerEvent:Connect(function(player: Player, raw: unknown)
			if stopping or Players:GetPlayerByUserId(player.UserId) ~= player then return end
			local owner = ownerOf(player)
			if not owner then return end
			local result = gateway.handle(owner, raw)
			if result and player.Parent == Players then
				if pilot and session.available(owner) then player:SetAttribute("ValeRevision",session.revision(owner)) end
				reply:FireClient(player, result)
				if durable then handoff(player,owner) end
			end
		end),
		Players.PlayerAdded:Connect(track),
		Players.PlayerRemoving:Connect(function(player: Player)
			pending[player],inflight[player] = nil,nil
			local reset = characters[player]
			if reset then for _, connection in ipairs(reset) do connection:Disconnect() end; characters[player] = nil end
			local owner = ownerOf(player)
			if not owner then return end
			admitted[owner]=nil
			if pilot then pilot.release(owner) end
			gateway.forget(owner)
			if session.available(owner) then
				runtime.showPresence(owner, false)
				runtime.disconnect(owner)
			end
			session.leave(owner)
		end),
	}
	if durable then
		table.insert(connections,TeleportService.TeleportInitFailed:Connect(function(player,_,_,placeId)
			local record=inflight[player]
			if not record or record.place~=placeId then return end
			if record.attempts>=2 or os.time()>=record.ticket.expires then
				inflight[player]=nil
				report(player,"locked")
				return
			end
			record.attempts+=1
			task.delay(2,function()
				if inflight[player]==record and player.Parent==Players and not Transfer.dispatch(player,record.ticket,record.place) then
					inflight[player]=nil
					report(player,"locked")
				end
			end)
		end))
	end
	if pilot then
		local ride = event("Ride")
		table.insert(connections,ride.OnServerEvent:Connect(function(player,seq,kind,a,b,c)
			if not stopping and pilot and Players:GetPlayerByUserId(player.UserId)==player then pilot.rides.command(player,seq,kind,a,b,c) end
		end))
		local delta = 0
		table.insert(connections,RunService.Heartbeat:Connect(function(elapsed)
			delta += elapsed
			if delta < 0.05 then return end
			if pilot and not stopping then pilot.step(math.min(delta,0.12)) end
			if living and not stopping then assert(living).update(os.clock()) end
			delta = 0
		end))
	end
	folder.Parent = ReplicatedStorage
	for _, player in ipairs(Players:GetPlayers()) do track(player) end

	task.spawn(function()
		if session.start() and universe then assert(universe).rebuild() end
		local nextLockCheck = os.clock() + 35
		local nextRoster=0
		while not stopping do
			if session.phase() == "locked" and os.clock() >= nextLockCheck then
				nextLockCheck = os.clock() + 35
				if session.start() and universe then assert(universe).rebuild() end
			end
			enterPending()
			runtime.showStep()
			if runtime.staffStep() then
				local staff=runtime.staff
				if staff then
					for owner in pairs(admitted) do
						local record=staff.records(owner)
						local player=playerFor(owner)
						local latest=if record then record.notes[#record.notes] else nil
						if player and latest then
							update:FireClient(player,{protocol=1,kind="routine",text=latest.kind.." · "..latest.result})
						end
					end
				end
			end
			if living and universe and universe.world.id=="WORLD_HOME" and os.clock()>=nextRoster then
				nextRoster=os.clock()+5
				local workers: {Living.Worker}={}
				local staff=runtime.staff
				local shown: {[number]:boolean}={}
				if staff then
					for _, plot in ipairs(TerritoryPlan.parcels) do
						local estate=universe.territory.inspect(plot.id)
						if not estate or shown[estate.owner] then continue end
						shown[estate.owner]=true
						local record=staff.records(estate.owner)
						if record then
							for index,worker in ipairs(record.staff) do
								if #workers>=16 then break end
								table.insert(workers,{id="staff_"..worker.id,title=Workforce.nameFor(worker.id).." · "..Workforce.jobs[worker.role].title,
									shift=worker.shift,task=worker.task,x=plot.x-8+4*index,z=plot.z})
							end
						end
					end
				end
				assert(living).setWorkers(workers)
			end
			session.tick()
			if pilot then assert(pilot).rides.sweep(); runtime.sceneStep() end
			task.wait(2)
		end
	end)

	game:BindToClose(function()
		stopping = true
		for _, connection in ipairs(connections) do connection:Disconnect() end
		for player, listeners in pairs(characters) do
			for _, connection in ipairs(listeners) do connection:Disconnect() end
			local owner = ownerOf(player)
			if pilot and owner then assert(pilot).release(owner) end
		end
		table.clear(characters)
		folder:Destroy()
		local deadline = os.clock() + 12
		repeat
			if session.shutdown() then return end
			if session.phase() == "locked" or session.phase() == "failed" then break end
			task.wait(0.3)
		until os.clock() >= deadline
		log("shutdown", "unconfirmed")
	end)
end

return table.freeze({ start = start })
