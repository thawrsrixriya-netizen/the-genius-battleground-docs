--!strict
-- The lightning of the slam: ragged bolts trail behind the right hand while it comes down for the attack, and small lightning
-- flickers around them. It is gone before the landing. Where the hand lands, a few small rocks scatter (Effects.SlamLanding).
-- Looks only. The server fires SlamSwipe when a player starts a slam, hit or miss.
-- What it looks like is in ReplicatedStorage.Effects.SlamSwipe: the parts, the light and the attributes there.
-- An attacker in lightning mode (character attribute Mode) has a stronger one: ReplicatedStorage.Effects.SlamSwipeLightning
-- replaces these values, and what is missing there comes from SlamSwipe.
-- The movement of the body is in SlamPose, the drawing in HandLightning. Rocks and dust where the target lands are in GroundImpact.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local HandLightning = require(ReplicatedStorage:WaitForChild("Client"):WaitForChild("HandLightning"))
local SlamPose = require(ReplicatedStorage:WaitForChild("Client"):WaitForChild("SlamPose"))
local effect = ReplicatedStorage:WaitForChild("Effects"):WaitForChild("SlamSwipe")
local lightningEffect = ReplicatedStorage:WaitForChild("Effects"):WaitForChild("SlamSwipeLightning")
local scatterRocks = ReplicatedStorage:WaitForChild("Client"):WaitForChild("GroundImpact"):WaitForChild("PlayAt") :: BindableEvent
local slamRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("SlamSwipe") :: RemoteEvent

local MAX_DISTANCE = 200 -- studs from the camera; farther slams are not drawn
local HAND = 0.9 -- studs from the middle of the arm to the hand
local HAND_DOWN = 0.08 -- seconds from the start of the landing pose until the hand is on the ground
local DRAW_DELAY = 0.05 -- seconds from the start until the hand draws

local landings: { { slam: SlamPose.Slam, arm: BasePart } } = {} -- slams whose hand is not on the ground yet

local function startLightning(slam: SlamPose.Slam, arm: BasePart)
	local attackAngle = effect:GetAttribute("AttackAngle")
	local endAngle = math.rad(if type(attackAngle) == "number" then attackAngle else 200)
	HandLightning.Start({
		Name = "Slam",
		Arm = arm,
		Root = slam.root,
		Settings = if slam.character:GetAttribute("Mode") == "Lightning" then lightningEffect else effect,
		Fallback = effect,
		GetPhase = function(now: number): HandLightning.Phase
			if slam.turned >= endAngle or slam.crouchedAt or slam.isOver or slam.cancelledAt then
				return "After"
			end
			return if now - slam.startedAt > DRAW_DELAY then "Draw" else "Before"
		end,
		GetCutAt = function(): number?
			return slam.crouchedAt
		end,
	})
end

RunService.PreRender:Connect(function()
	local now = os.clock()
	for index = #landings, 1, -1 do
		local slam, arm = landings[index].slam, landings[index].arm
		local crouchedAt = slam.crouchedAt
		if slam.isOver or slam.cancelledAt or not arm:IsDescendantOf(Workspace) then
			table.remove(landings, index)
		elseif crouchedAt and now - crouchedAt >= HAND_DOWN then
			table.remove(landings, index)
			scatterRocks:Fire("SlamLanding", arm.CFrame * Vector3.new(0, -HAND, 0))
		end
	end
end)

slamRemote.OnClientEvent:Connect(function(character: Model?)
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
	local slam = SlamPose.Start(character)
	if slam and arm and arm:IsA("BasePart") then
		table.insert(landings, { slam = slam, arm = arm })
		startLightning(slam, arm)
	end
end)
