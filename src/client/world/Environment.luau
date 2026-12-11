--!strict

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local Clock = require(game:GetService("ReplicatedStorage").EquestrianShared.world.WorldTime)
local function start(root: Instance)
	local saved = { time = Lighting.ClockTime, brightness = Lighting.Brightness, outdoor = Lighting.OutdoorAmbient }
	local air = Instance.new("Atmosphere")
	air.Name, air.Color, air.Decay, air.Parent = "Atmosfera do Vale", Color3.fromRGB(202,218,229), Color3.fromRGB(109,101,97), Lighting
	local rain = Instance.new("ParticleEmitter")
	rain.Name, rain.Enabled, rain.EmissionDirection = "Chuva local", false, Enum.NormalId.Bottom
	rain.Lifetime, rain.Speed, rain.Acceleration = NumberRange.new(0.8,1.2), NumberRange.new(34,44), Vector3.new(2,-26,0)
	rain.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	rain.Size, rain.Transparency = NumberSequence.new(0.13), NumberSequence.new(0.38,0.86)
	local plate = Instance.new("Part")
	plate.Anchored, plate.CanCollide, plate.CanTouch, plate.CanQuery, plate.Transparency = true, false, false, false, 1
	plate.Size, plate.Parent = Vector3.new(24,1,24), workspace
	rain.Parent = plate
	local profiles: { [string]: { number } } = {
		sol = { 0.22, 3.0, 0 }, parcial = { 0.27, 2.65, 0 }, nublado = { 0.32, 2.1, 0 },
		chuva = { 0.38, 1.9, 90 }, neblina = { 0.56, 2.1, 0 }, tempestade = { 0.45, 1.4, 160 },
	}
	local alive = true
	task.spawn(function()
		while alive and root.Parent do
			local anchor, period = root:GetAttribute("ClockAnchor"), root:GetAttribute("CycleSeconds")
			if type(anchor)=="number" and type(period)=="number" then Lighting.ClockTime = Clock.hour(workspace:GetServerTimeNow(),anchor,period) end
			local state = root:GetAttribute("Weather")
			local p: {number} = profiles[if type(state)=="string" then state else "sol"] or profiles.sol
			local partial = math.clamp((math.cos((Lighting.ClockTime-12)*math.pi/12)+0.24)/1.24,0,1)
			Lighting.Brightness += ((0.65+partial*(p[2]-0.65))-Lighting.Brightness)*0.16
			Lighting.OutdoorAmbient = Lighting.OutdoorAmbient:Lerp(Color3.fromRGB(74,89,120):Lerp(Color3.fromRGB(148,142,128),partial),0.1)
			air.Density += (p[1]-air.Density)*0.12
			local reduced = Players.LocalPlayer:GetAttribute("ValeReduceEffects") == true or game:GetService("UserInputService").TouchEnabled
			rain.Rate, rain.Enabled = p[3]*(if reduced then 0.3 else 1), p[3]>0
			local camera = workspace.CurrentCamera
			if camera and rain.Enabled then plate.Position = camera.CFrame.Position+Vector3.new(0,12,0) end
			task.wait(0.15)
		end
	end)
	return function()
		alive = false
		plate:Destroy()
		air:Destroy()
		Lighting.ClockTime, Lighting.Brightness, Lighting.OutdoorAmbient = saved.time,saved.brightness,saved.outdoor
	end
end
return table.freeze({ start = start })
