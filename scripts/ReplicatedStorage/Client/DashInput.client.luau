--!strict
-- Reads the dash button, moves this player's own character and tells the server which way it dashed.
-- The server checks the cooldown again and decides every hit (see ServerScriptService.Combat.DashServer).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local CombatConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CombatConfig"))
local PassThrough = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PassThrough"))

local config = CombatConfig.Dash
local modeConfig = CombatConfig.Skills.LightningMode
local dashAction = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("CombatContext"):WaitForChild("Dash") :: InputAction
local blockAction = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("CombatContext"):WaitForChild("Block") :: InputAction
local dashRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Dash") :: RemoteEvent
local escapeRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("EscapeDash") :: RemoteEvent
local poseRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DashPose") :: UnreliableRemoteEvent
local backhandRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Backhand") :: RemoteEvent
local backhandSettings = ReplicatedStorage:WaitForChild("Effects"):WaitForChild("Backhand")
local animations = ReplicatedStorage:WaitForChild("Animations"):WaitForChild("Dash")
local player = Players.LocalPlayer :: Player

local POSE_INTERVAL = 1 / 60 -- seconds between position reports
local CATCH_HEIGHT = 5 -- studs; a target farther above or below is ignored
local MISS_STUN_WAIT = 0.5 -- seconds to wait for the server's answer after a missed forward dash
local STAND_WAIT = 0.5 -- seconds to wait until this character is on its feet after the server allows an escape dash
local MIN_BRAKE_SPEED = 8 -- studs per second, so braking always ends
local HIT_REACH = 1 -- studs before the place where the attacker stops at which the server's hitbox already touches the target

type Direction = "Forward" | "Back" | "Left" | "Right"

-- Travel direction, relative to where the character faces
local OFFSETS: { [Direction]: Vector3 } = {
	Forward = -Vector3.zAxis,
	Back = Vector3.zAxis,
	Left = -Vector3.xAxis,
	Right = Vector3.xAxis,
}

-- SpeedMultiplier: how much sooner than usual a forward dash may hit; Duration already includes it
type DashSettings = { Distance: number, Duration: number, TurnRate: number, SpeedMultiplier: number? }

local isDashing = false
local mainReadyAt = 0
local sideReadyAt = 0
local lightningReadyAt = 0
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
		and character:GetAttribute("UsingSkill") == nil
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

-- Finds the nearest target in front of the forward dash. Returns its root and how far to slide before stopping.
-- Only moves this character: the server decides the hit.
local function findTarget(character: Model, root: BasePart, facing: CFrame, remaining: number): (BasePart?, number)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }

	local nearest: BasePart? = nil
	local nearestAhead = config.CatchDistance
	local slide = 0
	-- The extra studs make sure the target's body is found when only its centre is in range
	for _, part in Workspace:GetPartBoundsInRadius(root.Position, config.CatchDistance + CATCH_HEIGHT, params) do
		local other = part:FindFirstAncestorOfClass("Model")
		local humanoid = other and other:FindFirstChildOfClass("Humanoid")
		local otherRoot = other and other:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not other or not humanoid or not otherRoot then
			continue
		end
		if humanoid.Health <= 0 or other:GetAttribute("KnockedDown") == true or other:GetAttribute("Grabbed") == true then
			continue
		end
		if other:GetAttribute("Vanished") == true then
			continue
		end

		local offset = facing:VectorToObjectSpace(otherRoot.Position - root.Position)
		local ahead, side = -offset.Z, math.abs(offset.X)
		if ahead < 0 or ahead > nearestAhead or side > config.CatchSide or math.abs(offset.Y) > CATCH_HEIGHT then
			continue
		end
		-- Stop where the distance to the target is StopDistance. Passing at the side, that is right beside it.
		local stopAhead = math.sqrt(math.max(config.StopDistance ^ 2 - side ^ 2, 0))
		local needed = math.max(ahead - stopAhead, 0)
		-- Out of reach: the dash would end before the target
		if needed <= remaining then
			nearest, nearestAhead, slide = otherRoot, ahead, needed
		end
	end
	return nearest, slide
end

