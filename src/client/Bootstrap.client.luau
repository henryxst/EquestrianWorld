--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProjectInfo = require(ReplicatedStorage:WaitForChild("EquestrianShared"):WaitForChild("ProjectInfo") :: ModuleScript)

print(string.format("[%s] Cliente iniciado.", ProjectInfo.Name))
