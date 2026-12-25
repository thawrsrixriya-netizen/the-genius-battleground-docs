--!strict
-- The lightning of the uppercut: ragged bolts trail behind the right hand while the attacker turns and swipes upwards.
-- It fades as soon as the hand is up. Looks only. The server fires UppercutSwipe when an uppercut starts, hit or miss.
-- What it looks like is in ReplicatedStorage.Effects.UppercutSwipe: the parts, the light and the attributes there.
-- An attacker in lightning mode (character attribute Mode) has a stronger one: ReplicatedStorage.Effects.UppercutSwipeLightning
-- replaces these values, and what is missing there comes from UppercutSwipe.
-- The movement of the body is in UppercutPose, the drawing in HandLightning. Rocks and dust where the target lands are in GroundImpact.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local HandLightning = require(ReplicatedStorage:WaitForChild("Client"):WaitForChild("HandLightning"))
local UppercutPose = require(ReplicatedStorage:WaitForChild("Client"):WaitForChild("UppercutPose"))
local effect = ReplicatedStorage:WaitForChild("Effects"):WaitForChild("UppercutSwipe")
local lightningEffect = ReplicatedStorage:WaitForChild("Effects"):WaitForChild("UppercutSwipeLightning")
local uppercutRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("UppercutSwipe") :: RemoteEvent

local MAX_DISTANCE = 200 -- studs from the camera; farther uppercuts are not drawn
local DRAW_DELAY = 0.03 -- seconds from the start until the hand draws
local MAX_TURN = math.rad(15) -- between two corners of a bolt

uppercutRemote.OnClientEvent:Connect(function(character: Model?)
	-- nil when the attacker is not streamed in
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local arm = character and character:FindFirstChild("Right Arm")
	local camera = Workspace.CurrentCamera
	if not character or not root or not root:IsA("BasePart") or not camera or character:GetAttribute("Vanished") then
		return
	end
	if (camera.CFrame.Position - root.Position).Magnitude > MAX_DISTANCE then
		return
	end
	local uppercut = UppercutPose.Start(character)
	if not uppercut or not arm or not arm:IsA("BasePart") then
		return
	end
	HandLightning.Start({
		Name = "Uppercut",
		Arm = arm,
		Root = root,
		Settings = if character:GetAttribute("Mode") == "Lightning" then lightningEffect else effect,
		Fallback = effect,
		GetPhase = function(now: number): HandLightning.Phase
			if uppercut.isOver or uppercut.cancelledAt or now >= uppercut.handUpAt then
				return "After"
			end
			return if now - uppercut.startedAt > DRAW_DELAY then "Draw" else "Before"
		end,
		MaxTurn = MAX_TURN,
	})
end)
