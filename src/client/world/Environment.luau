--!strict

local Lighting=game:GetService("Lighting")
local Players=game:GetService("Players")
local SoundService=game:GetService("SoundService")
local Input=game:GetService("UserInputService")
local Shared=game:GetService("ReplicatedStorage").EquestrianShared.world
local Clock=require(Shared.WorldTime)
local Looks=require(Shared.ValeEnvironment)
local Audio=require(Shared.ValeAudioCatalog)
local Vale=require(Shared.Vale)

local function engineQuality(): number
	local ok,result=pcall(function() return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value end)
	return if ok then result else 0
end

local function preference(player: Player, name: string, low: number, high: number, default: number): number
	local value = player:GetAttribute(name)
	return if type(value)=="number" and value==value then math.clamp(value,low,high) else default
end

local function start(root: Instance)
	local saved={time=Lighting.ClockTime,brightness=Lighting.Brightness,outdoor=Lighting.OutdoorAmbient}
	local air=Instance.new("Atmosphere")
	air.Name,air.Color,air.Decay,air.Density="Atmosfera do Vale",Color3.fromRGB(213,220,224),Color3.fromRGB(120,109,100),0.22
	air.Parent=Lighting
	local grade=Instance.new("ColorCorrectionEffect")
	grade.Name,grade.Parent="Cor do Vale",Lighting
	local bloom=Instance.new("BloomEffect")
	bloom.Name,bloom.Threshold,bloom.Size,bloom.Intensity,bloom.Parent="Brilho difuso",1.68,20,0.10,Lighting
	local rays=Instance.new("SunRaysEffect")
	rays.Name,rays.Spread,rays.Intensity,rays.Parent="Luz rasante",0.68,0.03,Lighting

	local clouds=Instance.new("Clouds")
	clouds.Name,clouds.Color,clouds.Cover,clouds.Density="Nuvens do Vale",Color3.fromRGB(227,230,221),0.22,0.26
	clouds.Parent=workspace.Terrain
	local rain=Instance.new("ParticleEmitter")
	rain.Name,rain.Enabled,rain.EmissionDirection="Chuva local",false,Enum.NormalId.Bottom
	rain.Lifetime,rain.Speed,rain.Acceleration=NumberRange.new(0.42,0.70),NumberRange.new(36,47),Vector3.new(2,-22,0)
	rain.Texture="rbxasset://textures/particles/sparkles_main.dds"
	rain.Orientation, rain.Size, rain.Transparency=Enum.ParticleOrientation.VelocityParallel,
		NumberSequence.new(0.08),NumberSequence.new(0.47,0.92)
	local plate=Instance.new("Part")
	plate.Anchored,plate.CanCollide,plate.CanTouch,plate.CanQuery,plate.Transparency=true,false,false,false,1
	plate.Size,plate.Parent=Vector3.new(30,1,30),workspace
	rain.Parent=plate

	local ambient: {[string]:Sound}={}
	if Audio.enabled then
		for _, name in ipairs({"vento","chuva","agua","passaros","rural"}) do
			local cue=Audio.get(name)
			if cue then
				local sound=Instance.new("Sound")
				sound.Name,sound.SoundId,sound.Volume,sound.Looped,sound.Parent=name,cue.soundId,0,true,SoundService
				ambient[name]=sound
				sound:Play()
			end
		end
	end

	local alive=true
	local cleaned=false
	local ray=RaycastParams.new()
	ray.RespectCanCollide=true
	ray.FilterType=Enum.RaycastFilterType.Exclude
	local function stop()
		if cleaned then return end
		cleaned,alive=true,false
		for _, sound in pairs(ambient) do sound:Destroy() end
		for _, object in ipairs({plate,clouds,air,grade,bloom,rays}) do object:Destroy() end
		Lighting.ClockTime,Lighting.Brightness,Lighting.OutdoorAmbient=saved.time,saved.brightness,saved.outdoor
	end
	task.spawn(function()
		local last=os.clock()
		local settings=engineQuality()
		local nextSettings=last+2
		while alive and root.Parent do
			local now=os.clock()
			local dt=math.min(0.5,now-last)
			last=now
			if now>=nextSettings then settings=engineQuality();nextSettings=now+2 end
			local player=Players.LocalPlayer
			local quality=Looks.resolve(player:GetAttribute("ValeVisualQuality"),Input.TouchEnabled,settings)
			local anchor,period=root:GetAttribute("ClockAnchor"),root:GetAttribute("CycleSeconds")
			if type(anchor)=="number" and type(period)=="number" then
				Lighting.ClockTime=Clock.hour(workspace:GetServerTimeNow(),anchor,period)
			end
			local look=Looks.weather(root:GetAttribute("Weather"))
			local day,twilight=Looks.daylight(Lighting.ClockTime)
			local sun=preference(player,"ValeSunStrength",0,1,0.5)
			local softness=preference(player,"ValeShadowSoftness",0,1,0.5)
			Lighting.Brightness=Looks.ease(Lighting.Brightness,0.52+day*(look.light-0.52)*(0.55+sun*0.9),2.2,dt)
			local cool,warm,neutral=Color3.fromRGB(112,134,173),Color3.fromRGB(234,190,151),Color3.fromRGB(166,161,145)
			Lighting.OutdoorAmbient=Lighting.OutdoorAmbient:Lerp(cool:Lerp(neutral,day):Lerp(warm,twilight*0.25):Lerp(neutral, (softness-0.5)*0.45+0.225),1-math.exp(-dt*2))
			air.Density=Looks.ease(air.Density,look.density,1.1,dt)
			air.Haze=Looks.ease(air.Haze,look.haze,1.1,dt)
			grade.Saturation=Looks.ease(grade.Saturation,look.saturation+preference(player,"ValeSaturation",-0.5,0.5,0),1.4,dt)
			grade.Contrast=Looks.ease(grade.Contrast,look.contrast+preference(player,"ValeContrast",-0.5,0.5,0),1.4,dt)
			grade.Brightness=Looks.ease(grade.Brightness,preference(player,"ValeBrightness",-0.5,0.5,0),1.4,dt)
			grade.TintColor=Color3.fromRGB(226,234,250):Lerp(Color3.fromRGB(255,255,248),day):Lerp(Color3.fromRGB(255,230,209),twilight*0.55)
			bloom.Enabled,rays.Enabled,clouds.Enabled=quality.bloom,quality.rays,quality.cloud
			bloom.Size=if quality.key=="ultra" then 27 else 20
			rays.Intensity=day*(1-look.cover)*(if quality.key=="ultra" then .059 else .052)
			clouds.Cover=Looks.ease(clouds.Cover,look.cover,0.8,dt)
			clouds.Density=Looks.ease(clouds.Density,look.cloudDensity,0.8,dt)
			local camera=workspace.CurrentCamera
			local outdoors=true
			local body=player.Character
			local focus=if body then body:GetPivot().Position elseif camera then camera.CFrame.Position else nil
			if focus and (look.rain>0 or Audio.enabled) then
				ray.FilterDescendantsInstances=if body then {body} else {}
				outdoors=workspace:Raycast(focus,Vector3.new(0,18,0),ray)==nil
			end
			if camera and look.rain>0 then
				if outdoors then plate.Position=camera.CFrame.Position+Vector3.new(0,9,0) end
			end
			rain.Rate=math.min(look.rain,quality.rain)
			rain.Enabled=camera~=nil and outdoors and rain.Rate>0
			for name, sound in pairs(ambient) do
				local cue=Audio.get(name)
				local weight=if name=="chuva" then look.rain/120*(if outdoors then 1 else 0.33)
					elseif name=="passaros" then day*(1-look.cover)
					elseif name=="agua" and focus then
						1-math.clamp((math.min(math.abs(focus.X-Vale.river(focus.Z)),
							(Vector2.new(focus.X-Vale.lake.x,focus.Z-Vale.lake.z)).Magnitude)-7)/32,0,1)
					else if outdoors then 0.55 else 0.15
				if cue then sound.Volume=Looks.ease(sound.Volume,cue.volume*weight*preference(player,"ValeMasterVolume",0,1,1)*preference(player,"ValeEffectsVolume",0,1,0.8),1.8,dt) end
			end
			task.wait(0.15)
		end
		stop()
	end)
	return stop
end

return table.freeze({start=start})
