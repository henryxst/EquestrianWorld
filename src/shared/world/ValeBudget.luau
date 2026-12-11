--!strict

type Tier = {read size: number,read chunks: number,read enabled: boolean}
local tiers: {Tier} = {
	table.freeze({size=384, chunks=144, enabled=true}),
	table.freeze({size=1024, chunks=1024, enabled=false}),
	table.freeze({size=2048, chunks=4096, enabled=false}),
	table.freeze({size=4096, chunks=16384, enabled=false}),
}
table.freeze(tiers)

local function bounded(value: unknown, minimum: number, maximum: number, default: number): number
	if type(value)=="number" and value>=minimum and value<=maximum and value%1==0 then return value end
	return default
end

local function configure(plants: unknown, horses: unknown, generationMs: unknown)
	return table.freeze({
		plants=bounded(plants,48,240,210), plantParts=780, plantColliders=46, plantShadows=85,
		npcs=3, horses=bounded(horses,3,12,12), wild=2, decorationPerLot=24, lots=6,
		ruralParts=480, generationMs=bounded(generationMs,1000,15000,4500),
	})
end

local function tier(size: number): Tier?
	for _, entry in ipairs(tiers) do
		if entry.size==size then return entry end
	end
	return nil
end

return table.freeze({configure=configure, tier=tier, tiers=tiers, currentSize=384})
