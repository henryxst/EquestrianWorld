--!strict

local Schema = require("./WorldSchema")
type Profiles = Schema.Profiles
type Record = Schema.Record
export type Phase = "not_loaded" | "loading" | "ready" | "saving" | "locked" | "failed" | "closing" | "closed"
export type Storage = { read update: (string, (unknown) -> unknown) -> unknown, read budget: () -> boolean }
export type Driver = {
	read restore: (unknown?, Profiles) -> (),
	read snapshot: (Profiles) -> unknown,
	read grant: (number) -> (),
	read recover: (number) -> (),
}
export type Config = {
	read key: string, read session: string, read server: string, read leaseSeconds: number, read autosaveSeconds: number,
	read attempts: number, read claim: ((unknown?,number)->boolean)?, read now: () -> number, read jitter: () -> number, read sleep: (number) -> (),
	read log: (string, string) -> (),
	read diagnose: ((string, unknown) -> ())?,
}
type Outcome = { ok: boolean, code: string, revision: number?, pending: boolean? }

local function new(storage: Storage, driver: Driver, config: Config)
	Schema.id(config.key)
	Schema.id(config.session)
	Schema.id(config.server)
	Schema.integer(config.leaseSeconds, 12, 360)
	Schema.integer(config.autosaveSeconds, 2, math.floor(config.leaseSeconds / 2))
	Schema.integer(config.attempts, 1, 6)

	local phase: Phase = "not_loaded"
	local players: { [number]: Phase } = {}
	local profiles: Profiles = {}
	local fence, revision, expiresAt, lastClock, due = 0, 0, 0, 0, 0
	local dirty, stopping, running, initialized = false, false, false, false
	local serial = 0
	local staged: { id: string, payload: unknown?, revision: number, close: boolean }? = nil

	local function now(): number
		local time = Schema.integer(config.now(), 0)
		assert(time >= lastClock, "relógio de persistência regressivo")
		lastClock = time
		return time
	end

	local function retry(transform: (Record, number) -> Record?): (Record?, string, boolean?)
		local reason = "storage"
		for attempt = 1, config.attempts do
			if storage.budget() then
				local invalid, migration = false, false
				local ok, value = pcall(storage.update, config.key, function(raw): unknown
					local parsed, record = pcall(Schema.load, raw)
					if not parsed then
						invalid = true
						return nil
					end
					migration = type(raw) == "table" and (raw :: { schemaVersion: unknown }).schemaVersion == 0
					return transform(record, now())
				end)
				if invalid then return nil, "corrupt", nil end
				if ok then
					if value == nil then return nil, "conflict", nil end
					local parsed, record = pcall(Schema.load, value)
					if parsed then return record, "ok", migration end
					return nil, "corrupt", nil
				end
				reason = "storage"
			else
				reason = "budget"
			end
			config.log("storage_retry", reason)
			if attempt < config.attempts then
				config.sleep(math.min(2 ^ (attempt - 1) / 4, 2) + math.clamp(config.jitter(), 0, 1) / 8)
			end
		end
		return nil, reason, nil
	end

	local function hasLease(): boolean
		return (phase == "ready" or phase == "saving") and now() < expiresAt
	end

	local function start(): boolean
		if initialized or stopping or (phase ~= "not_loaded" and phase ~= "locked") then return false end
		phase = "loading"
		local loaded, failure, migrated = retry(function(record, at)
			local lease = record.lease
			if lease and lease.expiresAt > at then
				if lease.session ~= config.session or lease.server ~= config.server then return nil end
			else
				if config.claim and not config.claim(record.systems,at) then return nil end
				record.fence += 1
			end
			record.lease = { session = config.session, server = config.server, expiresAt = at + config.leaseSeconds }
			return record
		end)
		if not loaded then
			phase = if failure == "conflict" then "locked" else "failed"
			config.log("load_rejected", failure)
			return false
		end
		local lease = loaded.lease
		if not lease or lease.session ~= config.session or now() >= lease.expiresAt then
			phase = "locked"
			return false
		end
		fence, revision, expiresAt = loaded.fence, loaded.revision, lease.expiresAt
		local restored, detail = pcall(driver.restore, loaded.systems, loaded.profiles)
		if not restored then
			phase = "failed"
			if config.diagnose then config.diagnose("restore", detail) end
			config.log("restore_rejected", "validation")
			return false
		end
		profiles, initialized = loaded.profiles, true
		due, phase = now() + config.autosaveSeconds, "ready"
		if migrated then config.log("migration", "v0_to_v1") end
		config.log("loaded", "ok")
		return true
	end

	local function save(close: boolean?): boolean
		if running then return false end
		if (phase ~= "ready" and phase ~= "closing") or now() >= expiresAt then
			if phase == "ready" or phase == "closing" then phase = "locked" end
			return false
		end
		phase = "saving"
		if not staged then
			serial += 1
			local payload: unknown? = nil
			if dirty then
				local ok, result = pcall(function()
					local capture = { profiles = profiles, systems = driver.snapshot(profiles) }
					Schema.serializable(capture)
					return capture
				end)
				if not ok then
					phase = "failed"
					config.log("snapshot_rejected", "validation")
					return false
				end
				payload = result
			end
			staged = { id = tostring(fence) .. "_" .. tostring(serial), payload = payload, revision = revision, close = close == true }
		end
		local job = assert(staged)
		local saved, failure = retry(function(record, at)
			if record.fence ~= fence then return nil end
			if record.lastWrite == job.id then return record end
			local held = record.lease
			if not held or held.session ~= config.session or held.server ~= config.server or held.expiresAt <= at
				or record.revision ~= job.revision then return nil end
			if job.payload then
				local world = job.payload :: { profiles: Profiles, systems: unknown }
				record.profiles, record.systems = world.profiles, world.systems
				record.revision += 1
			end
			record.lastWrite = job.id
			record.lease = if job.close then nil else { session = config.session, server = config.server,
				expiresAt = at + config.leaseSeconds }
			Schema.serializable(record)
			return record
		end)
		if not saved then
			if failure == "conflict" or now() >= expiresAt then phase = "locked"
			elseif failure == "corrupt" then phase = "failed"
			else phase = if stopping then "closing" else "ready" end
			due = now() + math.min(3, config.autosaveSeconds)
			config.log("save_rejected", failure)
			return false
		end
		revision, dirty, staged = saved.revision, false, nil
		if job.close then
			phase = "closed"
			for owner in pairs(players) do players[owner] = "closed" end
		else
			expiresAt = assert(saved.lease).expiresAt
			phase = if stopping then "closing" else "ready"
			due = now() + config.autosaveSeconds
		end
		config.log("saved", "ok")
		return true
	end

	local function available(owner: number): boolean
		return phase == "ready" and not stopping and not running and staged == nil and hasLease() and players[owner] == "ready"
	end

	local function enter(owner: number): boolean
		local key = Schema.key(owner)
		if phase ~= "ready" or staged or stopping or running or not hasLease() then return false end
		if players[owner] == "ready" then return true end
		players[owner] = "loading"
		local stamp = now()
		local existing = profiles[key]
		running = true
		local ok, detail = pcall(function()
			if not existing then driver.grant(owner) end
			driver.recover(owner)
		end)
		running = false
		if not ok then
			players[owner], phase = "failed", "failed"
			if config.diagnose then config.diagnose("profile", detail) end
			config.log("profile_rejected", "driver")
			return false
		end
		local p = existing or Schema.profile(owner, stamp)
		p.lastAccess = math.max(p.lastAccess, stamp)
		profiles[key], dirty = p, true
		if players[owner] ~= "loading" then return false end
		players[owner] = "ready"
		return true
	end

	local function leave(owner: number): boolean
		local current = players[owner]
		if current ~= "ready" and current ~= "loading" then return false end
		players[owner] = "closed"
		-- Closing admission must not wait for a domain operation or a storage confirmation.
		return current == "ready" and not running and phase == "ready" and save(false)
	end

	local function run(owner: number, token: string, signature: string, expected: number, apply: () -> (boolean, string?)): Outcome
		if not available(owner) then return { ok = false, code = "unavailable" } end
		local p = assert(profiles[Schema.key(owner)])
		Schema.id(token)
		assert(#signature <= 280, "assinatura longa")
		local saved = p.processed[token]
		if saved then
			return if saved.signature == signature then { ok = true, code = "ok", revision = saved.revision, pending = dirty }
				else { ok = false, code = "id_conflict" }
		end
		if expected ~= p.revision + 1 then return { ok = false, code = "stale" } end
		local count = 0
		for _ in pairs(p.processed) do count += 1 end
		if count >= 512 then return { ok = false, code = "receipt_capacity" } end
		running = true
		local ok, accepted, reason = pcall(apply)
		running = false
		if not ok then
			phase = "failed"
			config.log("operation_quarantined", "driver")
			return { ok = false, code = "unavailable" }
		end
		if not accepted then return { ok = false, code = reason or "blocked" } end
		if now() >= expiresAt then
			phase = "locked"
			config.log("operation_quarantined", "expired")
			return { ok = false, code = "unavailable" }
		end
		p.revision += 1
		p.processed[token] = { signature = signature, revision = p.revision }
		dirty = true
		return { ok = true, code = "ok", revision = p.revision, pending = true }
	end

	local function system(apply: () -> boolean):boolean
		if phase~="ready" or stopping or running or staged or not hasLease() then return false end
		running=true
		local ok,changed=pcall(apply)
		running=false
		if not ok or not hasLease() then
			phase=if ok then "locked" else "failed"
			config.log("system_quarantined",if ok then "expired" else "driver")
			return false
		end
		if changed then dirty=true end
		return changed
	end

	local function tick(): boolean
		if phase == "ready" and now() >= due then return save(false) end
		return false
	end

	local function shutdown(): boolean
		if phase == "closed" then return true end
		stopping = true
		if phase == "saving" or running then return false end
		if phase ~= "ready" and phase ~= "closing" then return false end
		phase = "closing"
		if staged and not staged.close and not save(false) then return false end
		return save(true)
	end

	return table.freeze({
		start = start, enter = enter, leave = leave, available = available, run = run, system=system, tick = tick, shutdown = shutdown,
		save = function() return save(false) end,
		phase = function() return phase end, playerPhase = function(owner: number): Phase return players[owner] or "not_loaded" end,
		revision = function(owner: number): number?
			local row = profiles[Schema.key(owner)]
			return if row then row.revision + 1 else nil
		end,
	})
end

return table.freeze({ new = new })
