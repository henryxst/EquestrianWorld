--!strict

type Projections = { read reputation: (string) -> number, read valueBonus: (string) -> number }
local projections: Projections? = nil

return table.freeze({
	bind = function(index: Projections)
		assert(not projections, "competições já conectadas ao servidor")
		projections = index
	end,
	reputation = function(property: string): number
		return if projections then projections.reputation(property) else 0
	end,
	valueBonus = function(horse: string): number
		return if projections then projections.valueBonus(horse) else 0
	end,
})
