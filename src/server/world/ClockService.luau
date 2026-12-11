--!strict

local WorldTime = require(game:GetService("ReplicatedStorage").EquestrianShared.world.WorldTime)

local function start(parent: Instance, seed: number, global: boolean?, region: string?)
	local at = workspace:GetServerTimeNow()
	local configured = game:GetAttribute("EquestrianCycleSeconds")
	local cycle = if not global and type(configured)=="number" and configured>=120 and configured<=86400 then configured else WorldTime.cycle
	parent:SetAttribute("ClockAnchor",if global then 0 else at-cycle/4)
	parent:SetAttribute("CycleSeconds",cycle)
	local index, due, previous = 0, at, nil :: string?
	local function sharedWeather(now: number): (string,number)
		local slot=math.floor(now/360)
		local state=WorldTime.climate(seed,slot,region or "campos",nil)
		return state,(slot+1)*360
	end
	local function update(now: number)
		if now < due then return end
		local nextState: string
		if global then nextState,due=sharedWeather(now)
		else
			local state,duration=WorldTime.climate(seed,index,region or "campos",previous)
			index+=1
			previous,due=state,now+duration
			nextState=state
		end
		parent:SetAttribute("Weather",nextState)
		parent:SetAttribute("WeatherUntil",due)
	end
	update(at)
	return update
end
return table.freeze({ start = start })
