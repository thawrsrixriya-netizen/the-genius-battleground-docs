--!strict
-- Turns this player's camera when a skill turns their character around, so that it looks at the target again.
-- Without this, shift lock would turn the body back to the old direction, and walking forward would lead away from the target.
-- Also keeps the camera on the target while a skill moves the player to and fro too fast to follow.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local cameraRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("TurnCamera") :: RemoteEvent
local focusRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("FocusCamera") :: RemoteEvent
local player = Players.LocalPlayer :: Player

local STEP_NAME = "SkillCamera"
local TURN_TIME = 0.12 -- seconds
local HEAD_HEIGHT = Vector3.new(0, 1.5, 0) -- above the root, where the default camera looks
local GLIDE_RATE = 14 -- per second, how fast the camera closes in on whom it follows. Higher is faster
local GLIDE_BACK_TIME = 0.4 -- seconds to glide back to the player at most

-- The camera follows an invisible part, which glides to the target, stays there and glides back to the player at the end.
focusRemote.OnClientEvent:Connect(function(target: Model?, duration: number)
	local camera = Workspace.CurrentCamera
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not camera or not target or not character or not humanoid or not root then
		return
	end
	local focus = Instance.new("Part")
	focus.Name = "SkillCameraFocus"
	focus.Anchored = true
	focus.CanCollide = false
	focus.CanQuery = false
	focus.CanTouch = false
	focus.Transparency = 1
	focus.Size = Vector3.one
	focus.Position = root.Position + HEAD_HEIGHT
	focus.Parent = Workspace
	camera.CameraSubject = focus

	local skill = character:GetAttribute("UsingSkill")
	local endsAt = os.clock() + duration
	-- Something else, such as a respawn, may take the camera over
	while camera.CameraSubject == focus and root:IsDescendantOf(Workspace) and humanoid.Health > 0 do
		local dt = RunService.PreRender:Wait()
		local now = os.clock()
		if now < endsAt and character:GetAttribute("UsingSkill") ~= skill then
			endsAt = now -- the skill ended early
		end
		local targetRoot = target:FindFirstChild("HumanoidRootPart") :: BasePart?
		local goal = focus.Position
		if now >= endsAt then
			goal = root.Position + HEAD_HEIGHT
			if now >= endsAt + GLIDE_BACK_TIME or (goal - focus.Position).Magnitude < 0.2 then
				break
			end
		elseif targetRoot then
			goal = targetRoot.Position + HEAD_HEIGHT
		end
		focus.Position = focus.Position:Lerp(goal, 1 - math.exp(-GLIDE_RATE * dt))
	end
	if camera.CameraSubject == focus then
		camera.CameraSubject = humanoid
	end
	focus:Destroy()
end)

-- direction is where the camera should look, seen from above. Its height and zoom stay as they are.
cameraRemote.OnClientEvent:Connect(function(direction: Vector3)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local _, yaw = camera.CFrame:ToOrientation()
	local wanted = math.atan2(-direction.X, -direction.Z)
	local total = (wanted - yaw + math.pi) % (2 * math.pi) - math.pi
	local done = 0

	RunService:UnbindFromRenderStep(STEP_NAME)
	-- Before ShiftLock and the default camera script, which both start from where the camera looks.
	-- Only the difference is added, so the player can still move the mouse meanwhile
	RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Camera.Value - 2, function(dt: number)
		local step = math.clamp(total * dt / TURN_TIME, -math.abs(total - done), math.abs(total - done))
		done += step
		local focus = camera.Focus.Position
		camera.CFrame = CFrame.new(focus) * CFrame.Angles(0, step, 0) * CFrame.new(-focus) * camera.CFrame
		if math.abs(total - done) < 0.001 then
			RunService:UnbindFromRenderStep(STEP_NAME)
		end
	end)
end)
