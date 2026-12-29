--!strict
-- Walking, running, stopping, jumping and landing of every player, moved joint by joint on each client. Looks only.
-- The shapes are in MovementPose; the values to change are the attributes in ReplicatedStorage.Effects.Movement.
-- It gives way to attacks, skills, dashes, stuns and every animation above the priority Movement.
-- In every dash but the forward dash it goes on running, hidden below DashPose, so that it is there when that pose fades out.
-- A move with an AnimationId in ReplicatedStorage.Animations.Movement plays that animation instead.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local DashBlend = require(ReplicatedStorage:WaitForChild("Client"):WaitForChild("DashBlend"))
local MovementPose = require(ReplicatedStorage:WaitForChild("Client"):WaitForChild("MovementPose"))
local SwipePose = require(ReplicatedStorage:WaitForChild("Client"):WaitForChild("SwipePose"))
local settings = ReplicatedStorage:WaitForChild("Effects"):WaitForChild("Movement")
local slots = ReplicatedStorage:WaitForChild("Animations"):WaitForChild("Movement")
local localPlayer = Players.LocalPlayer :: Player

local MIN_SPEED = 0.6 -- studs per second; slower counts as standing
local RUN_FROM = 20 -- studs per second from which the slot Run counts instead of Walk
local MAX_RATE = 3 -- cycles per second, for speeds far above running
local DASH_RATE = 2 -- the same during a dash, which is so fast that the legs would only flicker
local VIEW_DISTANCE = 250 -- studs from the camera; farther characters keep the default animation
local GROUND_REACH = 3.9 -- studs below the root in which there is ground. It is 3 on flat ground
local JUMP_SPEED = 20 -- studs per second upwards that counts as a jump at once

-- The character is busy with something that has, or will get, its own animation
local BUSY = { "Grabbed", "Stunned", "Blocking", "Punching", "KnockedDown", "UsingSkill", "Vanished", "SkillPose" }
local JOINTS = { "RootJoint", "Neck", "Left Shoulder", "Right Shoulder", "Left Hip", "Right Hip" }
local STANDING: MovementPose.Pose = { 0, 0, 0, 2, 0, 0, 0, 0, 4, 4, 0 }
local FLOATING: MovementPose.Pose = { 4, 0, 0, 2, 8, -12, -12, 14, 18, 18, 0 }

type Joint = {
	motor: Motor6D,
	c0: CFrame, -- inverse of C0
	c1: CFrame,
	base: CFrame, -- Transform without this script
	written: CFrame?, -- Transform with it, only during the frame
	shown: CFrame, -- last Transform on screen while this script did nothing
}
type Move = "Walk" | "Run" | "Stop" | "Jump"
type State = {
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	joints: { Joint },
	ray: RaycastParams,
	pose: MovementPose.Pose,
	weight: number, -- 0: not shown, 1: only this script
	isFadingIn: boolean,
	phase: number,
	speed: number, -- smoothed
	recent: number, -- highest speed a moment ago
	angle: number, -- radians from the facing to the movement
	backwards: number, -- 0 to 1
	isBackwards: boolean,
	heading: number?, -- direction of the movement in the world
	bank: number,
	stopTime: number?,
	stopSide: number, -- 1: right leg in front
	stopStrength: number,
	stopFrom: MovementPose.Pose,
	offGround: number, -- seconds without ground below
	air: number, -- 0 on the ground, 1 in the air
	airSide: number,
	airScale: number,
	fallSpeed: number,
	landTime: number?,
	landStrength: number,
	slotTrack: AnimationTrack?,
	slotMove: Move?,
	dash: string?, -- the dash in the last frame, see DashBlend.GetDirection
}

local states: { [Player]: State } = {}
-- Reused every frame instead of making new tables
local scratch: MovementPose.Pose = table.clone(STANDING)
local direction: MovementPose.Direction =
	{ angle = 0, turn = 0, head = 0, pocket = CFrame.identity, pocketSwing = 0, pocketPivot = 0 }
local parts: { CFrame } = {}

-- Settings -----------------------------------------------------------------------------------------------------------

type Shapes = {
	gaits: { MovementPose.Gait }, -- slowest first
	brake: { [number]: MovementPose.Pose }, -- 1: right leg in front, -1: left
	settle: { [number]: MovementPose.Pose },
	rise: { [number]: MovementPose.Pose },
	fall: { [number]: MovementPose.Pose },
	land: { [number]: MovementPose.Pose },
	stopDuration: number,
	landDuration: number,
	turnLean: number,
	headFollow: number,
	pocket: CFrame,
	pocketSwing: number,
	pocketPivot: number,
	isEnabled: boolean,
}

