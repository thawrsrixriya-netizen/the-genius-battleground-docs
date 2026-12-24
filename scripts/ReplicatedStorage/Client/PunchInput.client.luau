--!strict
-- Sends punch presses to the server, again and again while the button is held, stops the player from jumping meanwhile,
-- and shows the on-screen punch button on touch devices.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CombatConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CombatConfig"))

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

local JUMP_GRACE = 0.1 -- seconds Humanoid.Jump may be false while jump still counts as held
local jumpSeenAt = 0
local lockedHumanoid: Humanoid? = nil -- the humanoid that cannot jump right now

-- The player cannot jump while the punch button is held. This turns the Jumping state off instead of changing JumpHeight,
-- because Stun saves and restores JumpHeight.
local function updateJump()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	-- The default controls keep Humanoid.Jump true while jump is held, on every device, even when the player cannot jump.
	-- It drops to false for a few frames at each take-off and landing, so the last time it was true is what counts.
	if humanoid and humanoid.Jump then
		jumpSeenAt = os.clock()
	end

	-- Nor while using a skill
	local isUsingSkill = character ~= nil and character:GetAttribute("UsingSkill") ~= nil
	local toLock = if punchAction:GetState() or isUsingSkill then humanoid else nil
	if toLock ~= lockedHumanoid then
		if lockedHumanoid then
			lockedHumanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
		end
		if toLock then
			toLock:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
		end
		lockedHumanoid = toLock
	end
end

RunService.Heartbeat:Connect(updateJump)

local function isJumpHeld(): boolean
	return os.clock() - jumpSeenAt <= JUMP_GRACE
end

local holdId = 0 -- counts presses, so an old hold never runs next to a newer one

-- Holding works like clicking fast: the server ignores presses that come too early
punchAction.Pressed:Connect(function()
	updateJump() -- at once, not a frame later
	holdId += 1
	local thisHold = holdId
	local pressedAt = os.clock()
	repeat
		-- Holding punch and jump together makes the last punch an uppercut
		local holdsPunch = os.clock() - pressedAt >= CombatConfig.Punch.Uppercut.HoldTime
		punchRemote:FireServer(isInAir(), holdsPunch and isJumpHeld())
		task.wait(CombatConfig.Punch.HoldRepeat)
	until holdId ~= thisHold or not punchAction:GetState()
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
