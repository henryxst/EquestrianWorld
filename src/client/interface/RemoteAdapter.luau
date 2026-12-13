--!strict

local Players=game:GetService("Players")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.EquestrianShared
local Controller = require(Shared.interface.InterfaceController)
local Model = require(Shared.interface.InterfaceModel)

type Callback = (unknown, string?) -> ()

local function new(): (Controller.Adapter, (()->()) -> (), () -> (), ((Model.Route, string?) -> ()) -> ())
	local pending: { [string]: Callback } = {}
	local connections: { RBXScriptConnection } = {}
	local events: RemoteEvent? = nil
	local started = false
	local destroyed = false
	local refresh: (() -> ())? = nil
	local navigate: ((Model.Route, string?) -> ())? = nil
	local function connect(): boolean
		if started then return events ~= nil end
		local folder = ReplicatedStorage:FindFirstChild("EquestrianTransport")
		local request = if folder then folder:FindFirstChild("Request") else nil
		local reply = if folder then folder:FindFirstChild("Reply") else nil
		local updates = if folder then folder:FindFirstChild("Update") else nil
		if not (request and request:IsA("RemoteEvent") and reply and reply:IsA("RemoteEvent")
			and updates and updates:IsA("RemoteEvent")) then return false end
		started, events = true, request
		table.insert(connections, reply.OnClientEvent:Connect(function(raw: unknown)
			if type(raw) ~= "table" then return end
			local envelope = raw :: { [string]: unknown }
			if envelope.protocol ~= 1 or type(envelope.id) ~= "string" or type(envelope.ok) ~= "boolean" then return end
			local callback = pending[envelope.id]
			if not callback then return end
			pending[envelope.id] = nil
			if envelope.ok then callback(envelope.payload, nil)
			else callback(nil, if type(envelope.code) == "string" then envelope.code else "load_failed") end
		end))
		table.insert(connections, updates.OnClientEvent:Connect(function(raw: unknown)
			if type(raw) ~= "table" then return end
			local envelope = raw :: { [string]: unknown }
			if envelope.protocol ~= 1 then return end
			if envelope.kind == "profile" and (envelope.state == "ready" or envelope.state == "failed") and refresh then refresh() end
			if envelope.kind=="routine" and type(envelope.text)=="string" and #envelope.text<=170 then
				Players.LocalPlayer:SetAttribute("ValeRoutineNotice",envelope.text)
			end
			local route = envelope.route
			if envelope.kind == "navigate" and navigate and (route == "market" or route == "horses" or route == "exploration"
				or route=="property" or route=="territory" or route=="worldmap") then
				navigate(route,if type(envelope.subject) == "string" then envelope.subject else nil)
			end
		end))
		return true
	end
	local function send(method: string, value: unknown, callback: Callback): () -> ()
		local id = HttpService:GenerateGUID(false)
		local cancelled = false
		-- Replication may finish after the local bootstrap.
		task.spawn(function()
			local deadline = os.clock() + 30
			repeat
				if cancelled or destroyed then return end
				if connect() then break end
				if ReplicatedStorage:GetAttribute("EquestrianBootState") == "failed" then
					callback(nil, "server_start_failed")
					return
				end
				task.wait(0.25)
			until os.clock() >= deadline
			if cancelled or destroyed then return end
			local event = events
			if not event then callback(nil, "disconnected"); return end
			pending[id] = callback
			event:FireServer({ protocol = 1, id = id, method = method, payload = value })
			task.delay(8, function()
				local awaiting = pending[id]
				pending[id] = nil
				if awaiting then awaiting(nil, "timeout") end
			end)
		end)
		return function()
			cancelled = true
			pending[id] = nil
		end
	end
	return {
		mode = "services",
		read = function(query: Model.Query, received: Callback) return send("read", query, received) end,
		act = function(intent: Model.Intent, received: Callback)
			return send("act", intent, function(payload, failure)
				if failure == "rate_limited" or failure == "unavailable"
					or failure == "profile_loading" or failure == "profile_locked" or failure == "profile_failed" then
					received({ requestId = intent.requestId, ok = false, code = failure }, nil)
				else
					received(payload, failure)
				end
			end)
		end,
	}, function(callback) refresh = callback end, function()
		destroyed, refresh, navigate = true, nil, nil
		table.clear(pending)
		for _, connection in ipairs(connections) do connection:Disconnect() end
		table.clear(connections)
	end, function(callback) navigate = callback end
end

return table.freeze({ new = new })
