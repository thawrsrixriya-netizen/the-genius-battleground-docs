--!strict
-- Reads the dash button, moves this player's own character and tells the server which way it dashed.
-- The server checks the cooldown again and decides every hit (see ServerScriptService.Combat.DashServer).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local CombatConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CombatConfig"))

local config = CombatConfig.Dash
local dashAction = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("CombatContext"):WaitForChild("Dash") :: InputAction
local dashRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Dash") :: RemoteEvent
local poseRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DashPose") :: UnreliableRemoteEvent
local animations = ReplicatedStorage:WaitForChild("Animations"):WaitForChild("Dash")
local player = Players.LocalPlayer :: Player

local POSE_INTERVAL = 1 / 60 -- seconds between position reports
local STOP_MARGIN = 1 -- studs; the lunge stops this much deeper than the hitbox reaches, so the server also sees a hit

type Direction = "Forward" | "Back" | "Left" | "Right"

-- Travel direction, relative to where the character faces
local OFFSETS: { [Direction]: Vector3 } = {
	Forward = -Vector3.zAxis,
	Back = Vector3.zAxis,
	Left = -Vector3.xAxis,
	Right = Vector3.xAxis,
}

local isDashing = false
local mainReadyAt = 0
local sideReadyAt = 0
local reportUntil = 0
local lastReportAt = 0

local function getCameraYaw(): number
	local _, yaw = (Workspace.CurrentCamera :: Camera).CFrame:ToOrientation()
	return yaw
end

local function canAct(character: Model, humanoid: Humanoid): boolean
	return character:IsDescendantOf(Workspace)
		and humanoid.Health > 0
		and character:GetAttribute("Stunned") ~= true
		and character:GetAttribute("KnockedDown") ~= true
end

-- Uses the movement input (keys, thumbstick or touch) as seen from the camera. No input means forward.
local function pickDirection(humanoid: Humanoid): Direction
	local move = CFrame.fromOrientation(0, getCameraYaw(), 0):VectorToObjectSpace(humanoid.MoveDirection)
	if move.Magnitude < 0.1 then
		return "Forward"
	end
	-- A diagonal counts as sideways
	if math.abs(move.X) >= math.abs(move.Z) - 0.01 then
		return if move.X < 0 then "Left" else "Right"
	end
	return if move.Z < 0 then "Forward" else "Back"
end

-- Plays ReplicatedStorage.Animations.Dash.<name>. Does nothing while its AnimationId is empty.
local function playAnimation(character: Model, name: string, looped: boolean): AnimationTrack?
	local animation = animations:FindFirstChild(name) :: Animation?
	local animator = character:FindFirstChild("Animator", true) :: Animator?
	if not animation or animation.AnimationId == "" or not animator then
		return nil
	end
	local track = animator:LoadAnimation(animation)
	track.Priority = Enum.AnimationPriority.Action
	track.Looped = looped
	track.Ended:Once(function()
		track:Destroy()
	end)
	track:Play()
	return track
end

-- True when someone who can be hit is close enough in front to end the lunge. Only stops the movement.
local function isTouchingTarget(character: Model, root: BasePart): boolean
	local size = config.HitboxSize - Vector3.new(0, 0, STOP_MARGIN)
	local cframe = root.CFrame * CFrame.new(0, 0, STOP_MARGIN / 2 - config.HitboxDistance)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	for _, part in Workspace:GetPartBoundsInBox(cframe, size, params) do
		local other = part:FindFirstAncestorOfClass("Model")
		local humanoid = other and other:FindFirstChildOfClass("Humanoid")
		if other and humanoid and humanoid.Health > 0 and other:GetAttribute("KnockedDown") ~= true then
			return true
		end
	end
	return false
end

-- Moves the character until the distance is covered. Turning the camera turns the character and bends the path.
local function move(character: Model, humanoid: Humanoid, root: BasePart, direction: Direction)
	local settings = config[direction]
	local speed = settings.Distance / settings.Duration
	local turnRate = math.rad(settings.TurnRate)
	local remaining = settings.Distance
	local yaw = getCameraYaw()

	local attachment = Instance.new("Attachment")
	attachment.Name = "DashAttachment"
	attachment.Parent = root

	-- Horizontal plane only, so gravity and slopes still work
	local push = Instance.new("LinearVelocity")
	push.Attachment0 = attachment
	push.RelativeTo = Enum.ActuatorRelativeTo.World
	push.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	push.PrimaryTangentAxis = Vector3.xAxis
	push.SecondaryTangentAxis = Vector3.zAxis
	push.ForceLimitsEnabled = false
	push.Parent = attachment

	local turn = Instance.new("AlignOrientation")
	turn.Mode = Enum.OrientationAlignmentMode.OneAttachment
	turn.Attachment0 = attachment
	turn.RigidityEnabled = true
	turn.CFrame = CFrame.fromOrientation(0, yaw, 0)
	turn.Parent = attachment

	humanoid.AutoRotate = false
	local track = playAnimation(character, direction, true)
	local touched = false

	while remaining > 0 and canAct(character, humanoid) do
		if direction == "Forward" and isTouchingTarget(character, root) then
			touched = true
			break
		end
		local difference = (getCameraYaw() - yaw + math.pi) % (2 * math.pi) - math.pi
		local dt = RunService.PreSimulation:Wait()
		yaw += math.clamp(difference, -turnRate * dt, turnRate * dt)

		local facing = CFrame.fromOrientation(0, yaw, 0)
		local step = math.min(speed * dt, remaining)
		local velocity = facing:VectorToWorldSpace(OFFSETS[direction]) * (step / dt)
		remaining -= step
		turn.CFrame = facing
		push.PlaneVelocity = Vector2.new(velocity.X, velocity.Z)
	end
	-- Let the last step be simulated before letting go
	if remaining <= 0 then
		RunService.PostSimulation:Wait()
	end

	attachment:Destroy()
	humanoid.AutoRotate = true
	if track then
		track:Stop()
	end
	-- Do not touch the velocity after being hit: it would eat the knockback
	if canAct(character, humanoid) then
		root.AssemblyLinearVelocity *= Vector3.yAxis
		if touched then
			playAnimation(character, "ForwardHit", false)
		end
	end
end

dashAction.Pressed:Connect(function()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if isDashing or not character or not humanoid or not root or not canAct(character, humanoid) then
		return
	end

	local direction = pickDirection(humanoid)
	local now = os.clock()
	if direction == "Left" or direction == "Right" then
		if now < sideReadyAt then
			return
		end
		sideReadyAt = now + config.SideCooldown
	else
		if now < mainReadyAt then
			return
		end
		mainReadyAt = now + config.MainCooldown
	end

	isDashing = true
	dashRemote:FireServer(direction)
	reportUntil = now + config[direction].Duration + config.PoseTail
	move(character, humanoid, root, direction)
	isDashing = false
end)

-- During and just after a dash, tells the server where this character really is, so hitboxes do not trail behind.
-- The server only accepts a position close to the one it sees itself.
RunService.PostSimulation:Connect(function()
	local now = os.clock()
	if now > reportUntil or now - lastReportAt < POSE_INTERVAL * 0.9 then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		lastReportAt = now
		poseRemote:FireServer(root.CFrame)
	end
end)

local button = player:WaitForChild("PlayerGui"):WaitForChild("CombatGui"):WaitForChild("DashButton") :: TextButton

-- The binding must point at this player's own copy of the button, not the one in StarterGui
local touchBinding = dashAction:WaitForChild("Touch") :: InputBinding
touchBinding.UIButton = button

local function updateButton()
	button.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateButton)
updateButton()
