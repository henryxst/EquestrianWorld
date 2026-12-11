--!strict

export type Phase = "mounting" | "mounted" | "dismounting" | "recovery"
export type Reason = "disconnected" | "death" | "respawn" | "horse_removed" | "timeout" | "ineligible" | "shutdown"
export type Admission = {
	read exists: boolean, read allowed: boolean, read mature: boolean, read canWork: boolean,
	read hasSaddle: boolean, read alive: boolean, read visualReady: boolean,
	read health: number, read energy: number, read trust: number, read distance: number?,
}
export type Policy = {
	read maxDistance: number, read minHealth: number, read minEnergy: number, read minTrust: number,
	read timeout: number, read requiresSaddle: boolean,
}
export type Dependencies = {
	read now: () -> number, read inspect: (number, string) -> Admission,
	read attached: (number, string, number) -> boolean,
	read safeExit: (number, string, number) -> boolean,
	read detached: (number, string, number) -> boolean,
	read cleanup: (number, string, number, boolean) -> boolean,
}
export type Session = {
	read rider: number, read horse: string, read token: number, read phase: Phase,
	read since: number, read deadline: number?, read reason: Reason?,
}

local MAX = 9_007_199_254_740_991
local DEFAULT: Policy = { maxDistance = 8, minHealth = 55, minEnergy = 20, minTrust = 30,
	timeout = 8, requiresSaddle = true }

local function finite(n: unknown, lo: number, hi: number): boolean
	return type(n) == "number" and n >= lo and n <= hi
end

local function riderId(raw: unknown): number
	assert(type(raw) == "number" and finite(raw, 1, MAX) and raw % 1 == 0, "cavaleiro inválido")
	return raw
end

