--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProjectInfo = require(ReplicatedStorage.EquestrianShared.ProjectInfo)
local Lifecycle = require(script.Parent.runtime.PlayerLifecycle)

Lifecycle.start()
print(string.format("[%s] Servidor iniciado.", ProjectInfo.Name))