local function bothSides(pose: MovementPose.Pose): { [number]: MovementPose.Pose }
	return { [1] = pose, [-1] = MovementPose.Mirror(pose) }
end

local function readNumber(from: Instance, name: string, default: number): number
	local value = from:GetAttribute(name)
	return if type(value) == "number" then value else default
end

local function loadShapes(): Shapes
	local gaits: { MovementPose.Gait } = {}
	for _, name in { "Slow", "Walk", "Run" } do
		table.insert(gaits, MovementPose.Bake(settings:WaitForChild(name)))
	end
	table.sort(gaits, function(a, b)
		return a.speed < b.speed
	end)
	local stop, jump = settings:WaitForChild("Stop"), settings:WaitForChild("Jump")
	local brake, settle = MovementPose.Stop(stop)
	local rise, fall, land = MovementPose.Jump(jump)
	return {
		gaits = gaits,
		brake = bothSides(brake),
		settle = bothSides(settle),
		rise = bothSides(rise),
		fall = bothSides(fall),
		land = bothSides(land),
		stopDuration = math.max(readNumber(stop, "Time", 0.6), 0.05),
		landDuration = math.max(readNumber(jump, "LandTime", 0.28), 0.05),
		turnLean = readNumber(settings, "TurnLean", 8),
		headFollow = math.clamp(readNumber(settings, "HeadFollow", 0.5), 0, 1),
		pocket = MovementPose.Pocket(settings:WaitForChild("Pocket")),
		pocketSwing = readNumber(settings:WaitForChild("Pocket"), "Swing", 0.25),
		pocketPivot = readNumber(settings:WaitForChild("Pocket"), "SwingPivot", 1.2),
		isEnabled = settings:GetAttribute("Enabled") ~= false,
	}
end

local shapes = loadShapes()
local isChanged = false
local function onChanged()
	isChanged = true
end
settings.AttributeChanged:Connect(onChanged)
for _, child in settings:GetChildren() do
	child.AttributeChanged:Connect(onChanged)
end

-- Characters ---------------------------------------------------------------------------------------------------------

local function bind(character: Model): State?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local torso = character:FindFirstChild("Torso")
	if not humanoid or not root or not torso then
		return nil
	end
	local joints: { Joint } = {}
	for i, name in JOINTS do
		local motor = (if i == 1 then root else torso):FindFirstChild(name)
		if not motor or not motor:IsA("Motor6D") then
			return nil
		end
		joints[i] = {
			motor = motor,
			c0 = motor.C0:Inverse(),
			c1 = motor.C1,
			base = motor.Transform,
			written = nil,
			shown = motor.Transform,
		}
	end
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	ray.FilterDescendantsInstances = { character }
	ray.RespectCanCollide = true
	return {
		character = character,
		humanoid = humanoid,
		root = root,
		joints = joints,
		ray = ray,
		pose = table.clone(STANDING),
		weight = 0,
		isFadingIn = true,
		phase = 0,
		speed = 0,
		recent = 0,
		angle = 0,
		backwards = 0,
		isBackwards = false,
		heading = nil,
		bank = 0,
		stopTime = nil,
		stopSide = 1,
		stopStrength = 0,
		stopFrom = table.clone(STANDING),
		offGround = 0,
		air = 0,
		airSide = 1,
		airScale = 1,
		fallSpeed = 0,
		landTime = nil,
		landStrength = 0,
		slotTrack = nil,
		slotMove = nil,
		dash = nil,
	}
end

-- TGBStandingIdle has the pose of the impact and of the way back to standing
local function hasDashPose(dash: string?): boolean
	return dash == "Forward"
end

local function isBusy(state: State): boolean
	local character, humanoid = state.character, state.humanoid
	if humanoid.Health <= 0 or humanoid.Sit or humanoid.PlatformStand or not state.joints[3].motor.Enabled then
		return true
	end
	-- The swipe of a punch lies on top of the walk, so the legs go on
	local isSwiping = SwipePose.IsActive(character)
	for _, name in BUSY do
		if character:GetAttribute(name) and not (isSwiping and name == "Punching") then
			return true
		end
	end
	if hasDashPose(DashBlend.GetDirection(character)) then
		return true
	end
	local humanoidState = humanoid:GetState()
	if humanoidState == Enum.HumanoidStateType.Climbing or humanoidState == Enum.HumanoidStateType.Swimming then
		return true
	end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if animator then
		for _, track in animator:GetPlayingAnimationTracks() do
			local priority = track.Priority
			if
				track ~= state.slotTrack
				and priority ~= Enum.AnimationPriority.Core
				and priority ~= Enum.AnimationPriority.Idle
				and priority ~= Enum.AnimationPriority.Movement
				and track.WeightCurrent > 0.01
			then
				return true
			end
		end
	end
	return false
