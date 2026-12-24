--!strict
-- Sends punch presses to the server and shows the on-screen punch button on touch devices.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local punchAction = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("CombatContext"):WaitForChild("Punch") :: InputAction
local punchRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Punch") :: RemoteEvent

local player = Players.LocalPlayer :: Player

-- The last punch of the chain becomes a slam in the air. The server checks this again.
local function isInAir(): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local state = humanoid and humanoid:GetState()
	return state == Enum.HumanoidStateType.Jumping or state == Enum.HumanoidStateType.Freefall
end

punchAction.Pressed:Connect(function()
	punchRemote:FireServer(isInAir())
end)

local playerGui = player:WaitForChild("PlayerGui")
local button = playerGui:WaitForChild("CombatGui"):WaitForChild("PunchButton") :: TextButton

-- The binding must point at this player's own copy of the button, not the one in StarterGui
local touchBinding = punchAction:WaitForChild("Touch") :: InputBinding
touchBinding.UIButton = button

local function updateButton()
	button.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateButton)
updateButton()
