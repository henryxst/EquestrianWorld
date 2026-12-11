--!strict

local Shared = game:GetService("ReplicatedStorage").EquestrianShared
local Model = require(Shared.interface.InterfaceModel)
local Controller = require(Shared.interface.InterfaceController)

local Dataset = require(Shared.interface.DemoData)

local function new(name: string): Controller.Adapter
	local revision = 0
	return {
		mode = "demo",
		read = function(request: Model.Query, delivered: (unknown, string?) -> ())
			revision += 1
			local projected = revision
			local cancelled = false
			task.defer(function()
				if not cancelled then
					local ok, value = pcall(function()
						return Model.project(Dataset.sample(request, name), request, "demo", projected)
					end)
					if ok then delivered(value, nil) else delivered(nil, "invalid_data") end
				end
			end)
			return function() cancelled = true end
		end,
	}
end

return table.freeze({ new = new })
