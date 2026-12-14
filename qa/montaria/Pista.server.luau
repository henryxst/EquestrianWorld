--!strict

local RunService = game:GetService("RunService")
if not RunService:IsStudio() then return end

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Gaits = require(ReplicatedStorage.Andamentos)
local remote = ReplicatedStorage:FindFirstChild("ControleMontariaTeste")
if not remote or not remote:IsA("RemoteEvent") then
	warn("[Montaria] RemoteEvent de teste indisponível.")
	return
end

local floor = Instance.new("Part")
floor.Name = "Pista de montaria"
floor.Anchored = true
floor.Size = Vector3.new(140, 2, 140)
floor.Position = Vector3.new(0, -1, 0)
floor.Material = Enum.Material.Ground
floor.Color = Color3.fromRGB(146, 123, 89)
floor.Parent = workspace

local spawn = Instance.new("SpawnLocation")
spawn.Name = "Entrada da pista"
spawn.Anchored = true
spawn.Size = Vector3.new(5, 0.5, 5)
spawn.Position = Vector3.new(0, 0.25, 12)
spawn.Neutral = true
spawn.Duration = 0
spawn.Parent = workspace

local folder = ServerStorage:FindFirstChild("Modelos")
local source = folder and folder:FindFirstChild("CavaloModelo")
if not source or not source:IsA("Model") or not source.Archivable then
	warn("[Montaria] Importe o horse.glb e guarde CavaloModelo em ServerStorage > Modelos antes do Play.")
	return
end

local function bone(model: Model, name: string): Bone?
	local result = model:FindFirstChild(name, true)
	return if result and result:IsA("Bone") then result else nil
end

local model = source:Clone()
model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
model.Name = "CavaloMontariaTeste"
local back = bone(model, "spine.006")
local withers = bone(model, "spine.007")
local head = bone(model, "scull")
if not back or not withers or not head then
	model:Destroy()
	warn("[Montaria] Importação incompleta. Confira os ossos spine.006, spine.007 e scull.")
	return
end
for _, instance in ipairs(model:GetDescendants()) do
	if instance:IsA("LuaSourceContainer") then
		model:Destroy()
		warn("[Montaria] A importação contém código. Use somente o GLB.")
		return
	end
	if instance:IsA("BasePart") then
		instance.Anchored = true
		instance.CanCollide = false
		instance.CanTouch = false
		instance.CanQuery = false
	end
end
local _, size = model:GetBoundingBox()
if size.Y < 0.02 or size.Y > 200 or math.max(size.X, size.Z) / size.Y > 4 then
	model:Destroy()
	warn("[Montaria] As dimensões importadas não permitem posicionar o cavalo na pista.")
	return
end
model:ScaleTo(model:GetScale() * 6.5 / size.Y)
model.Parent = workspace

local direction = head.WorldPosition - back.WorldPosition
local front = Vector3.new(direction.X, 0, direction.Z)
if front.Magnitude < 0.1 then
	model:Destroy()
	warn("[Montaria] A cabeça e o dorso estão sobrepostos. Confira os eixos na importação.")
	return
end
local pivot = model:GetPivot()
local heading = CFrame.lookAt(Vector3.zero, front.Unit)
model:PivotTo(CFrame.new(pivot.Position) * heading:Inverse() * pivot.Rotation)
local bounds, scaledSize = model:GetBoundingBox()
model:PivotTo(model:GetPivot() + (Vector3.new(0, scaledSize.Y / 2 + 0.08, 0) - bounds.Position))

local seat = Instance.new("Seat")
seat.Name = "AssentoDaSela"
seat.Size = Vector3.new(1.5, 0.32, 1.2)
seat.CFrame = CFrame.new(back.WorldPosition:Lerp(withers.WorldPosition, 0.4) + Vector3.yAxis * 0.42)
seat.Transparency = 1
seat.Anchored = true
seat.CanCollide = false
seat.CanTouch = false
seat.CanQuery = false
seat.Parent = model

local prompt = Instance.new("ProximityPrompt")
prompt.ActionText = "Montar"
prompt.ObjectText = "Cavalo de teste"
prompt.KeyboardKeyCode = Enum.KeyCode.E
prompt.MaxActivationDistance = 10
prompt.RequiresLineOfSight = false
prompt.Parent = seat

local reserved: Player? = nil
local reservedUntil = 0
local requestedExit: Player? = nil
local lastPacket = 0
local lastInput = 0
local throttle = 0
local steer = 0
local frame = CFrame.new(0, 0, 0)
local offset = model:GetPivot()
local maxCoordinate = 56
local maxGait, speed, lastLimit = 1, 0, 0
local motion = 0
model:SetAttribute("HorseMotion", motion)
model:SetAttribute("HorseMotionReady", true)

