--!strict

local WorldTime = require(game:GetService("ReplicatedStorage").EquestrianShared.world.WorldTime)

local function start(parent: Instance, seed: number)
	local at = workspace:GetServerTimeNow()
	local configured = game:GetAttribute("EquestrianCycleSeconds")
	local cycle = if type(configured)=="number" and configured>=120 and configured<=86400 then configured else WorldTime.cycle
	parent:SetAttribute("ClockAnchor",at-cycle/4)
	parent:SetAttribute("CycleSeconds",cycle)
	local index, due, previous = 0, at, nil :: string?
	local function update(now: number)
		if now < due then return end
		local nextState, duration = WorldTime.climate(seed,index,"campos",previous)
		index += 1
		previous, due = nextState, now+duration
		parent:SetAttribute("Weather",nextState)
		parent:SetAttribute("WeatherUntil",due)
	end
	update(at)
	return update
end
return table.freeze({ start = start })
