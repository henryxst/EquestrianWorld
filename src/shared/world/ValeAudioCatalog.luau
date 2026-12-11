--!strict

export type Cue = {read soundId: string,read attribution: string,read license: string,read volume: number}
local categories=table.freeze({"vento","chuva","agua","passaros","rural","passos","portas"})
local sources: {[string]: Cue} = {}
table.freeze(sources)
local function get(category: string): Cue?
	if table.find(categories,category)==nil then return nil end
	return sources[category]
end

return table.freeze({enabled=false,categories=categories,get=get})
