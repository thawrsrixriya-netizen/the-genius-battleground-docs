--!strict
-- The lightning while lightning mode turns on (R): ragged bolts follow both hands as the arms open, and small and long lightning
-- flickers around them until the body comes down. Where the hand lands, a few small rocks scatter (Effects.ModeLanding).
-- Looks only. The movement of the body is in ModePose, the drawing in HandLightning, the electricity on the limbs in LightningLimbs.
-- What it looks like is in ReplicatedStorage.Effects.ModeStart: the parts, the light and the attributes there.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local HandLightning = require(ReplicatedStorage:WaitForChild("Client"):WaitForChild("HandLightning"))
local ModePose = require(ReplicatedStorage:WaitForChild("Client"):WaitForChild("ModePose"))
local effect = ReplicatedStorage:WaitForChild("Effects"):WaitForChild("ModeStart")
local scatterRocks = ReplicatedStorage:WaitForChild("Client"):WaitForChild("GroundImpact"):WaitForChild("PlayAt") :: BindableEvent

local MAX_DISTANCE = 150 -- studs from the camera; farther ones are not drawn
local HAND = 0.9 -- studs from the middle of the arm to the hand
local ARMS = { "Left Arm", "Right Arm" }

type Drawn = { hasLightning: boolean, hasLanded: boolean }
local drawn: { [ModePose.Start]: Drawn } = {}

local function startLightning(start: ModePose.Start)
	for _, name in ARMS do
		local arm = start.character:FindFirstChild(name)
		if arm and arm:IsA("BasePart") then
			HandLightning.Start({
				Name = "ModeStart",
				Arm = arm,
				Root = start.root,
				Settings = effect,
				Fallback = effect,
				GetPhase = function(now: number): HandLightning.Phase
					local fallAt = effect:GetAttribute("FallAt")
					local isDown = ModePose.GetProgress(start, now) >= (if type(fallAt) == "number" then fallAt else 0.62)
					return if isDown or start.downAt or start.cancelledAt or start.isOver then "After" else "Draw"
				end,
				GetCutAt = function(): number?
					return start.cancelledAt
				end,
			})
		end
	end
end

RunService.PreRender:Connect(function()
	local now = os.clock()
	local camera = Workspace.CurrentCamera
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local start = character and ModePose.Get(character)
		if not character or not start or not camera or (camera.CFrame.Position - start.root.Position).Magnitude > MAX_DISTANCE then
			continue
		end
		local entry = drawn[start]
		if not entry then
			entry = { hasLightning = false, hasLanded = false }
			drawn[start] = entry
		end
		if not entry.hasLightning and ModePose.IsCharged(character) then
			entry.hasLightning = true
			startLightning(start)
		end
		if not entry.hasLanded and not start.cancelledAt and start.downAt and now - start.downAt >= start.downTime * 0.9 then
			entry.hasLanded = true
			local arm = character:FindFirstChild("Right Arm")
			if arm and arm:IsA("BasePart") then
				scatterRocks:Fire("ModeLanding", arm.CFrame * Vector3.new(0, -HAND, 0))
			end
		end
	end
	for start in drawn do
		if start.isOver then
			drawn[start] = nil
		end
	end
end)
