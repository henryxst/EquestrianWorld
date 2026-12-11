--!strict

type Dependencies = {
	read hasEquipped: (number, string) -> boolean,
	read trainingActive: (number, string) -> boolean,
	read underTreatment: (number, string) -> boolean,
	read assertBreeding: (number, string) -> (),
	read prepareRegistry: (number, number, string, string) -> (() -> ()),
	read prepareBreeding: (number, number, string) -> (() -> ()),
}

local function new(deps: Dependencies)
	local function validate(from: number, horseId: string)
		assert(not deps.hasEquipped(from, horseId), "retire os equipamentos do cavalo")
		assert(not deps.trainingActive(from, horseId), "cavalo em sessão de treinamento")
		assert(not deps.underTreatment(from, horseId), "cavalo em tratamento")
		deps.assertBreeding(from, horseId)
	end
	local function prepare(from: number, to: number, horseId: string, tradeId: string): () -> ()
		validate(from, horseId)
		local portable = deps.prepareBreeding(from, to, horseId)
		local ownership = deps.prepareRegistry(from, to, horseId, tradeId)
		return function()
			ownership()
			portable()
		end
	end
	return table.freeze({ validate = validate, prepare = prepare })
end

return table.freeze({ new = new })
