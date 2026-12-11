--!strict

local Shared = game:GetService("ReplicatedStorage").EquestrianShared
local Presentation = require(Shared.visual.Presentation)
local Registry = require(script.Parent.Parent.horses.HorseRegistryService)
local Inventory = require(script.Parent.Parent.inventory.InventoryService)
local Breeding = require(script.Parent.Parent.breeding.BreedingService)
local Care = require(script.Parent.Parent.care.HorseCareService)
local Training = require(script.Parent.Parent.training.TrainingService)
local Property = require(script.Parent.Parent.properties.PropertyService)
local Mount = require(script.Parent.MountState)

local function new(inCompetition: (number, string) -> boolean)
	local function horseFor(owner: number, id: string): Presentation.Projection?
		local horse = Registry.get(owner, id)
		if not horse then return nil end
		local growth = Breeding.growth(owner, id)
		local kind: Presentation.Kind = "domesticated"
		if inCompetition(owner, id) then kind = "competition"
		elseif Training.isActive(owner, id) then kind = "training"
		elseif Property.findId(owner) then
			local p = Property.dashboard(owner, owner)
			local assigned = p.allocations[id]
			if assigned then
				for _, f in ipairs(p.facilities) do
					if f.id == assigned then
						if f.code == "baia" then kind = "stable"
						elseif f.code == "pastagem" or f.code == "piquete" then kind = "pasture" end
						break
					end
				end
			end
		end
		local profile = horse.profile
		local stage = growth.stage
		assert(stage == "newborn" or stage == "foal" or stage == "young" or stage == "adult" or stage == "senior",
			"fase de crescimento não reconhecida")
		local equipment: Presentation.Loadout = {}
		if Inventory.hasInventory(owner) then
			for key, item in pairs(Inventory.getHorseEquipment(owner, id)) do
				if item then equipment[key] = { id = item.id, itemId = item.itemId } end
			end
		end
		-- Phenotype and markings already belong to HorseRegistry; no genotype is sent to presentation.
		local row = Presentation.project({
			horseId = horse.id, breed = profile.breedId, sex = profile.sex, stage = stage,
			coat = profile.coatId, markings = profile.markings, health = horse.state.health, trust = horse.state.trust,
			kind = kind, equipment = equipment,
		})
		return row
	end

	local mounts = Mount.new({
		now = os.clock,
		inspect = function(owner: number, id: string): Mount.Admission
			local horse = Registry.get(owner, id)
			local exists = horse ~= nil
			local ready = horse and Care.getBodyCondition(owner, id) ~= nil
			local state = if ready then Care.get(owner, id) else nil
			local growth = if horse then Breeding.growth(owner, id) else nil
			local loadout = if horse and Inventory.hasInventory(owner) then Inventory.getHorseEquipment(owner, id) else nil
			return {
				exists = Registry.find(id) ~= nil, allowed = exists, mature = growth ~= nil and growth.canRide,
				canWork = state ~= nil and state.canWork,
				hasSaddle = loadout ~= nil and loadout.saddle ~= nil, health = if state then state.vitals.health else 0,
				energy = if state then state.vitals.energy else 0, trust = if state then state.vitals.trust else 0,
				-- Enable only in a later engine-tested adapter with actual rig readiness and spatial observations.
				alive = false, visualReady = false, distance = nil,
			}
		end,
		attached = function() return false end, safeExit = function() return false end,
		detached = function() return false end, cleanup = function() return true end,
	})
	return table.freeze({ horseFor = horseFor, mounts = mounts })
end

return table.freeze({ new = new })