-- Remembers who stands close when the dash starts.
local function getCloseTargets(character: Model, root: BasePart): { [BasePart]: boolean }
	local close: { [BasePart]: boolean } = {}
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	for _, part in Workspace:GetPartBoundsInRadius(root.Position, config.CloseDistance, params) do
		local other = part:FindFirstAncestorOfClass("Model")
		local otherRoot = other and other:FindFirstChild("HumanoidRootPart") :: BasePart?
		if other and otherRoot and other:FindFirstChildOfClass("Humanoid") then
			local offset = (otherRoot.Position - root.Position) * Vector3.new(1, 0, 1)
			if offset.Magnitude <= config.CloseDistance then
				close[otherRoot] = true
			end
		end
	end
	return close
end

-- Slows down along the dash path until the slide is covered, while the body turns to the target by itself.
local function brake(
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	target: BasePart,
	slide: number,
	speed: number,
	yaw: number,
	punchAt: number,
	push: LinearVelocity,
	turn: AlignOrientation,
	reveal: ((secondsToHit: number) -> ())?
)
	local heading = CFrame.fromOrientation(0, yaw, 0).LookVector
	local turnRate = math.rad(config.Forward.TurnRate)
	local remaining = slide
	local holdUntil = math.huge

	while os.clock() < holdUntil and canAct(character, humanoid) do
		local dt = RunService.PreSimulation:Wait()

		local toTarget = target.Position - root.Position
		if Vector2.new(toTarget.X, toTarget.Z).Magnitude > 0.1 then
			local wanted = math.atan2(-toTarget.X, -toTarget.Z)
			local difference = (wanted - yaw + math.pi) % (2 * math.pi) - math.pi
			yaw += math.clamp(difference, -turnRate * dt, turnRate * dt)
			turn.CFrame = CFrame.fromOrientation(0, yaw, 0)
		end

		if reveal then
			-- Braking takes the square root of the way that is left, so this is the time until the hitbox touches the target
			local shareLeft = if slide > 0 then math.sqrt(remaining / slide) - math.sqrt(math.min(HIT_REACH / slide, 1)) else 0
			reveal(math.max(2 * slide / speed * shareLeft, punchAt - os.clock()))
		end

		local step = 0
		if remaining > 0 then
			local current = math.max(speed * math.sqrt(remaining / slide), MIN_BRAKE_SPEED)
			step = math.min(current * dt, remaining)
			remaining -= step
		elseif holdUntil == math.huge then
			-- From a short distance the attacker arrives before the punch is allowed, so it waits in front of the target
			holdUntil = math.max(os.clock(), punchAt) + config.FaceHoldTime
		end
		local velocity = heading * (step / dt)
		push.PlaneVelocity = Vector2.new(velocity.X, velocity.Z)
	end
end

