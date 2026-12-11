--!strict
export type Command = { kind: string, x: number?, z: number?, step: number?, target: string?, rotation: number? }
local function finite(n: unknown, low: number, high: number): boolean
	return type(n)=="number" and n>=low and n<=high
end
local function decode(kind: unknown, a: unknown, b: unknown, c: unknown): Command?
	if kind=="move" and type(a)=="number" and type(b)=="number" and finite(a,-1,1) and finite(b,-1,1)
		and a*a+b*b <= 1.0002 and c==nil then return {kind=kind,x=a,z=b} end
	if kind=="gait" and type(a)=="number" and (a==1 or a==-1) and b==nil and c==nil then return {kind=kind,step=a} end
	if (kind=="dismount" or kind=="jump") and a==nil and b==nil and c==nil then return {kind=kind} end
	return nil
end
local STUDIO_OWNER = 8_000_000_000_000_000
local function ownerId(userId: number, localServer: boolean): number?
	if userId>0 then return userId end
	if localServer and userId>=-100 and userId<=-1 and userId%1==0 then return STUDIO_OWNER-userId end
	return nil
end
local function rawId(owner: number, localServer: boolean): number
	return if localServer and owner>STUDIO_OWNER and owner<=STUDIO_OWNER+100 then STUDIO_OWNER-owner else owner
end
return table.freeze({ ownerId=ownerId,rawId=rawId,decode = decode, finite = finite })
