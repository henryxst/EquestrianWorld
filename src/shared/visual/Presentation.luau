--!strict

local Asset = require("./AssetContract")
local Rig = require("./RigContract")
local BreedCatalog = require("../catalog/BreedCatalog")

export type Stage = "newborn" | "foal" | "young" | "adult" | "senior"
export type Loadout = { [string]: { read id: string, read itemId: string }? }
export type Kind = "wild" | "domesticated" | "pasture" | "stable" | "training" | "competition"
export type Logical = {
	read horseId: string, read breed: string, read sex: string, read stage: Stage, read coat: string,
	read markings: { string }, read health: number, read trust: number, read kind: Kind, read equipment: Loadout,
	read fear: number?, read behavior: string?, read asset: Asset.Manifest?,
}

local COATS: { [string]: { base: string, mane: string, tail: string, hoof: string } } = {
	alazao = { base = "chestnut", mane = "chestnut_family", tail = "chestnut_family", hoof = "hoof_variant_pending" },
	preto = { base = "black", mane = "black_family", tail = "black_family", hoof = "hoof_variant_pending" },
	castanho = { base = "bay", mane = "black_family", tail = "black_family", hoof = "hoof_variant_pending" },
}
local PHASES: { [Stage]: string } = {
	newborn = "neonatal", foal = "foal_proportions", young = "juvenile_proportions",
	adult = "adult_proportions", senior = "senior_proportions",
}
table.freeze(PHASES)
local SLOTS: { [string]: { string } } = {
	saddle = { "saddle", "stirrup_L", "stirrup_R" }, saddle_pad = { "saddle_pad" },
	bridle = { "bridle", "rein_L", "rein_R" }, halter = { "halter" }, accessory = { "accessory" },
	protection = { "protection_front_L", "protection_front_R", "protection_hind_L", "protection_hind_R" },
}
for _, keys in pairs(SLOTS) do
	for _, key in ipairs(keys) do assert(Rig.attachments[key], "slot fora do rig") end
	table.freeze(keys)
end

local CUES: { [Kind]: { string } } = {
	wild = { "Idle", "FearReaction" }, domesticated = { "Idle" }, pasture = { "Idle", "Graze" },
	stable = { "Idle", "Drink" }, training = { "Idle", "Walk" }, competition = { "Idle" },
}
for _, set in pairs(CUES) do table.freeze(set) end

local function project(input: Logical)
	assert(type(input.horseId) == "string" and #input.horseId > 0, "identidade visual ausente")
	local stage: Stage = input.stage
	local shape = assert(PHASES[stage], "fase de crescimento desconhecida")
	local cues = assert(CUES[input.kind], "contexto equino inválido")
	assert(input.health >= 0 and input.health <= 100 and input.trust >= 0 and input.trust <= 100, "vital inválido")
	if input.fear then assert(input.fear >= 0 and input.fear <= 100, "medo inválido") end
	local base = if BreedCatalog.allowsBreedingCoat(input.breed, input.coat) then COATS[input.coat] else nil
	local manifest = input.asset
	local verified = false
	if manifest and manifest.kind == "horse" and manifest.breed == input.breed
		and manifest.sex == input.sex and manifest.ageBand == stage and manifest.status == "approved" then
		local ok, accepted = pcall(Asset.validate, manifest, nil)
		verified = ok and accepted == true
	end
	type VisualItem = { slot: string, instanceId: string, itemId: string, attachment: string, supportPoints: { string } }
	local seen: { [string]: boolean } = {}
	local equipment: { VisualItem } = {}
	-- A seat accessory is rendered as a single instance, even when it offers multiple support points.
	for _, slot in ipairs({ "saddle_pad", "saddle", "bridle", "halter", "protection", "accessory" }) do
		local item = input.equipment[slot]
		if item and not seen[item.id] and input.kind ~= "wild" then
			local points = SLOTS[slot]
			seen[item.id] = true
			table.insert(equipment, { slot = slot, instanceId = item.id, itemId = item.itemId,
				attachment = points[1], supportPoints = points })
		end
	end
	return {
		horseId = input.horseId, shape = shape, rigVersion = Rig.version,
		assetId = if verified and manifest then manifest.id else nil,
		modelStatus = if verified then "ready" else "unavailable",
		appearance = if base then { coat = input.coat, base = base.base, mane = base.mane, tail = base.tail,
			hoof = base.hoof, markings = table.clone(input.markings) } else nil,
		equipment = equipment, context = input.kind, suggestedClips = cues,
		health = input.health, trust = input.trust, fear = input.fear, behavior = input.behavior,
	}
end

export type Projection = typeof(project(nil :: never))

return table.freeze({ project = project })
