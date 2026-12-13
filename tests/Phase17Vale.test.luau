--!strict

local Vale=require("../src/shared/world/Vale")
local Voxels=require("../src/shared/world/ValeVoxelChannels")
local Budget=require("../src/shared/world/ValeBudget")
local Flora=require("../src/shared/world/ValeFlora")
local Layout=require("../src/shared/world/RuralLayout")
local Property=require("../src/shared/world/BuildingPlan")
local Looks=require("../src/shared/world/ValeEnvironment")
local Clock=require("../src/shared/world/WorldTime")
local Audio=require("../src/shared/world/ValeAudioCatalog")
local Gateway=require("../src/server/runtime/RemoteGateway")

local count=0
local function test(name: string, fn: () -> ())
	local ok,result=pcall(fn)
	assert(ok,name..": "..tostring(result))
	count+=1
end

test("limites futuros nunca selecionam uma expansão do piloto",function()
	assert(Budget.currentSize==Vale.size and Vale.size==384)
	for _, size in ipairs({1024,2048,4096}) do
		local entry=assert(Budget.tier(size))
		assert(not entry.enabled and entry.chunks==(size/32)^2)
	end
	assert(assert(Budget.tier(384)).enabled and Budget.tier(500)==nil)
end)
test("limites configuráveis recusam valores inválidos",function()
	local base=Budget.configure(0/0,math.huge,"2500")
	assert(base.plants==210 and base.horses==12 and base.generationMs==4500)
	local custom=Budget.configure(70,6,6500)
	assert(custom.plants==70 and custom.horses==6 and custom.generationMs==6500)
	assert(Budget.configure(240.5,0,100).plants==base.plants)
end)
test("relevo natural e materiais são reproduzíveis",function()
	local highest,changed=0,false
	local biomes: {[string]:boolean}={}
	local materials: {[string]:boolean}={}
	for x=-190,190,4 do
		for z=-190,190,4 do
			local a,b=Vale.sample(Vale.seed,x,z),Vale.sample(Vale.seed,x,z)
			assert(a.height==b.height and a.water==b.water and a.material==b.material)
			if a.height~=Vale.sample(Vale.seed+81,x,z).height then changed=true end
			highest=math.max(highest,a.height)
			biomes[a.biome],materials[a.material]=true,true
		end
	end
	assert(highest>45 and highest<80 and changed)
	for _, biome in ipairs({"campo","mata","margem","agua","trilha","serra"}) do assert(biomes[biome],biome) end
	for _, material in ipairs({"capim","folhas","lama","areia","terra","terra_seca","rocha"}) do assert(materials[material],material) end
end)
test("curso d'água tem leito sob o primeiro nível e bordas graduais",function()
	for z=-174,174,3 do
		local x=Vale.river(z)
		local bed=Vale.sample(Vale.seed,x,z)
		assert(bed.biome=="agua" and bed.height<=4 and bed.water==8)
		local land=Vale.sample(Vale.seed,x+12,z)
		assert(not land.water and land.height>=8)
		local at=Vale.sample(Vale.seed,x+13,z)
		assert(math.abs(at.height-land.height)<4.2)
		local bank=x+10.6+1.25*math.cos((z-16)/31)
		local inside,outside=Vale.sample(Vale.seed,bank-0.03,z),Vale.sample(Vale.seed,bank+0.03,z)
		assert(math.abs(inside.height-outside.height)<0.1, string.format("margem em Z=%g: %.2f -> %.2f",z,inside.height,outside.height))
	end
end)
test("margem rasa mantém solo e água no mesmo voxel",function()
	local cell: Vale.Cell={height=6,water=8,biome="agua",path=false,material="areia"}
	local ground,water=Vale.voxelOccupancy(cell,4)
	assert(ground==0.5 and water==0.5)
	local deep,dry=Vale.voxelOccupancy(cell,0)
	assert(deep==1 and dry==0)
	local above,air=Vale.voxelOccupancy(cell,8)
	assert(above==0 and air==0)
end)
test("rotas novas conectam os destinos sem quebras nem travessias desprotegidas",function()
	local bridge=Vale.bridge
	local counts: {[string]:number}={}
	local graph: {[string]:{string}}={}
	local function key(x: number,z: number): string return string.format("%g/%g",x,z) end
	for _, segment in ipairs(Vale.paths) do
		counts[segment.name]=(counts[segment.name] or 0)+1
		local start,finish=key(segment.a.x,segment.a.z),key(segment.b.x,segment.b.z)
		local neighbors=graph[start] or {}
		table.insert(neighbors,finish);graph[start]=neighbors
		neighbors=graph[finish] or {}
		table.insert(neighbors,start);graph[finish]=neighbors
		for i=0,40 do
			local x=segment.a.x+(segment.b.x-segment.a.x)*i/40
			local z=segment.a.z+(segment.b.z-segment.a.z)*i/40
			local ground=Vale.sample(Vale.seed,x,z)
			assert(ground.path)
			if ground.water then
				assert(math.abs(x-bridge.x)<bridge.length/2 and math.abs(z-bridge.z)<bridge.width/2)
			elseif math.abs(x-bridge.x)<bridge.length/2 and math.abs(z-bridge.z)<bridge.width/2 then
				assert(ground.height<=bridge.height+0.01 and ground.height>=Vale.waterline-0.01)
			elseif segment.name=="Trilha da Serra" then
				assert(ground.height>=18 and ground.height<=33.01)
			else
				assert(math.abs(ground.height-18)<0.75, string.format("%s x=%.1f z=%.1f h=%.2f",segment.name,x,z,ground.height))
			end
		end
	end
	local visited: {[string]:boolean}={}
	local pending={key(-112,48)}
	while #pending>0 do
		local nextStop=assert(table.remove(pending))
		if not visited[nextStop] then
			visited[nextStop]=true
			for _, neighbor in ipairs(graph[nextStop] or {}) do table.insert(pending,neighbor) end
		end
	end
	for _, name in ipairs({"Caminho da Fazenda","Caminho das Exposições","Trilha do Lago","Trilha da Serra"}) do
		assert(counts[name]>=2,name)
	end
	for _, xz in ipairs({{107,37},{-126,124},{-42,96},{-110,-100},{-167,-158},{137,110},{-72,167},{-143,-27}}) do
		assert(visited[key(xz[1],xz[2])])
	end
	for _, lot in ipairs(Vale.lots) do assert(visited[key(lot.x,lot.z)],lot.id) end
	local summit=Vale.sample(Vale.seed,-167,-158)
	assert(summit.height>32)
	local previous=18
	for i=0,40 do
		local elevation=Vale.sample(Vale.seed,-139-28*i/40,-132-26*i/40).height
		assert(math.abs(elevation-previous)<0.7)
		previous=elevation
	end
end)
test("pista e pastagem alinham a rota às aberturas das cercas",function()
	for _, pen in ipairs(Layout.paddocks) do
		local crossings=0
		for _, line in ipairs(Vale.paths) do
			for _, face in ipairs({-1,1}) do
				local border=pen.z+face*pen.d/2
				if (line.a.z-border)*(line.b.z-border)<0 then
					local t=(border-line.a.z)/(line.b.z-line.a.z)
					local x=line.a.x+(line.b.x-line.a.x)*t
					if math.abs(x-pen.x)<pen.w/2 then
						crossings+=1
						assert(math.abs(x-pen.x)<1)
					end
				end
			end
		end
		assert(crossings==(if pen.gate then 1 else 2))
	end
end)
test("construções mantêm reserva seca, piso nivelado e área de circulação",function()
	local byPad: {[string]:Vale.Pad}={}
	for _, pad in ipairs(Vale.pads) do byPad[pad.id]=pad end
	for index, house in ipairs(Layout.houses) do
		local pad=assert(byPad[house.pad])
		assert(math.abs(pad.x-house.x)+house.w/2+1<=pad.a)
		assert(math.abs(pad.z-house.z)+house.d/2+3<=pad.b)
		assert(not Layout.overlaps(Layout.spawn,house,1))
		for _, path in ipairs(Vale.paths) do
			for i=0,30 do
				local x=path.a.x+(path.b.x-path.a.x)*i/30
				local z=path.a.z+(path.b.z-path.a.z)*i/30
				assert(not Layout.overlaps(house,{x=x,z=z,w=1,d=1},0),house.id)
			end
		end
		for other=1,index-1 do assert(not Layout.overlaps(house,Layout.houses[other],1)) end
		for x=house.x-house.w/2,house.x+house.w/2 do
			for z=house.z-house.d/2,house.z+house.d/2 do
				local cell=Vale.sample(Vale.seed,x,z)
				assert(not cell.water and cell.height==18)
			end
		end
	end
end)
test("frentes das lojas preservam comerciante e corredor de aproximação",function()
	assert(#Layout.vendors==Budget.configure(nil,nil,nil).npcs)
	for _, vendor in ipairs(Layout.vendors) do
		local shop=assert(Layout.site[vendor.house])
		assert(shop.z+(-shop.d/2)<vendor.z and math.abs(vendor.x-shop.x)<1)
		for _, house in ipairs(Layout.houses) do
			assert(not Layout.overlaps(house,{x=vendor.x,z=vendor.z,w=4,d=4},0))
		end
	end
end)
test("lotes persistentes mantêm coordenadas e integração com a grade anterior",function()
	for i, lot in ipairs(Vale.lots) do
		assert(lot.x==(if i<=3 then 73 else 132) and lot.z==-143+(i-1)%3*43)
		assert(lot.y==18 and lot.a==23 and lot.b==17)
		local coordinate=Property.encode(12,-10,1)
		local x,z,rotation=Property.decode(coordinate)
		assert(x==12 and z==-10 and rotation==1)
		local cell=Vale.sample(Vale.seed,lot.x+assert(x),lot.z+assert(z))
		assert(not cell.water and cell.height==lot.y)
	end
end)
test("vegetação é distribuída pelos quadrantes sem ocupar faixas reservadas",function()
	local budget=Budget.configure(nil,nil,nil)
	local samples=Flora.plan(Vale.seed,budget)
	local quadrants={0,0,0,0}
	local species: {[string]:number}={}
	for _, plant in ipairs(samples) do
		local q=(if plant.x>=0 then 1 else 0)+(if plant.z>=0 then 2 else 0)+1
		quadrants[q]=(quadrants[q] or 0)+1
		local road,pad=Vale.clearance(plant.x,plant.z)
		assert(road>=7 and pad>=7 and not Vale.sample(Vale.seed,plant.x,plant.z).water)
		species[plant.kind]=(species[plant.kind] or 0)+1
	end
	for _, n in ipairs(quadrants) do assert(n>=25) end
	for _, kind in ipairs({"arvore","pedra","tronco","margem","subbosque","arbusto","capim"}) do assert(species[kind],kind) end
end)
test("base de flora tem jitter e respeita limites de peças, sombra e colisão",function()
	local budget=Budget.configure(240,nil,nil)
	local first,second=Flora.plan(Vale.seed,budget),Flora.plan(Vale.seed,budget)
	local parts,shadows,colliders=0,0,0
	local variants: {[number]:boolean}={}
	local jitter=false
	for i,plant in ipairs(first) do
		local other=second[i]
		assert(plant.kind==other.kind and plant.x==other.x and plant.z==other.z and plant.yaw==other.yaw)
		assert(plant.scale>=0.78 and plant.scale<=1.26)
		if plant.x%11~=0 then jitter=true end
		parts+=plant.parts
		if plant.shadow then shadows+=if plant.kind=="arvore" then 2 else 1 end
		if plant.collidable then assert(plant.kind=="arvore");colliders+=1 end
		if plant.kind=="arvore" then variants[plant.variant]=true end
	end
	assert(jitter and variants[1] and variants[2] and variants[3])
	assert(#first==#second and #first<=budget.plants)
	assert(parts<=budget.plantParts and shadows<=budget.plantShadows and colliders<=budget.plantColliders)
end)
test("controle de porta valida proximidade, jogador vivo e intervalo",function()
	assert(Layout.mayOperate(6,0.8,true))
	assert(not Layout.mayOperate(8.1,1,true))
	assert(not Layout.mayOperate(6,0.79,true))
	assert(not Layout.mayOperate(6,8,false))
	assert(not Layout.mayOperate(0/0,8,true))
	local gate={x=0,z=0,w=8,d=2.55}
	assert(Layout.overlaps(gate,{x=4.3,z=1,w=6,d=6},0))
	assert(not Layout.overlaps(gate,{x=0,z=4.4,w=6,d=6},0))
end)
test("perfis de qualidade respeitam toque e preferência do Roblox",function()
	assert(Looks.resolve("auto",true,0).key=="baixo")
	assert(Looks.resolve("auto",false,0).key=="medio")
	assert(Looks.resolve("alto",false,3).key=="baixo")
	assert(Looks.resolve("alto",true,6).key=="medio")
	assert(Looks.resolve("alto",false,10).rain==120)
	assert(Looks.resolve("baixo",false,10).cloud==false)
	local option="auto"
	for _, nextMode in ipairs({"baixo","medio","alto","auto"}) do
		option=Looks.nextQuality(option)
		assert(option==nextMode)
	end
end)
test("chuva, tempestade, neblina e ciclo visual têm transições limitadas",function()
	assert(Looks.weather("sol").rain==0 and Looks.weather("neblina").density>Looks.weather("chuva").density)
	assert(Looks.weather("tempestade").rain>Looks.weather("chuva").rain and Looks.weather({})==Looks.weather("sol"))
	local noon=Looks.daylight(12)
	local night=Looks.daylight(0)
	local dusk,twilight=Looks.daylight(18)
	assert(noon==1 and night==0 and dusk<noon and twilight>0.99)
	assert(Clock.hour(110,80,120)==6)
	local density=Looks.ease(0.22,0.48,1.1,0.15)
	assert(density>0.22 and density<0.48)
	assert(math.abs(Looks.ease(density,0.48,1.1,0.15)-Looks.ease(0.22,0.48,1.1,0.3))<1e-12)
end)
test("catálogo sonoro sem licença ou IDs permanece inutilizável",function()
	assert(not Audio.enabled and #Audio.categories==7)
	for _, name in ipairs(Audio.categories) do assert(Audio.get(name)==nil) end
	assert(Audio.get("rbxassetid://0")==nil)
end)
test("o aprimoramento visual não abre rotas econômicas ou captura",function()
	assert(Gateway.supports("buy_item",true,false) and Gateway.supports("feed_stock",true,false))
	for _, action in ipairs({"capture_finish","trade_player","award_competition","set_weather","set_quality"}) do
		assert(not Gateway.supports(action,true,false),action)
	end
end)

test("terreno preenche os três canais XYZ, mesmo sem água", function()
	local result = Voxels.build(8, 21, 8, 4, "deep", "air", function()
		return { height = 18, water = nil, material = "grass" }
	end)
	for x = 1, 8 do
		assert(#result.SolidMaterial[x] == 21 and #result.SolidOccupancy[x] == 21 and #result.LiquidOccupancy[x] == 21)
		for y = 1, 21 do
			assert(#result.SolidMaterial[x][y] == 8 and #result.SolidOccupancy[x][y] == 8 and #result.LiquidOccupancy[x][y] == 8)
			for z = 1, 8 do assert(result.LiquidOccupancy[x][y][z] == 0) end
		end
	end
	assert(result.SolidMaterial[1][1][1] == "deep" and result.SolidMaterial[1][21][1] == "air")
end)

test("água usa ocupação líquida acima do leito, sem material sólido de água", function()
	local result = Voxels.build(1, 4, 1, 4, "deep", "air", function()
		return { height = 5, water = 10, material = "sand" }
	end)
	assert(result.SolidOccupancy[1][1][1] == 1 and result.LiquidOccupancy[1][1][1] == 0)
	assert(result.SolidOccupancy[1][2][1] == 0.25 and result.LiquidOccupancy[1][2][1] == 0.75)
	assert(result.SolidMaterial[1][3][1] == "air" and result.LiquidOccupancy[1][3][1] == 0.5)
	assert(result.LiquidOccupancy[1][4][1] == 0)
end)

-- Luau CLI uses a native vector here. Roblox returns a Vector3 for size metadata.
local function readVoxelChannelsMock(solid: number, liquid: number)
	return {
		Size = vector.create(1, 1, 2),
		SolidOccupancy = {{{0, solid}}},
		LiquidOccupancy = {{{0, liquid}}},
	}
end

test("pré-inspeção do terreno lê apenas os canais e ignora o vetor de metadados", function()
	local response = readVoxelChannelsMock(0, 0)
	local legacyOk = pcall(function()
		for _, channel in pairs(response :: { [string]: any }) do
			for _, _value in ipairs(channel :: { unknown }) do end
		end
	end)
	assert(not legacyOk, "o retorno misto deve reproduzir a falha do iterador anterior")
	Voxels.assertUnoccupied(response, 1, 1, 2)
end)

test("pré-inspeção protege terreno sólido e água preexistentes", function()
	for _, response in ipairs({readVoxelChannelsMock(0.2, 0), readVoxelChannelsMock(0, 0.2)}) do
		local ok, problem = pcall(Voxels.assertUnoccupied, response, 1, 1, 2)
		assert(not ok and string.find(tostring(problem), "Terreno preexistente", 1, true))
	end
end)

test("pré-inspeção rejeita canal ausente ou truncado antes da escrita", function()
	local truncated = readVoxelChannelsMock(0, 0)
	table.remove(truncated.LiquidOccupancy[1][1])
	local ok, detail = pcall(Voxels.assertUnoccupied, truncated, 1, 1, 2)
	assert(not ok and string.find(tostring(detail), "LiquidOccupancy", 1, true))
	assert(not pcall(Voxels.assertUnoccupied, {SolidOccupancy = {{{0, 0}}}}, 1, 1, 2))
end)

print(tostring(count).." testes de evolução visual do Vale aprovados")
