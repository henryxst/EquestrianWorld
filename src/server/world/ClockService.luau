--!strict

local WorldTime = require(game:GetService("ReplicatedStorage").EquestrianShared.world.WorldTime)

local function start(parent: Instance, seed: number)
	local at = workspace:GetServerTimeNow()
	parent:SetAttribute("ClockAnchor", at-900)
	local configured = game:GetAttribute("EquestrianCycleSeconds")
	local cycle = if type(configured)=="number" and configured>=120 and configured<=86400 then configured else WorldTime.cycle
	parent:SetAttribute("CycleSeconds",cycle)
	local index, due, previous = 0, at, nil :: string?
	return function(now: number)
		if now < due then return end
		local nextState, duration = WorldTime.climate(seed,index,"campos",previous)
		index += 1
		previous, due = nextState, now+duration
		parent:SetAttribute("Weather",nextState)
		parent:SetAttribute("WeatherUntil",due)
	end
end
return table.freeze({ start = start })
