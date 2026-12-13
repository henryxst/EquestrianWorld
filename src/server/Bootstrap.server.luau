--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
ReplicatedStorage:SetAttribute("EquestrianBootState", "starting")

local ok, failure = xpcall(function()
	local Lifecycle = require(script.Parent.runtime.PlayerLifecycle)
	Lifecycle.start()
	return ""
end, function(problem)
	return debug.traceback(tostring(problem), 2)
end)

if not ok then
	ReplicatedStorage:SetAttribute("EquestrianBootState", "failed")
	error("[Equestrian] Falha na inicialização do servidor:\n" .. tostring(failure), 0)
end

ReplicatedStorage:SetAttribute("EquestrianBootState", "ready")
print("[Equestrian] Inicialização do servidor concluída.")