-- Moves the character until the distance is covered. Turning the camera turns the character and bends the path.
-- Returns true when a forward dash locked on to a target or hit someone. An escape dash only moves: no lock, no punch.
-- reveal, only for a forward dash in lightning mode: told again and again how long it is until the hit or the end of the dash.
local function move(
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	direction: Direction,
	settings: DashSettings,
	isEscape: boolean,
	reveal: ((secondsToHit: number) -> ())?
): boolean
	local isForward = direction == "Forward" and not isEscape
	-- Full speed, chosen so that the dash takes Duration even though a forward dash slows down at the end
	local slowDistance = if isForward then config.SlowDistance else 0
	local fullSpeed = (settings.Distance - slowDistance + 2 * slowDistance / (1 + config.EndSpeed)) / settings.Duration
	local speed = fullSpeed
	local hitDelay = config.ForwardHitDelay / (settings.SpeedMultiplier or 1)
	local launchDelay = config.LaunchDelay / (settings.SpeedMultiplier or 1)
	local turnRate = math.rad(settings.TurnRate)
	local remaining = settings.Distance
	local startedAt = os.clock()
	local yaw = getCameraYaw()

	local attachment = Instance.new("Attachment")
	attachment.Name = "DashAttachment"
	attachment:SetAttribute("Direction", if isEscape then "Escape" else direction) -- for DashBlend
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
	local target: BasePart? = nil
	local slide = 0
	local wasLunging, hasHit, hasPunched = false, false, false
	local close: { [BasePart]: boolean } = if isForward then getCloseTargets(character, root) else {}
	-- Targets in the way are handled by findTarget, so nobody has to block the body itself
	local endPassThrough = if isForward then PassThrough.Start(character, settings.Distance) else nil

	while remaining > 0 and canAct(character, humanoid) do
		local maxStep = math.huge
		if isForward then
			local found, distance = findTarget(character, root, CFrame.fromOrientation(0, yaw, 0), remaining)
			local isLunging = character:GetAttribute("Dashing") == "Forward"
			if wasLunging and not isLunging then
				-- The server ends the forward dash early only when the punch has hit
				hasHit = true
				break
			end
			wasLunging = isLunging

			if found and close[found] then
				-- No lock: its body only blocks the way, and the player can steer past it
				maxStep = distance
				if not hasPunched and os.clock() - startedAt >= hitDelay then
					hasPunched = true
					if track then
						track:Stop()
						track = nil
					end
					playAnimation(character, "ForwardHit", false)
				end
			elseif found then
				target, slide = found, distance
				break
			end
			if remaining < slowDistance then
				local share = config.EndSpeed ^ 2 + (1 - config.EndSpeed ^ 2) * remaining / slowDistance
				speed = fullSpeed * math.sqrt(share)
			end
			if reveal then
				local secondsLeft = remaining / speed
				if found then
					-- A target that was close at the start: the body stops at it, and the punch comes at LaunchDelay
					local arrival = math.max(distance - HIT_REACH, 0) / speed
					secondsLeft = math.min(secondsLeft, math.max(arrival, startedAt + launchDelay - os.clock()))
				end
				reveal(secondsLeft)
			end
		end
		local difference = (getCameraYaw() - yaw + math.pi) % (2 * math.pi) - math.pi
		local dt = RunService.PreSimulation:Wait()
		yaw += math.clamp(difference, -turnRate * dt, turnRate * dt)

		local facing = CFrame.fromOrientation(0, yaw, 0)
		local step = math.min(speed * dt, remaining)
		local velocity = facing:VectorToWorldSpace(OFFSETS[direction]) * (math.min(step, maxStep) / dt)
		remaining -= step
		turn.CFrame = facing
		push.PlaneVelocity = Vector2.new(velocity.X, velocity.Z)
	end
	if target then
		if track then
			track:Stop()
			track = nil
		end
		playAnimation(character, "ForwardHit", false)
		brake(character, humanoid, root, target, slide, speed, yaw, startedAt + hitDelay, push, turn, reveal)
	elseif remaining <= 0 then
		-- Let the last step be simulated before letting go
		RunService.PostSimulation:Wait()
	end
	-- The hit can come earlier than expected
	if reveal and (target or hasHit) then
		reveal(0)
	end

	attachment:Destroy()
	if endPassThrough then
		endPassThrough()
	end
	humanoid.AutoRotate = true
	if track then
		track:Stop()
	end
	-- Do not touch the velocity after being hit: it would eat the knockback
	if canAct(character, humanoid) then
		root.AssemblyLinearVelocity *= Vector3.yAxis
	end
	return target ~= nil or hasHit
end

-- After a miss the server stuns this player. Until that arrives, no other dash may start.
local function waitForMissStun(character: Model, humanoid: Humanoid)
	local giveUpAt = os.clock() + MISS_STUN_WAIT
	while os.clock() < giveUpAt and canAct(character, humanoid) do
		task.wait()
	end
end

-- For the cooldown display (DashCooldownHud). The direction is set first, because the display reacts to ReadyAt.
local function publishCooldown(id: string, direction: Direction, cooldown: number)
	player:SetAttribute(id .. "Direction", direction)
	player:SetAttribute(id .. "ReadyAt", Workspace:GetServerTimeNow() + cooldown)
end

-- A side or back dash of the lightning mode: farther, faster and invisible. The server counts them and starts no cooldown.
local function lightningDash(character: Model, humanoid: Humanoid, root: BasePart, direction: Direction)
	local now = os.clock()
	if now < lightningReadyAt then
		return
	end
	lightningReadyAt = now + modeConfig.DashInterval
	local normal = config[direction]
	local settings = {
		Distance = normal.Distance * modeConfig.DashDistanceMultiplier,
		Duration = normal.Duration * modeConfig.DashDistanceMultiplier / modeConfig.DashSpeedMultiplier,
		TurnRate = normal.TurnRate,
	}
	isDashing = true
	dashRemote:FireServer(direction, true)
	player:SetAttribute("LightningDashAt", now) -- for RunInput
	player:SetAttribute("Vanishing", true) -- for VanishEffect
	reportUntil = now + settings.Duration + config.PoseTail
	move(character, humanoid, root, direction, settings, false)
	player:SetAttribute("Vanishing", nil)
	isDashing = false