end

local function wrap(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Share of the way to the target covered in this frame, the same at any frame rate
local function ease(rate: number, dt: number): number
	return 1 - math.exp(-rate * dt)
end

-- Follows the direction and the speed of the movement
local function trackMovement(state: State, speed: number, velocity: Vector3, dt: number)
	state.speed += (speed - state.speed) * ease(14, dt)
	state.recent = math.max(speed, state.recent - 90 * dt)

	local bank = 0
	if speed > 1 then
		local look = state.root.CFrame.LookVector
		local heading = math.atan2(-velocity.X, -velocity.Z)
		local angle = wrap(heading - math.atan2(-look.X, -look.Z))
		if state.weight == 0 then
			state.angle = angle
		end
		state.angle = wrap(state.angle + wrap(angle - state.angle) * ease(12, dt))
		if state.heading then
			local rate = wrap(heading - state.heading) / math.max(dt, 0.001)
			bank = math.clamp(rate / 5, -1, 1) * math.min(speed / 24, 1) * shapes.turnLean
		end
		state.heading = heading
	else
		state.heading = nil
	end
	state.bank += (bank - state.bank) * ease(8, dt)

	-- Moving backwards the hips turn to the opposite side. The two limits keep it from switching to and fro at the side
	state.isBackwards = math.abs(state.angle) > math.rad(if state.isBackwards then 80 else 105)
	state.backwards += ((if state.isBackwards then 1 else 0) - state.backwards) * ease(12, dt)
end

-- Writes the walking or running pose for the current speed into state.pose and moves the cycle on
local function cycle(state: State, speed: number, dt: number)
	local gaits = shapes.gaits
	local index = 1
	while index < #gaits - 1 and state.speed > gaits[index + 1].speed do
		index += 1
	end
	local from, to = gaits[index], gaits[index + 1]
	local alpha = math.clamp((state.speed - from.speed) / math.max(to.speed - from.speed, 0.01), 0, 1)
	local stride = from.stride + (to.stride - from.stride) * alpha
	state.phase = (state.phase + math.min(speed / stride, if state.dash then DASH_RATE else MAX_RATE) * dt) % 1

	MovementPose.Sample(from, state.phase, state.pose)
	if alpha > 0 then
		MovementPose.Sample(to, state.phase, scratch)
		MovementPose.Mix(state.pose, scratch, alpha)
	end
	-- Very slow movement (a thumbstick barely moved) takes smaller steps
	MovementPose.Mix(state.pose, STANDING, 1 - math.clamp(state.speed / 5, 0, 1))
end

local function startStop(state: State)
	state.stopTime = 0
	state.stopSide = if state.pose[MovementPose.LEG_R] > state.pose[MovementPose.LEG_L] then 1 else -1
	state.stopStrength = math.clamp((state.recent - 4) / 18, 0.2, 1)
	table.move(state.pose, 1, MovementPose.COUNT, 1, state.stopFrom)
end

-- Writes the stopping pose into state.pose. Returns how much of it is still shown
local function stopPose(state: State, dt: number): number
	local duration = shapes.stopDuration * (0.5 + 0.5 * state.stopStrength)
	local t = (state.stopTime or 0) + dt
	state.stopTime = t
	local share = t / duration

	table.move(shapes.brake[state.stopSide], 1, MovementPose.COUNT, 1, scratch)
	MovementPose.Mix(scratch, shapes.settle[state.stopSide], smooth((share - 0.35) / 0.4))
	MovementPose.Mix(scratch, STANDING, (1 - state.stopStrength) * 0.6)
	-- A hand in the pocket stays there until the standing pose takes over
	scratch[MovementPose.POCKET] = state.stopFrom[MovementPose.POCKET]
	table.move(state.stopFrom, 1, MovementPose.COUNT, 1, state.pose)
	MovementPose.Mix(state.pose, scratch, smooth(t / 0.11))
	if share >= 1 then
		state.stopTime = nil
	end
	return 1 - smooth((share - 0.6) / 0.4)
end

-- Mixes the jump and the landing into state.pose
local function jumpPose(state: State, isAirborne: boolean, verticalSpeed: number, dt: number)
	if isAirborne and state.air == 0 then
		state.airSide = if state.pose[MovementPose.LEG_R] >= state.pose[MovementPose.LEG_L] then 1 else -1
		state.airScale = 0.45 + 0.55 * math.clamp(state.speed / 20, 0, 1)
		state.fallSpeed = 0
		state.landTime = nil
	end
	if isAirborne then
		state.fallSpeed = math.max(state.fallSpeed, -verticalSpeed)
	elseif state.fallSpeed > 0 then
		state.landStrength = math.clamp(state.fallSpeed / 55, 0, 1)
		state.landTime = 0
		state.fallSpeed = 0
		-- The legs have swapped in the air. Go on with the front leg on the ground
		state.phase = if state.airSide == 1 then 0.5 else 0
	end

	state.air = math.clamp(state.air + (if isAirborne then dt / 0.09 else -dt / 0.07), 0, 1)
	if state.air > 0 then
		table.move(shapes.rise[state.airSide], 1, MovementPose.COUNT, 1, scratch)
		MovementPose.Mix(scratch, shapes.fall[state.airSide], smooth((14 - verticalSpeed) / 34))
		MovementPose.Mix(scratch, FLOATING, 1 - state.airScale)
		-- The arms paddle in a long fall
		local paddle = math.sin(os.clock() * 11) * 14 * math.clamp((state.offGround - 0.7) / 0.3, 0, 1)
		scratch[MovementPose.ARM_R] += paddle
		scratch[MovementPose.ARM_L] -= paddle
		MovementPose.Mix(state.pose, scratch, smooth(state.air))
	end

	local landTime = state.landTime
	if landTime then
		landTime += dt
		local share = landTime / shapes.landDuration
		local amount = smooth(landTime / 0.05) * (1 - smooth((share - 0.3) / 0.7)) * state.landStrength
		MovementPose.Mix(state.pose, shapes.land[-state.airSide], amount * 0.85)
		state.landTime = if share < 1 then landTime else nil
	end
end

-- Real animations ----------------------------------------------------------------------------------------------------

local function hasAnimation(move: Move?): boolean
	local slot = move and slots:FindFirstChild(move)
	return slot ~= nil and slot:IsA("Animation") and slot.AnimationId ~= ""
end

-- Plays the slot of the own character; it reaches the other players by itself. RunInput plays the slot Run.
local function playSlot(state: State, move: Move?, isBusyNow: boolean)
	if move == state.slotMove then
		return
	end
	-- A stop may last longer than the attribute Time
	if not move and not isBusyNow and state.slotMove == "Stop" and state.slotTrack and state.slotTrack.IsPlaying then
		return
	end
	state.slotMove = move
	if state.slotTrack then
		state.slotTrack:Stop()
		state.slotTrack = nil
	end
	local animator = state.humanoid:FindFirstChildOfClass("Animator")
	if not move or move == "Run" or not hasAnimation(move) or not animator then
		return
	end
	local track = animator:LoadAnimation(slots:FindFirstChild(move) :: Animation)
	-- The standing pose of TGBStandingIdle covers everything below Action
	track.Priority = if move == "Stop" then Enum.AnimationPriority.Action else Enum.AnimationPriority.Movement
	track.Looped = move == "Walk"
	track.Stopped:Once(function()
		track:Destroy()
	end)
	track:Play()
	state.slotTrack = track
end

-- Every frame --------------------------------------------------------------------------------------------------------

local function write(state: State, weight: number)
	local turnAhead = state.angle
	local turnBack = if state.angle > 0 then state.angle - math.pi else state.angle + math.pi
	direction.angle = state.angle
	direction.turn = turnAhead + (turnBack - turnAhead) * state.backwards
	direction.head = shapes.headFollow
	direction.pocket = shapes.pocket
	direction.pocketSwing = shapes.pocketSwing
	direction.pocketPivot = shapes.pocketPivot
	state.pose[MovementPose.ROLL] += state.bank

	local torso, head, armL, armR, legL, legR = MovementPose.Build(state.pose, direction, state.air < 0.5)
	local toTorso = torso:Inverse()
	parts[1], parts[2], parts[3], parts[4], parts[5], parts[6] =
		torso, toTorso * head, toTorso * armL, toTorso * armR, toTorso * legL, toTorso * legR
	for i, joint in state.joints do
		local wanted = joint.c0 * parts[i] * joint.c1
		joint.base = joint.motor.Transform
		local from = if state.isFadingIn then joint.shown else joint.base
		local written = if weight >= 1 then wanted else from:Lerp(wanted, weight)
		joint.motor.Transform = written
		joint.written = written
	end
end

local function update(player: Player, state: State, cameraPosition: Vector3, dt: number)
	local root = state.root
	local velocity = root.AssemblyLinearVelocity
	local speed = math.sqrt(velocity.X ^ 2 + velocity.Z ^ 2)
	local isFar = (root.Position - cameraPosition).Magnitude > VIEW_DISTANCE
	local busy = isFar or not shapes.isEnabled or isBusy(state)

	if busy and state.weight == 0 then
		state.speed, state.recent = speed, 0
		state.stopTime, state.landTime = nil, nil
		state.air, state.fallSpeed, state.offGround = 0, 0, 0
		state.backwards = 0
		state.dash = DashBlend.GetDirection(state.character)
		if player == localPlayer then
			playSlot(state, nil, true)
		end
		for _, joint in state.joints do
			joint.shown = joint.motor.Transform
		end
		return
	end

	local hasGround = velocity.Y < JUMP_SPEED
		and Workspace:Raycast(root.Position, Vector3.new(0, -GROUND_REACH, 0), state.ray) ~= nil
	state.offGround = if hasGround then 0 else state.offGround + dt
	local isAirborne = not hasGround and (state.offGround > 0.06 or velocity.Y > JUMP_SPEED)

	trackMovement(state, speed, velocity, dt)
	local dash = DashBlend.GetDirection(state.character)
	local isEnd = state.dash ~= nil and dash == nil
	if dash then
		state.recent = 0 -- no braking steps after a dash
		state.speed = shapes.gaits[#shapes.gaits].speed -- the fastest run at once, for the same reason as below
	end
	if dash == "Back" then
		-- In the pose at once instead of turning over slowly. DashBlend makes the way in and out soft
		state.angle, state.backwards, state.isBackwards = math.pi, 1, true
		if state.dash ~= dash then
			state.weight, state.isFadingIn = 1, false
		end
	end
	state.dash = dash

	if state.stopTime then
		if speed > 5 or isAirborne then
			state.stopTime = nil
		end
	elseif not isAirborne and state.weight > 0.5 and speed < 3 and state.recent > 6 then
		startStop(state)
		state.recent = 0
	end

	local shown = 0
	local move: Move? = nil
	if state.stopTime then
		shown = stopPose(state, dt)
		move = "Stop"
	else
		cycle(state, speed, dt)
		if speed > MIN_SPEED then
			shown = 1
			move = if speed > RUN_FROM then "Run" else "Walk"
		end
	end
	jumpPose(state, isAirborne, velocity.Y, dt)
	if isAirborne or state.landTime then
		shown = 1
	end
	if isAirborne then
		move = "Jump"
	end

	if busy then
		move = nil
	end
	if player == localPlayer then
		playSlot(state, move, busy)
	end
	if busy or hasAnimation(move) then
		shown = 0
	end

	if state.weight == 0 then
		state.isFadingIn = true
		for _, joint in state.joints do
			joint.shown = joint.motor.Transform
		end
	end
	if shown >= state.weight then
		state.weight = math.min(state.weight + dt / 0.12, shown)
	else
		state.isFadingIn = false
		state.weight = math.max(state.weight - dt / (if busy then 0.07 else 0.15), shown)
	end
	if state.weight >= 1 then
		state.isFadingIn = false
	end
	if isEnd and shown == 0 then
		state.weight = 0 -- DashBlend does the way over to the standing pose
	end
	-- SkillPose writes the same joints, a limp body has none, and DashBlend does the way over to the pose of a dash
	if state.character:GetAttribute("SkillPose") or hasDashPose(dash) or not state.joints[3].motor.Enabled then
		state.weight = 0
	end
	if state.weight > 0 then
		write(state, state.weight)
	end
end

-- Taken off again before the next frame is animated, so nothing can stay behind
RunService.PreAnimation:Connect(function()
	SwipePose.Restore() -- first, because it lies on top
	for _, state in states do
		for _, joint in state.joints do
			local written = joint.written
			if written then
				if joint.motor.Transform:FuzzyEq(written, 0.0001) then
					joint.motor.Transform = joint.base
				end
				joint.written = nil
			end
		end
	end
end)

RunService.PreSimulation:Connect(function(dt: number)
	SwipePose.Restore()
	if isChanged then
		isChanged = false
		shapes = loadShapes()
	end
	local camera = Workspace.CurrentCamera
	if not camera then
		SwipePose.Update()
		return
	end
	local cameraPosition = camera.CFrame.Position
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local state = states[player]
		if not character or not character.Parent then
			states[player] = nil
			continue
		end
		if not state or state.character ~= character or not state.root.Parent or not state.joints[6].motor.Parent then
			local bound = bind(character)
			states[player] = bound :: any
			if not bound then
				continue
			end
			state = bound
		end
		update(player, state, cameraPosition, dt)
	end
	SwipePose.Update()
end)

Players.PlayerRemoving:Connect(function(player)
	states[player] = nil
end)
