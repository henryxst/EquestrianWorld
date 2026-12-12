--!strict

local function resolve(studioMemory: boolean, place: string?, pilotShow: boolean?, pilotMarket: boolean?)
	return table.freeze({
		localShow = studioMemory and place == "WORLD_COMPETITION" and pilotShow == true,
		localHorseMarket = studioMemory and place == "WORLD_MARKET" and pilotMarket == true,
		spatialCapture = false,
		bilateralCommerce = false,
		directTrades = false,
		auctions = false,
		competitionPayouts = false,
		playerServices = false,
		biomechanicalJudging = false,
		commercialBreeding = false,
	})
end

return table.freeze({ resolve = resolve })
