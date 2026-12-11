--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage.EquestrianShared
local Protocol = require(Shared.interface.TransportProtocol)
local Gateway = require(script.Parent.RemoteGateway)
local Container = require(script.Parent.ServiceContainer)
local DataStore = require(script.Parent.Parent.persistence.DataStoreAdapter)
local Vale = require(script.Parent.Parent.world.ValeService)
local PilotService = require(script.Parent.Parent.world.PilotService)
local Input = require(script.Parent.Parent.world.PilotInput)
local Memory = require(script.Parent.Parent.persistence.MemoryStorage)

local function log(event: string, reason: string)
	print(string.format("[Equestrian] event=%s outcome=%s", event, reason))
end

local function start()
	local persistent = game:GetAttribute("EquestrianPersistenceTest") == true
	assert(not persistent or (RunService:IsStudio() and game.PlaceId > 0), "persistência real restrita a um place de teste no Studio")
	local storage = if persistent then DataStore.new("Equestrian_Test_" .. game.PlaceId, "stage13") else Memory.new()
	local folder = Instance.new("Folder")
	folder.Name = "EquestrianTransport"
	local function event(name: string): RemoteEvent
		local remote = Instance.new("RemoteEvent")
		remote.Name, remote.Parent = name, folder
		return remote
	end
	local request, reply, update = event("Request"), event("Reply"), event("Update")
	local eligible: (number) -> boolean = function() return false end
	local usePilot = RunService:IsStudio() and game:GetAttribute("EquestrianDisableVale") ~= true
	assert(not persistent or usePilot, "execute armazenamento de teste com a restauração do piloto habilitada")
	local studioMemory = usePilot and not persistent
	local function ownerOf(player: Player): number? return Input.ownerId(player.UserId,studioMemory) end
	local function playerFor(owner: number): Player? return Players:GetPlayerByUserId(Input.rawId(owner,studioMemory)) end
	local pilot = if usePilot then PilotService.new(Vale.build(),function(owner) return eligible(owner) end,function(player, route, subject)
			update:FireClient(player,{protocol=1,kind="navigate",route=route,subject=subject})
		end,game:GetAttribute("EquestrianCaptureQA")==true and not persistent,ownerOf,playerFor) else nil
	local runtime = Container.new(storage, persistent, log, pilot)
	local session = runtime.session
	eligible = session.available
	local gateway = Gateway.new({
		unpack = Protocol.unpack,
		pilot = pilot ~= nil, captureQA = pilot ~= nil and pilot.captureEnabled,
		available = session.available,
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
		run = session.run, apply = runtime.apply,
		now = os.clock,
		log = function(event: string, reason: string)
			-- Repeated hostile input is limited at the gateway, and per-request payloads are never logged.
			if event ~= "rejected" then log(event, reason) end
		end,
	})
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

	local function enterPending()
		for player in pairs(pending) do
			local owner = ownerOf(player)
			if player.Parent ~= Players or not owner then pending[player] = nil
			elseif session.enter(owner) then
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

	local connections = {
		request.OnServerEvent:Connect(function(player: Player, raw: unknown)
			if stopping or Players:GetPlayerByUserId(player.UserId) ~= player then return end
			local owner = ownerOf(player)
			if not owner then return end
			local result = gateway.handle(owner, raw)
			if result and player.Parent == Players then
				if pilot and session.available(owner) then player:SetAttribute("ValeRevision",session.revision(owner)) end
				reply:FireClient(player, result)
			end
		end),
		Players.PlayerAdded:Connect(track),
		Players.PlayerRemoving:Connect(function(player: Player)
			pending[player] = nil
			local reset = characters[player]
			if reset then for _, connection in ipairs(reset) do connection:Disconnect() end; characters[player] = nil end
			local owner = ownerOf(player)
			if not owner then return end
			if pilot then pilot.release(owner) end
			gateway.forget(owner)
			if session.available(owner) then runtime.disconnect(owner) end
			session.leave(owner)
		end),
	}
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
			delta = 0
		end))
	end
	folder.Parent = ReplicatedStorage
	for _, player in ipairs(Players:GetPlayers()) do track(player) end

	task.spawn(function()
		session.start()
		local nextLockCheck = os.clock() + 35
		while not stopping do
			if session.phase() == "locked" and os.clock() >= nextLockCheck then
				nextLockCheck = os.clock() + 35
				session.start()
			end
			enterPending()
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
