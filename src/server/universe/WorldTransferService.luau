--!strict

local TeleportService=game:GetService("TeleportService")
local Players=game:GetService("Players")
local Shared=game:GetService("ReplicatedStorage").EquestrianShared
local Catalog=require(Shared.universe.WorldCatalog)
local Travel=require(Shared.universe.TravelState)

local function configuration(current: Catalog.Map): {[string]:number}
	local ids: {[string]:unknown}={}
	for _, map in ipairs(Catalog.maps) do ids[map.id]=game:GetAttribute("EquestrianPlace_"..map.id) end
	local parsed=Catalog.configure(ids)
	assert(parsed[current.id]==game.PlaceId,"configure o PlaceId do mapa atual")
	return parsed
end

local function arrival(player: Player,places:{[string]:number},pending:Travel.Ticket?):string?
	if not pending then return nil end
	local metadata=player:GetJoinData()
	local payload=metadata.TeleportData
	-- Join data is a lookup hint only; the authoritative ticket is in the fenced aggregate.
	if type(payload)=="table" and (payload :: {[string]:unknown}).equestrianTravel==pending.id
		and metadata.SourcePlaceId==places[pending.origin] and metadata.SourceGameId==game.GameId then
		return pending.id
	end
	return nil
end

local function dispatch(player:Player,ticket:Travel.Ticket,placeId:number):boolean
	local options=Instance.new("TeleportOptions")
	options.ReservedServerId=ticket.id
	options:SetTeleportData({equestrianTravel=ticket.id})
	local ok=pcall(function() TeleportService:TeleportAsync(placeId,{player},options) end)
	return ok and player.Parent==Players
end

return table.freeze({configuration=configuration,arrival=arrival,dispatch=dispatch})
