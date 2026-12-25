--!strict
-- The backhand at the end of a forward dash in lightning mode: the right hand sweeps from the left out to the right, with ragged
-- lightning behind it. Looks only: DashInput decides when, the server decides the hit.
-- What it looks like is in ReplicatedStorage.Effects.Backhand: the parts, the light and the attributes there.
-- The movement of the body is in SwipePose, the drawing in HandLightning.
-- With an AnimationId in ReplicatedStorage.Animations.Dash.ForwardHit that animation plays instead of the movement.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local HandLightning = require(ReplicatedStorage:WaitForChild("Client"):WaitForChild("HandLightning"))
local SwipePose = require(ReplicatedStorage:WaitForChild("Client"):WaitForChild("SwipePose"))
local effect = ReplicatedStorage:WaitForChild("Effects"):WaitForChild("Backhand")
local fallback = ReplicatedStorage:WaitForChild("Effects"):WaitForChild("SwipeLightning")
local animation = ReplicatedStorage:WaitForChild("Animations"):WaitForChild("Dash"):WaitForChild("ForwardHit") :: Animation
local backhandRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Backhand") :: RemoteEvent
local localPlayer = Players.LocalPlayer :: Player

local MAX_DISTANCE = 200 -- studs from the camera; farther backhands are not drawn
local MAX_TURN = math.rad(15) -- between two corners of a bolt

local function show(character: Model?)
	-- nil when the attacker is not streamed in
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local arm = character and character:FindFirstChild("Right Arm")
	local camera = Workspace.CurrentCamera
	if not character or not root or not root:IsA("BasePart") or not arm or not arm:IsA("BasePart") or not camera then
		return
	end
	if (camera.CFrame.Position - root.Position).Magnitude > MAX_DISTANCE then
		return
	end
	local swing: SwipePose.Swing? = nil
	if animation.AnimationId == "" then
		-- The dash leaves a deep run behind, so the whole body gets its own pose
		local angle, stance = SwipePose.Read(effect, "Angle", 180), SwipePose.Read(effect, "Stance", 22)
		swing = SwipePose.StartFrom(character, effect, math.rad(angle), true, math.rad(stance))
	end
	local startedAt = os.clock()
	local drawAt = startedAt + SwipePose.GetWindUp(effect) * 0.7
	local endsAt = startedAt + SwipePose.GetSwingEnd(effect)
	HandLightning.Start({
		Name = "Backhand",
		Arm = arm,
		Root = root,
		Settings = effect,
		Fallback = fallback,
		GetPhase = function(now: number): HandLightning.Phase
			if now >= endsAt or swing and swing.cancelledAt then
				return "After"
			end
			return if now >= drawAt then "Draw" else "Before"
		end,
		MaxTurn = MAX_TURN,
	})
end

-- This player: set by DashInput, so it does not wait for the network
localPlayer:GetAttributeChangedSignal("BackhandAt"):Connect(function()
	show(localPlayer.Character)
end)

backhandRemote.OnClientEvent:Connect(show)
