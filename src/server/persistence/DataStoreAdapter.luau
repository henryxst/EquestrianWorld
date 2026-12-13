--!strict

assert(game:GetService("RunService"):IsServer(), "adaptador DataStore exclusivo do servidor")
local DataStoreService = game:GetService("DataStoreService")

local function new(storeName: string, scope: string)
	assert(string.match(storeName, "^Equestrian_Test_[%w_]+$"), "DataStore de teste obrigatório")
	local store = DataStoreService:GetDataStore(storeName, scope)
	return table.freeze({
		update = function(key: string, transform: (unknown) -> unknown): unknown
			local value = store:UpdateAsync(key, function(old)
				return transform(old)
			end)
			return value
		end,
		budget = function(): boolean
			return DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.UpdateAsync) > 0
		end,
	})
end

return table.freeze({ new = new })
