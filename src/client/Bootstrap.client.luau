--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProjectInfo = require(ReplicatedStorage.EquestrianShared.ProjectInfo)
local InterfaceApp = require(script.Parent.interface.InterfaceApp)
local Remote = require(script.Parent.interface.RemoteAdapter)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui
local adapter, subscribe, close = Remote.new()
local stop = InterfaceApp.create(playerGui, adapter, subscribe)
script.Destroying:Connect(function()
	stop()
	close()
end)
print(string.format("[%s] Cliente iniciado.", ProjectInfo.Name))