end

-- A forward dash in lightning mode: faster, and it looks like a lightning dash. The body comes back just
-- before the hit, or before the end of a miss, with a backhand (BackhandEffect).
local function hiddenForwardDash(character: Model, humanoid: Humanoid, root: BasePart): boolean
	local revealTime: unknown = backhandSettings:GetAttribute("RevealTime")
	local lead = if type(revealTime) == "number" then revealTime else 0.08
	local isShown = false
	local function reveal(secondsToHit: number)
		if isShown or secondsToHit > lead then
			return
		end
		isShown = true
		player:SetAttribute("Vanishing", nil)
		player:SetAttribute("BackhandAt", os.clock()) -- for BackhandEffect
		backhandRemote:FireServer() -- for the other players
	end
	local settings = {
		Distance = config.Forward.Distance,
		Duration = config.Forward.Duration / modeConfig.ForwardDashSpeedMultiplier,
		TurnRate = config.Forward.TurnRate,
		SpeedMultiplier = modeConfig.ForwardDashSpeedMultiplier,
	}
	player:SetAttribute("LightningDashAt", os.clock())
	player:SetAttribute("Vanishing", true) -- for VanishEffect and LightningDashEffect
	local caught = move(character, humanoid, root, "Forward", settings, false, reveal)
	player:SetAttribute("Vanishing", nil)
	return caught
end

dashAction.Pressed:Connect(function()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if isDashing or not character or not humanoid or not root then
		return
	end
	-- Lying knocked down: ask for an escape dash. The server knows its cooldown and answers when it is allowed
	if humanoid.Health > 0 and character:GetAttribute("KnockedDown") == true then
		escapeRemote:FireServer(pickDirection(humanoid))
		return
	end
	if not canAct(character, humanoid) then
		return
	end

	-- The block button must be released first. The server refuses a dash from a blocking player
	if blockAction:GetState() == true then
		return
	end

	local direction = pickDirection(humanoid)
	if direction ~= "Forward" and (character:GetAttribute("ModeDashesLeft") :: number? or 0) > 0 then
		lightningDash(character, humanoid, root, direction)
		return
	end
	local now = os.clock()
	if direction == "Left" or direction == "Right" then
		if now < sideReadyAt then
			return
		end
		sideReadyAt = now + config.SideCooldown
		publishCooldown("SideDash", direction, config.SideCooldown)
	else
		if now < mainReadyAt then
			return
		end
		mainReadyAt = now + config.MainCooldown
		publishCooldown("MainDash", direction, config.MainCooldown)
	end

	local isLightning = direction == "Forward" and character:GetAttribute("Mode") == "Lightning"
	isDashing = true
	dashRemote:FireServer(direction, isLightning)
	reportUntil = now + config[direction].Duration + config.PoseTail
	local caught
	if isLightning then
		caught = hiddenForwardDash(character, humanoid, root)
	else
		player:SetAttribute("DashVisible", true) -- for DashEffect
		caught = move(character, humanoid, root, direction, config[direction], false)
		player:SetAttribute("DashVisible", nil)
	end
	if direction == "Forward" and not caught then
		waitForMissStun(character, humanoid)
	end
	isDashing = false
end)

-- The server allowed the escape dash and is putting this character on its feet.
escapeRemote.OnClientEvent:Connect(function(direction: Direction)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if isDashing or not character or not humanoid or not root then
		return
	end
	isDashing = true
	local giveUpAt = os.clock() + STAND_WAIT
	while not canAct(character, humanoid) and os.clock() < giveUpAt do
		task.wait()
	end
	if canAct(character, humanoid) then
		reportUntil = os.clock() + config[direction].Duration + config.PoseTail
		player:SetAttribute("DashVisible", true) -- for DashEffect
		move(character, humanoid, root, direction, config[direction], true)
		player:SetAttribute("DashVisible", nil)
	end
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
