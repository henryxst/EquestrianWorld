--!strict

local RunService = game:GetService("RunService")
if not RunService:IsStudio() then return end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Context = game:GetService("ContextActionService")
local Input = game:GetService("UserInputService")
local player = Players.LocalPlayer
local remote = ReplicatedStorage:FindFirstChild("ControleMontariaTeste")
if not remote or not remote:IsA("RemoteEvent") then return end

local limits = {
	[Enum.KeyCode.One]=1, [Enum.KeyCode.Two]=2, [Enum.KeyCode.Three]=3, [Enum.KeyCode.Four]=4,
}
local held: { [Enum.KeyCode]: boolean } = {}
local function isRiding(): boolean
	local character = player.Character
	local human = character and character:FindFirstChildOfClass("Humanoid")
	local seat = human and human.SeatPart
	return seat ~= nil and seat.Name == "AssentoDaSela"
		and seat.Parent ~= nil and seat.Parent.Name == "CavaloMontariaTeste"
end

local last = 0
RunService.Heartbeat:Connect(function()
	local riding = isRiding()
	if not riding or Input:GetFocusedTextBox() then
		table.clear(held)
		return
	end
	local now = os.clock()
	if now - last < 0.10 then return end
	last = now
	local forward = (if held[Enum.KeyCode.W] then 1 else 0) - (if held[Enum.KeyCode.S] then 1 else 0)
	local turn = (if held[Enum.KeyCode.D] then 1 else 0) - (if held[Enum.KeyCode.A] then 1 else 0)
	remote:FireServer("mover", forward, turn)
end)
Input.WindowFocusReleased:Connect(function() table.clear(held) end)

Context:BindAction("EquestrianMontariaTeste", function(_, state, input)
	if not isRiding() or Input:GetFocusedTextBox() then return Enum.ContextActionResult.Pass end
	if input.KeyCode == Enum.KeyCode.X then
		if state == Enum.UserInputState.Begin then remote:FireServer("sair") end
	elseif limits[input.KeyCode] then
		if state == Enum.UserInputState.Begin then remote:FireServer("limite", limits[input.KeyCode]) end
	else
		held[input.KeyCode] = state == Enum.UserInputState.Begin or state == Enum.UserInputState.Change
	end
	return Enum.ContextActionResult.Sink
end, false, Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D, Enum.KeyCode.X,
	Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four)
