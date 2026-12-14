--!strict

local RunService = game:GetService("RunService")
if not RunService:IsStudio() then return end

local Shared = game:GetService("ReplicatedStorage")
local Http = game:GetService("HttpService")
local Gaits = require(Shared.Andamentos)
type SourceBone = {name: string, bind: {number}, frames: {{number}}}
type Clip = {name: string, duration: number, forward: {number}, bones: {SourceBone}}
type AnimatedBone = {bone: Bone, poses: {CFrame}, idleAxis: Vector3, idleAmount: number, limb: number?}
type Visual = {root: Model, bones: {AnimatedBone}, frames: number, phase: number, speed: number}

local object = Shared:FindFirstChild("HorseMotionData")
if not object or not object:IsA("StringValue") then
	warn("[Horse] Use o place do pacote Fase 4 para testar as animações locais.")
	return
end
local decoded, value = pcall(function(): Clip
	return Http:JSONDecode(object.Value) :: Clip
end)
if not decoded or type(value) ~= "table" or value.name ~= "Horse_walk" or type(value.duration) ~= "number"
	or value.duration <= 0 or type(value.bones) ~= "table" or #value.bones == 0 then
	warn("[Horse] Dados locais do Horse_walk indisponíveis.")
	return
end
local clip = value
local idle: {[string]: number} = {
	["spine.009"] = math.rad(1.2),
	["scull"] = math.rad(1.8),
	["ear.R"] = math.rad(2.4),
	["ear.L"] = math.rad(-2.4),
}

local function vector(v: {number}): Vector3
	return Vector3.new(v[1],v[2],v[3])
end

local function boneOf(root: Model, name: string): Bone?
	local item = root:FindFirstChild(name, true)
	return if item and item:IsA("Bone") then item else nil
end

local function setup(model: Model): Visual?
	local back, head = boneOf(model,"spine.006"), boneOf(model,"scull")
	if not back or not head then return nil end
	local target = head.WorldPosition - back.WorldPosition
	local original = vector(clip.forward)
	local forward = Vector3.new(target.X,0,target.Z)
	local source = Vector3.new(original.X,0,original.Z)
	if forward.Magnitude < 0.1 or source.Magnitude < 0.1 then return nil end
	local alignment = CFrame.lookAt(Vector3.zero, forward) * CFrame.lookAt(Vector3.zero, source):Inverse()
	local scale = target.Magnitude/original.Magnitude
	local right = CFrame.lookAt(Vector3.zero, forward).RightVector
	local tracks: {AnimatedBone} = {}
	local frames = #clip.bones[1].frames - 1
	for _, row in ipairs(clip.bones) do
		local bone = boneOf(model,row.name)
		if not bone then continue end
		local bind = CFrame.new(0,0,0,row.bind[1],row.bind[2],row.bind[3],row.bind[4])
		local basis = bone.WorldCFrame.Rotation:Inverse() * alignment * bind
		local inverse = basis:Inverse()
		local poses: {CFrame} = {}
		for _, f in ipairs(row.frames) do
			local position = if row.name=="Root" then Vector3.zero else vector(f)*scale
			local delta = CFrame.new(position.X,position.Y,position.Z,f[4],f[5],f[6],f[7])
			table.insert(poses,basis*delta*inverse)
		end
		table.insert(tracks,{bone=bone,poses=poses,idleAxis=bone.WorldCFrame:VectorToObjectSpace(right),idleAmount=idle[row.name] or 0,limb=Gaits.leg(row.name)})
	end
	if #tracks < 20 or frames <= 0 then return nil end
	return {root=model,bones=tracks,frames=frames,phase=0,speed=0}
end

local visual: Visual? = nil
local tried: Model? = nil
local retryAt = 0
local elapsed = 0
RunService.PreRender:Connect(function(dt)
	local current = visual
	if not current or not current.root:IsDescendantOf(workspace) then
		visual = nil
		local now = os.clock()
		if now < retryAt then return end
		retryAt = now + 0.25
		local model = workspace:FindFirstChild("CavaloMontariaTeste")
		if model and model:IsA("Model") and model:GetAttribute("HorseMotionReady") and model ~= tried then
			tried = model
			local ok, loaded = pcall(setup,model)
			if ok and loaded then
				visual = loaded
				print(("[Horse] Idle, Horse_walk e variações de andamento ativos (%d ossos)."):format(#loaded.bones))
			else
				warn("[Horse] Confira os ossos da importação do horse.glb.")
			end
		end
		return
	end

	local motion = current.root:GetAttribute("HorseMotion")
	local seconds = math.min(dt,0.05)
	elapsed += seconds
	current.speed = Gaits.approach(current.speed,if type(motion)=="number" then motion else 0,seconds)
	local low, high, weight = Gaits.blend(current.speed)
	local cycle = if low==0 then clip.duration else Gaits.durations[low]
	local nextCycle = if high<=1 then clip.duration else Gaits.durations[high]
	current.phase = (current.phase + seconds*(if current.speed<0 then -1 else 1)/(cycle+(nextCycle-cycle)*weight))%1
	local breathing = math.sin(elapsed*2*math.pi/3)

	local function sample(track: AnimatedBone, gait: number): CFrame
		if gait==0 then
			return if track.idleAmount==0 then CFrame.identity else CFrame.fromAxisAngle(track.idleAxis,breathing*track.idleAmount)
		end
		local index = Gaits.samplePhase(gait, track.limb, current.phase)*current.frames
		local first = math.min(math.floor(index)+1,current.frames)
		return track.poses[first]:Lerp(track.poses[first+1],math.clamp(index-(first-1),0,1))
	end
	for _, track in ipairs(current.bones) do
		local left = sample(track,low)
		track.bone.Transform = if low==high or weight==0 then left else left:Lerp(sample(track,high),weight)
	end
end)