local function horseId(id: unknown): string
	assert(type(id) == "string" and #id <= 80 and string.match(id, "^[%w][%w_%-]*$"), "cavalo inválido")
	return id
end

local function new(ports: Dependencies, policy: Policy?)
	local config = table.freeze(table.clone(policy or DEFAULT))
	assert(finite(config.maxDistance, 1, 20) and finite(config.minHealth, 0, 100) and finite(config.minEnergy, 0, 100)
		and finite(config.minTrust, 0, 100) and finite(config.timeout, 1, 30)
		and type(config.requiresSaddle) == "boolean", "política de montaria inválida")

	local riders: { [number]: Session? } = {}
	local horses: { [string]: Session? } = {}
	local serial, observed = 0, 0
	local busy = false

	local function time(): number
		local stamp = ports.now()
		assert(finite(stamp, observed, MAX - 60), "relógio de montaria inválido")
		observed = stamp
		return stamp
	end

	local function transaction<T...>(callback: (number) -> T...): T...
		assert(not busy, "transição de montaria em curso")
		busy = true
		local function complete(ok: boolean, ...: T...): T...
			busy = false
			if not ok then error("falha na transição de montaria", 0) end
			return ...
		end
		return complete(pcall(function() return callback(time()) end))
	end

	local function set(entry: Session): Session
		table.freeze(entry)
		riders[entry.rider], horses[entry.horse] = entry, entry
		return entry
	end

	local function update(entry: Session, phase: Phase, stamp: number, reason: Reason?): Session
		local deadline = if phase == "mounting" or phase == "dismounting" then stamp + config.timeout else nil
		return set({ rider = entry.rider, horse = entry.horse, token = entry.token, phase = phase, since = stamp,
			deadline = deadline, reason = reason })
	end

	local function clean(entry: Session, stamp: number, reason: Reason?, emergency: boolean): boolean
		local ok, cleared = pcall(ports.cleanup, entry.rider, entry.horse, entry.token, emergency)
		if not ok or cleared ~= true then
			update(entry, "recovery", stamp, reason)
			return false
		end
		riders[entry.rider], horses[entry.horse] = nil, nil
		return true
	end

	local function admitted(rider: number, horse: string): string?
		local a = ports.inspect(rider, horse)
		if a.exists ~= true then return "horse_missing" end
		if a.allowed ~= true then return "permission" end
		if a.visualReady ~= true then return "asset_unavailable" end
		if a.alive ~= true then return "rider_unavailable" end
		if a.mature ~= true then return "maturity" end
		if a.canWork ~= true or not finite(a.health, config.minHealth, 100) or not finite(a.energy, config.minEnergy, 100) then
			return "condition"
		end
		if not finite(a.trust, config.minTrust, 100) then return "trust" end
		if config.requiresSaddle and a.hasSaddle ~= true then return "equipment" end
		if not finite(a.distance, 0, config.maxDistance) then return "proximity" end
		return nil
	end

	local function requestMount(owner: number, id: string): (Session?, string?)
		return transaction(function(stamp): (Session?, string?)
			riderId(owner)
			horseId(id)
			if riders[owner] then return nil, "rider_busy" end
			if horses[id] then return nil, "horse_busy" end
			local reason = admitted(owner, id)
			if reason then return nil, reason end
			assert(serial < MAX, "sequência de montaria saturada")
			serial += 1
			return set({ rider = owner, horse = id, token = serial, phase = "mounting", since = stamp,
				deadline = stamp + config.timeout }), nil
		end)
	end

	local function confirmMount(owner: number, token: number): boolean
		return transaction(function(stamp)
			local entry = riders[riderId(owner)]
			if not entry or entry.token ~= token or entry.phase ~= "mounting" then return false end
			if stamp >= assert(entry.deadline) then clean(entry, stamp, "timeout", true); return false end
			if admitted(owner, entry.horse) then clean(entry, stamp, "ineligible", true); return false end
			if ports.attached(owner, entry.horse, token) ~= true then return false end
			update(entry, "mounted", stamp, nil)
			return true
		end)
	end

	local function requestDismount(owner: number, token: number): (boolean, string?)
		return transaction(function(stamp): (boolean, string?)
			local entry = riders[riderId(owner)]
			if not entry or entry.token ~= token or entry.phase ~= "mounted" then return false, "state" end
			if ports.safeExit(owner, entry.horse, token) ~= true then return false, "exit" end
			update(entry, "dismounting", stamp, nil)
			return true, nil
		end)
	end

	local function confirmDismount(owner: number, token: number): boolean
		return transaction(function(stamp)
			local entry = riders[riderId(owner)]
			if not entry or entry.token ~= token or entry.phase ~= "dismounting" then return false end
			if stamp >= assert(entry.deadline) then return clean(entry, stamp, "timeout", true) end
			if ports.safeExit(owner, entry.horse, token) ~= true or ports.detached(owner, entry.horse, token) ~= true then return false end
			return clean(entry, stamp, nil, false)
		end)
	end

	local function invalidateRider(owner: number, reason: Reason): boolean
		return transaction(function(stamp)
			local entry = riders[riderId(owner)]
			return not entry or clean(entry, stamp, reason, true)
		end)
	end

	local function invalidateHorse(id: string, reason: Reason): boolean
		return transaction(function(stamp)
			local entry = horses[horseId(id)]
			return not entry or clean(entry, stamp, reason, true)
		end)
	end

	local function tick(): number
		return transaction(function(stamp)
			local recovering: { Session } = {}
			for _, entry in pairs(riders) do
				if entry then
					if entry.phase == "recovery" or (entry.deadline and stamp >= entry.deadline) then
						table.insert(recovering, entry)
					elseif entry.phase == "mounted" then
						local decision = ports.inspect(entry.rider, entry.horse)
						if not decision.exists or not decision.allowed or not decision.alive or not decision.visualReady
							or not decision.mature or not decision.canWork or (config.requiresSaddle and not decision.hasSaddle)
							or not finite(decision.health, config.minHealth, 100) or not finite(decision.energy, config.minEnergy, 100) then
							table.insert(recovering, entry)
						end
					end
				end
			end
			for _, entry in ipairs(recovering) do
				clean(entry, stamp, entry.reason or (if entry.phase == "mounted" then "ineligible" else "timeout"), true)
			end
			return #recovering
		end)
	end

	return table.freeze({
		requestMount = requestMount, confirmMount = confirmMount, requestDismount = requestDismount,
		confirmDismount = confirmDismount, invalidateRider = invalidateRider, invalidateHorse = invalidateHorse,
		tick = tick, rider = function(owner: number): Session? return riders[riderId(owner)] end,
		occupant = function(id: string): Session? return horses[horseId(id)] end,
	})
end

return table.freeze({ new = new })