local function setMotion(nextMotion: number)
	if motion ~= nextMotion then
		motion = nextMotion
		model:SetAttribute("HorseMotion", motion)
	end
end

local function reset()
	reserved = nil
	setMotion(0)
	requestedExit = nil
	maxGait, speed, lastLimit = 1, 0, 0
	throttle, steer, lastPacket, lastInput = 0, 0, 0, 0
	prompt.Enabled = true
end

seat:GetPropertyChangedSignal("Occupant"):Connect(function()
	local human = seat.Occupant
	if not human then
		local player = requestedExit
		local character = player and player.Character
		local rider = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if character and rider and rider.Health > 0 and root and root:IsA("BasePart") then
			local overlap = OverlapParams.new()
			overlap.FilterType = Enum.RaycastFilterType.Exclude
			overlap.FilterDescendantsInstances = {model, character}
			overlap.RespectCanCollide = true
			for _, side in ipairs({1, -1}) do
				local lateral = seat.Position + seat.CFrame.RightVector * (scaledSize.X / 2 + 2) * side
				local y = rider.HipHeight + root.Size.Y / 2 + 0.15
				local exit = Vector3.new(lateral.X, y, lateral.Z)
				local at = CFrame.lookAt(exit, exit + seat.CFrame.LookVector)
				if #workspace:GetPartBoundsInBox(at, Vector3.new(2, 3, 2), overlap) == 0 then
					root.CFrame = at
					root.AssemblyLinearVelocity = Vector3.zero
					break
				end
			end
		end
		reset()
		return
	end
	local rider = if human.Parent and human.Parent:IsA("Model") then Players:GetPlayerFromCharacter(human.Parent) else nil
	if not rider or rider ~= reserved then
		human.Sit = false
	else
		prompt.Enabled = false
		print("[Montaria] Assento confirmado pelo servidor.")
	end
end)

prompt.Triggered:Connect(function(player)
	if reserved or seat.Occupant then return end
	local character = player.Character
	if not character then return end
	local human = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not human or human.Health <= 0 or human.Sit or not root or not root:IsA("BasePart") or root.Anchored then return end
	if (root.Position - seat.Position).Magnitude > prompt.MaxActivationDistance then return end
	reserved, reservedUntil = player, os.clock() + 2
	prompt.Enabled = false
	seat:Sit(human)
end)

Players.PlayerRemoving:Connect(function(player)
	if reserved == player then
		local occupant = seat.Occupant
		if occupant then occupant.Sit = false end
		reset()
	end
end)

local function axis(value: unknown): boolean
	return type(value) == "number" and (value == -1 or value == 0 or value == 1)
end

remote.OnServerEvent:Connect(function(player: Player, kind: unknown, forward: unknown, turn: unknown)
	local human = seat.Occupant
	if player ~= reserved or not human or human.Parent ~= player.Character or human.Health <= 0 then return end
	if kind == "sair" and forward == nil and turn == nil then
		requestedExit = player
		throttle, steer, speed = 0, 0, 0
		setMotion(0)
		human.Sit = false
		return
	end
	if kind == "limite" and type(forward)=="number" and forward>=1 and forward<=4 and forward%1==0 and turn==nil then
		local now = os.clock()
		if now-lastLimit >= 0.12 then maxGait, lastLimit = forward, now end
		return
	end
	if kind ~= "mover" or not axis(forward) or not axis(turn) then return end
	local now = os.clock()
	if now - lastPacket < 0.05 then return end
	lastPacket, lastInput = now, now
	throttle, steer = forward :: number, turn :: number
end)

RunService.Heartbeat:Connect(function(dt)
	local human = seat.Occupant
	if not human then
		if reserved and os.clock() > reservedUntil then reset() end
		return
	end
	if not model.Parent or not seat.Parent or human.Health <= 0 or human.Parent ~= (reserved and reserved.Character) then return end
	if os.clock() - lastInput > 0.35 then throttle, steer = 0, 0 end
	local seconds = math.min(dt, 0.05)
	local goal = if throttle < 0 then -3 else throttle * Gaits.speeds[maxGait]
	speed = Gaits.approach(speed, goal, seconds)
	if speed == 0 and steer == 0 then
		setMotion(0)
		return
	end
	local orientation = frame.Rotation * CFrame.Angles(0, -steer * seconds * 1.5, 0)
	local nextPosition = frame.Position + orientation.LookVector * speed * seconds
	local position = Vector3.new(math.clamp(nextPosition.X, -maxCoordinate, maxCoordinate), 0,
		math.clamp(nextPosition.Z, -maxCoordinate, maxCoordinate))
	local actual = if seconds>0 then (position-frame.Position).Magnitude/seconds else 0
	setMotion(math.sign(speed)*math.round(actual*2)/2)
	frame = CFrame.new(position) * orientation
	model:PivotTo(frame * offset)
end)
