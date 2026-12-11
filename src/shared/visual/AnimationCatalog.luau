--!strict

local Rig = require("./RigContract")
local Footfall = require("./Footfall")
export type Status = "pending" | "fixture" | "review" | "approved"
export type Clip = {
	read id: string, read version: number, read rigVersion: string, read loop: boolean,
	read priority: "Idle" | "Movement" | "Action", read rootMotion: "in_place" | "visual_only",
	read status: Status, read duration: number?, read referenceSpeed: number?, read robloxId: string?,
	read contacts: Footfall.Cycle?, read markers: { { read time: number, read name: string } }?,
}
local names = { "Idle", "Walk", "Trot", "MarchaPicada", "MarchaBatida", "Canter", "Gallop", "Stop", "Backward",
	"TurnLeft", "TurnRight", "Jump", "Rear", "Graze", "Drink", "LieDown", "StandUp", "Mount", "Dismount", "FearReaction" }
local gait: { [string]: boolean } = { Walk = true, Trot = true, MarchaPicada = true, MarchaBatida = true,
	Canter = true, Gallop = true, Backward = true }
local loopingIdle: { [string]: boolean } = { Idle = true, Graze = true, Drink = true }
local clips: { [string]: Clip } = {}
for _, id in ipairs(names) do
	local move = gait[id] or id == "TurnLeft" or id == "TurnRight" or id == "Stop"
	local base: Clip = { id = id, version = 1, rigVersion = Rig.version, loop = gait[id] == true or loopingIdle[id] == true,
		priority = if move then "Movement" elseif loopingIdle[id] then "Idle" else "Action",
		rootMotion = "in_place", status = "pending" }
	clips[id] = table.freeze(base)
end

local markers: { [string]: boolean } = {
	transition = true, loop = true, mount_contact = true, rider_seated = true, rider_clear = true,
	seat_release = true, stop_contact = true, takeoff = true, landing = true,
}

local function validate(clip: Clip): string?
	local base = assert(clips[clip.id], "clipe não catalogado")
	assert(clip.rigVersion == Rig.version, "clipe de outro rig")
	assert(clip.version >= 1 and clip.version <= 1e6 and clip.version % 1 == 0, "versão de clipe inválida")
	assert(clip.priority == base.priority and clip.loop == base.loop and (clip.rootMotion == "in_place" or clip.rootMotion == "visual_only"),
		"política incompatível com o clipe")
	assert(clip.status == "pending" or clip.status == "fixture" or clip.status == "review" or clip.status == "approved",
		"estado de clipe inválido")
	if clip.duration then assert(clip.duration > 0 and clip.duration <= 300, "duração fora do intervalo") end
	if clip.referenceSpeed then assert(clip.referenceSpeed > 0 and clip.referenceSpeed <= 120 and gait[clip.id], "velocidade incompatível") end
	if clip.robloxId then assert(string.match(clip.robloxId, "^[1-9]%d*$") and #clip.robloxId <= 20, "ID de animação inválido") end
	local prior, used = -1, {}
	for _, marker in ipairs(clip.markers or {}) do
		assert(clip.duration and marker.time >= 0 and marker.time <= clip.duration and marker.time >= prior
			and markers[marker.name] and not used[marker.name], "marcador de transição inválido")
		prior, used[marker.name] = marker.time, true
	end
	if clip.contacts then
		local footfalls = Footfall.analyze(clip.contacts)
		assert(gait[clip.id] and clip.duration and math.abs(footfalls.cycleSeconds - clip.duration) <= 1 / clip.contacts.fps,
			"planilha fora da duração do clipe")
		if clip.id == "MarchaPicada" or clip.id == "MarchaBatida" then
			assert(footfalls.fourDistinct, "marcha exige quatro contatos dissociados")
		end
	end
	if clip.status ~= "approved" then return nil end
	assert(clip.duration, "clipe aprovado sem duração")
	if gait[clip.id] then assert(clip.referenceSpeed and clip.contacts, "andamento aprovado sem referência medida") end
	if clip.id == "Mount" then assert(used.rider_seated, "marcador de montaria ausente") end
	if clip.id == "Dismount" then assert(used.rider_clear, "marcador de desmontagem ausente") end
	return if clip.robloxId then "rbxassetid://" .. clip.robloxId else nil
end

return table.freeze({ names = table.freeze(names), clips = table.freeze(clips), validate = validate })
