--!strict

local Fixture = require("../tests/CompetitionFixture")
local Schema = require("../src/server/persistence/WorldSchema")

local function median(work: () -> (), rounds: number): number
	work()
	local times = {}
	for index = 1, rounds do
		local start = os.clock()
		work()
		times[index] = (os.clock() - start) * 1000
	end
	table.sort(times)
	return times[math.ceil(rounds / 2)]
end

local function measure(players: number, horsesPerNewOwner: number, itemQuantity: number, events: number)
	local t = Fixture.new()
	local f, property = t.f, t.world.property
	local owners = { f.seller, f.buyer, f.other }
	local profile = assert(f.registry.get(f.seller, f.mare)).profile
	for index = 4, players do
		local owner = 10_000 + index
		table.insert(owners, owner)
		f.economy.createWallet(owner)
		f.inventory.create(owner, 20)
		t.world.grant(owner)
		f.inventory.add(owner, "feno", itemQuantity)
		for _ = 1, horsesPerNewOwner do
			local horse = f.registry.create(owner, profile)
			f.breeding.enroll(owner, horse.id)
			f.care.create(owner, horse.id)
		end
	end
	for index = 1, events do t.api.create(t.admin, t.draft("bench_" .. index)) end
	local function capture()
		local profiles = {}
		local perOwner = {}
		local care = {}
		for _, owner in ipairs(owners) do
			local key = Schema.key(owner)
			profiles[key] = Schema.profile(owner, f.clock.at)
			perOwner[key] = {
				inventory = f.inventory.snapshot(owner), property = property.snapshot(owner, owner),
				breeding = f.breeding.snapshot(owner),
			}
			for _, horse in ipairs(f.registry.list(owner)) do
				care[horse.id] = f.care.snapshot(owner, horse.id)
			end
		end
		return {
			profiles = profiles, registry = f.registry.snapshot(), players = perOwner, care = care,
			economy = f.economy.snapshot(), competitions = t.api.snapshot(),
		}
	end
	local selected = capture()
	local sizes = Schema.serializable(selected)
	local captureMs = median(function() capture() end, 9)
	local validateMs = median(function() Schema.serializable(selected) end, 9)
	local readMs = median(function()
		for _, owner in ipairs(owners) do property.dashboard(owner, owner) end
		t.api.browse(nil, nil)
	end, 9)
	print(string.format("| %d | %d | %d | %d | %d | %.3f | %.3f | %.3f |", players,
		#selected.registry.horses, (players - 3) * itemQuantity, events, sizes, captureMs, validateMs, readMs))
end

print("Luau CLI · mediana de 9 iterações após aquecimento · amostra de snapshots e leituras")
print("| Perfis | Cavalos | Unidades de feno adicionadas | Eventos | Bytes estimados da amostra | Snapshot ms | Validação ms | Painéis e agenda ms |")
print("| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |")
measure(3, 0, 0, 3)
measure(12, 2, 10, 12)
measure(30, 3, 20, 30)
