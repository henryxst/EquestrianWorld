--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProjectInfo = require(ReplicatedStorage.EquestrianShared.ProjectInfo)

print(string.format("[%s] Servidor iniciado.", ProjectInfo.Name))
