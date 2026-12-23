--!strict
-- Sends punch presses to the server and shows the on-screen punch button on touch devices.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local punchAction = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("CombatContext"):WaitForChild("Punch") :: InputAction
local punchRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Punch") :: RemoteEvent

punchAction.Pressed:Connect(function()
	punchRemote:FireServer()
end)

local playerGui = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
local button = playerGui:WaitForChild("CombatGui"):WaitForChild("PunchButton") :: TextButton

-- The binding must point at this player's own copy of the button, not the one in StarterGui
local touchBinding = punchAction:WaitForChild("Touch") :: InputBinding
touchBinding.UIButton = button

local function updateButton()
	button.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateButton)
updateButton()
