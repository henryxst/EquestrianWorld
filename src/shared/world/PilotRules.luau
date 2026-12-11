--!strict
export type Track = { meters: number, ticks: number }
local function slot(assigned: { [number]: number }, max: number): number?
	for i=1,max do if not assigned[i] then return i end end
	return nil
end
local function home(index: number): (number, number)
	if index <= 3 then return -128+(index-2)*10,60 end
	return -94+(index-4)%3*6,49+math.floor((index-4)/3)*8
end
local function sample(track: Track, distance: number, present: boolean)
	-- Consecutive observations must occur in the arena. Teleports and implausible steps don't count.
	if present and distance >= 0 and distance <= 16 then track.meters += distance; track.ticks += 1 end
end
local function completed(track: Track): boolean return track.meters >= 22 and track.ticks >= 5 end
local function speed(current: number, target: number, dt: number): number
	return current + math.clamp(target-current,-24*dt,13*dt)
end
local function fresh(timestamp: number, prior: number, sequence: number, lastSequence: number): boolean
	return sequence >= 1 and sequence <= 1e9 and sequence%1 == 0 and sequence>lastSequence and timestamp-prior>=0.065
end
return table.freeze({slot=slot,home=home,sample=sample,completed=completed,speed=speed,fresh=fresh})
