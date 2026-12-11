--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProjectInfo = require(ReplicatedStorage.EquestrianShared.ProjectInfo)
local InterfaceApp = require(script.Parent.interface.InterfaceApp)
local WorldClient = require(script.Parent.world.WorldClient)
local Remote = require(script.Parent.interface.RemoteAdapter)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui
local adapter, subscribe, close, binding = Remote.new()
local stop, navigate = InterfaceApp.create(playerGui, adapter, subscribe)
binding(navigate)
local stopWorld: (() -> ())? = nil
local disposed = false
task.spawn(function()
	local world = workspace:WaitForChild("ValeDosMarchadores",15)
	local transport = ReplicatedStorage:WaitForChild("EquestrianTransport",30)
	local remote = transport and transport:FindFirstChild("Ride")
	if world and remote and remote:IsA("RemoteEvent") and not disposed then stopWorld = WorldClient.start(world,remote,adapter) end
end)
script.Destroying:Connect(function()
	disposed = true
	if stopWorld then stopWorld() end
	stop()
	close()
end)
print(string.format("[%s] Cliente iniciado.", ProjectInfo.Name))
