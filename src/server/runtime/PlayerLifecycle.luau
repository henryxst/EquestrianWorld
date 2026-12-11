--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage.EquestrianShared
local Protocol = require(Shared.interface.TransportProtocol)
local Gateway = require(script.Parent.RemoteGateway)
local Container = require(script.Parent.ServiceContainer)
local DataStore = require(script.Parent.Parent.persistence.DataStoreAdapter)
local Memory = require(script.Parent.Parent.persistence.MemoryStorage)

local function log(event: string, reason: string)
	print(string.format("[Equestrian] event=%s outcome=%s", event, reason))
end

local function start()
	local persistent = game:GetAttribute("EquestrianPersistenceTest") == true
	assert(not persistent or (RunService:IsStudio() and game.PlaceId > 0), "persistência real restrita a um place de teste no Studio")
	local storage = if persistent then DataStore.new("Equestrian_Test_" .. game.PlaceId, "stage13") else Memory.new()
	local runtime = Container.new(storage, persistent, log)
	local session = runtime.session
	local gateway = Gateway.new({
		unpack = Protocol.unpack,
		available = session.available,
		unavailable = function()
			local phase = session.phase()
			if phase == "failed" then return "profile_failed" end
			if phase == "locked" then return "profile_locked" end
			return "profile_loading"
		end,
		read = function(owner: number, query)
			local player = Players:GetPlayerByUserId(owner)
			if not player then return nil, "unavailable" end
			return runtime.read(player, query)
		end,
		run = session.run, apply = runtime.apply,
		now = os.clock,
		log = function(event: string, reason: string)
			-- Repeated hostile input is limited at the gateway, and per-request payloads are never logged.
			if event ~= "rejected" then log(event, reason) end
		end,
	})
	local folder = Instance.new("Folder")
	folder.Name = "EquestrianTransport"
	local function event(name: string): RemoteEvent
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
		return remote
	end
	local request, reply, update = event("Request"), event("Reply"), event("Update")
	local pending: { [Player]: boolean } = {}
	local characters: { [Player]: RBXScriptConnection } = {}
	local function track(player: Player)
		pending[player] = true
		characters[player] = player.CharacterRemoving:Connect(function()
			runtime.resetMount(player.UserId, "respawn")
		end)
	end
	local stopping = false

	local function report(player: Player, state: string)
		if player.Parent == Players then update:FireClient(player, { protocol = 1, kind = "profile", state = state }) end
	end

	local function enterPending()
		for player in pairs(pending) do
			if player.Parent ~= Players then pending[player] = nil
			elseif session.enter(player.UserId) then
				pending[player] = nil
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
			local result = gateway.handle(player.UserId, raw)
			if result and player.Parent == Players then reply:FireClient(player, result) end
		end),
		Players.PlayerAdded:Connect(track),
		Players.PlayerRemoving:Connect(function(player: Player)
			pending[player] = nil
			local reset = characters[player]
			if reset then reset:Disconnect(); characters[player] = nil end
			runtime.resetMount(player.UserId, "disconnected")
			gateway.forget(player.UserId)
			if session.available(player.UserId) then runtime.disconnect(player.UserId) end
			session.leave(player.UserId)
		end),
	}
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
			runtime.sweepMounts()
			task.wait(2)
		end
	end)

	game:BindToClose(function()
		stopping = true
		for _, connection in ipairs(connections) do connection:Disconnect() end
		for player, connection in pairs(characters) do
			connection:Disconnect()
			runtime.resetMount(player.UserId, "shutdown")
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
