--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProjectInfo = require(ReplicatedStorage.EquestrianShared.ProjectInfo)
local InterfaceApp = require(script.Parent.interface.InterfaceApp)
local Demo = require(script.Parent.interface.Demo)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui
local stop = InterfaceApp.create(playerGui, Demo.new(player.DisplayName))
script.Destroying:Connect(stop)
print(string.format("[%s] Cliente iniciado.", ProjectInfo.Name))
