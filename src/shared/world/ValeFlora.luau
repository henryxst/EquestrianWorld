--!strict

local Vale = require("./Vale")
local Budget = require("./ValeBudget")
type Budget = typeof(Budget.configure(nil,nil,nil))
export type Spec = { x: number,z: number,y: number,kind: string,variant: number,scale: number,yaw: number,
	tint: number,parts: number,collidable: boolean,shadow: boolean }

type Candidate = {rank:number, spec:Spec}

local function plan(seed: number, budget: Budget): {Spec}
	local candidates: {Candidate}={}
	for gx=-176,176,11 do
		for gz=-176,176,11 do
			local u,v=Vale.hash(seed+71,gx,gz),Vale.hash(seed+227,gz,-gx)
			local x,z = gx+math.floor(u*9)-4,gz+math.floor(v*9)-4
			local kind=Vale.vegetation(seed,x,z)
			if kind then
				local h=Vale.hash(seed+351,x*17,z*7)
				local variant = math.floor(h*3)+1
				local parts=if kind=="arvore" then variant+2 elseif kind=="pedra" or kind=="tronco" then 1 elseif kind=="capim" then 3 else 2
				table.insert(candidates,{rank=Vale.hash(seed+919,x*5,z*19),spec={x=x,z=z,y=Vale.sample(seed,x,z).height,
					kind=kind,variant=variant,scale=0.78+u*0.48,yaw=v*math.pi*2,tint=h,
					parts=parts,collidable=kind=="arvore",shadow=kind=="arvore" or kind=="pedra"}})
			end
		end
	end
	table.sort(candidates,function(a: Candidate,b: Candidate)
		if a.rank~=b.rank then return a.rank<b.rank end
		if a.spec.x~=b.spec.x then return a.spec.x<b.spec.x end
		return a.spec.z<b.spec.z
	end)
	local result: {Spec}={}
	local parts,colliders,shadows=0,0,0
	for _, candidate in ipairs(candidates) do
		if #result>=budget.plants then break end
		local spec=candidate.spec
		if parts+spec.parts<=budget.plantParts then
			spec.collidable=spec.collidable and colliders<budget.plantColliders
			local shadeCost=if spec.kind=="arvore" then 2 else 1
			spec.shadow=spec.shadow and shadows+shadeCost<=budget.plantShadows
			parts+=spec.parts
			if spec.collidable then colliders+=1 end
			if spec.shadow then shadows+=shadeCost end
			table.insert(result,spec)
		end
	end
	return result
end

return table.freeze({plan=plan})
