--!strict
-- Tells the server while the block button is held and shows the on-screen block button on touch devices.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local blockAction = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("CombatContext"):WaitForChild("Block") :: InputAction
local blockRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Block") :: RemoteEvent

blockAction.Pressed:Connect(function()
	blockRemote:FireServer(true)
end)
blockAction.Released:Connect(function()
	blockRemote:FireServer(false)
end)

local playerGui = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
local button = playerGui:WaitForChild("CombatGui"):WaitForChild("BlockButton") :: TextButton

-- The binding must point at this player's own copy of the button, not the one in StarterGui
local touchBinding = blockAction:WaitForChild("Touch") :: InputBinding
touchBinding.UIButton = button

local function updateButton()
	button.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateButton)
updateButton()
