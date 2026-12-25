--!strict
-- Tesla, skill 2. After a short wind-up the user dashes straight ahead, or backward while holding back, through the first enemy in the way, stuns it without
-- knocking it down, and ends up behind it, facing it. A block stops the dash and stuns the user.
-- During the dash the user is invisible and cannot be hit.
-- Started by SkillServer. Numbers are in CombatConfig.Skills.VoltRush.
-- The dash is worked out here from its start and its speed, so hits do not depend on how late the server sees the user move.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local CombatConfig = require(ReplicatedStorage.Shared.CombatConfig)
local PassThrough = require(ReplicatedStorage.Shared.PassThrough)
local Block = require(ServerScriptService.Combat.Block)
local CombatAnimation = require(ServerScriptService.Combat.CombatAnimation)
local Counter = require(ServerScriptService.Combat.Counter)
local EscapeCooldown = require(ServerScriptService.Combat.EscapeCooldown)
local HealthService = require(ServerScriptService.Combat.HealthService)
local Hitbox = require(ServerScriptService.Combat.Hitbox)
local Knockback = require(ServerScriptService.Combat.Knockback)
local Ragdoll = require(ServerScriptService.Combat.Ragdoll)
local SkillCast = require(ServerScriptService.Combat.SkillCast)
local Stun = require(ServerScriptService.Combat.Stun)

local config = CombatConfig.Skills.VoltRush
local animations = ReplicatedStorage.Animations.Skills.VoltRush
local effectRemote = ReplicatedStorage.Remotes.SkillEffect :: RemoteEvent
local cameraRemote = ReplicatedStorage.Remotes.TurnCamera :: RemoteEvent

local FLAT = Vector3.new(1, 0, 1)
local BODY_SIZE = Vector3.new(2, 3, 1) -- the part of the user that a wall stops. Low steps are left out
local MIN_ROOM = 2 -- studs needed behind the target; with less, the user stops in front of it
local MOVE_FORCE = 1e6
local CATCH_UP_TIME = 0.5 -- seconds to wait at most until the server sees the user arrive
local PASS_TAIL = 0.3 -- seconds the user still passes through others afterwards, so a late body does not push the target
local CATCH_UP_DISTANCE = 1.5 -- studs from the goal that count as arrived
local CATCH_UP_ANGLE = 10 -- degrees from the wanted facing that count as turned
local DROP_SPEED = 80 -- studs per second at which a target caught in the air comes down
local STAND_HEIGHT = 3 -- studs from the ground to the centre of a standing R6 body
local EFFECT_TIME = 0.3 -- seconds the lightning on the target is drawn

local VoltRush = {}

local function getRoot(character: Model): BasePart
	return character:FindFirstChild("HumanoidRootPart") :: BasePart
end

-- How far the user can go straight ahead before a wall. Characters are not walls.
local function getSpace(character: Model, origin: CFrame, distance: number): number
	local ignored: { Instance } = { character }
	for _, part in Workspace:GetPartBoundsInRadius(origin.Position, distance + 5) do
		local model = part:FindFirstAncestorOfClass("Model")
		if model and model:FindFirstChildOfClass("Humanoid") then
			table.insert(ignored, model)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignored
	params.RespectCanCollide = true
	local hit = Workspace:Blockcast(origin, BODY_SIZE, origin.LookVector * distance, params)
	return if hit then hit.Distance else distance
end

-- Moves the user to a point that can be changed on the way. Horizontal only: gravity still pulls them down.
local function startMove(hold: Attachment, goal: Vector3): AlignPosition
	local move = Instance.new("AlignPosition")
	move.Mode = Enum.PositionAlignmentMode.OneAttachment
	move.Attachment0 = hold
	move.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	move.ForceRelativeTo = Enum.ActuatorRelativeTo.World
	move.MaxAxesForce = Vector3.new(MOVE_FORCE, 0, MOVE_FORCE)
	move.MaxVelocity = config.Speed
	move.Responsiveness = 200
	move.Position = goal;
	(hold:FindFirstChildOfClass("LinearVelocity") :: LinearVelocity).Enabled = false -- it keeps the user in place
	move.Parent = hold
	return move
end

-- True for someone thrown up by an uppercut who has not come down yet.
local function isInUppercut(target: Model): boolean
	if not target:GetAttribute("Uppercut") then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { target }
	params.RespectCanCollide = true
	return Workspace:Raycast(getRoot(target).Position, -Vector3.yAxis * config.AirHeight, params) == nil
end

-- Puts someone who was caught in the air on the ground, standing, so that punches can go on.
local function bringDown(target: Model)
	Knockback.Recover(target, true)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { target }
	params.RespectCanCollide = true
	local ground = Workspace:Raycast(getRoot(target).Position, -Vector3.yAxis * 50, params)
	if ground and ground.Distance > STAND_HEIGHT then
		Knockback.Drop(target, ground.Distance - STAND_HEIGHT, DROP_SPEED)
	end
end

-- Runs along the path until someone is touched. Returns the target, or nil, and how far the user has come by then.
-- Returns false as the third value when the user was stopped.
local function findTarget(
	character: Model,
	origin: CFrame,
	limit: number,
	space: number,
	canGoOn: () -> boolean
): (Model?, number, boolean)
	local root = getRoot(character)
	local startedAt = os.clock()
	local travelled = 0
	while true do
		if not canGoOn() then
			return nil, travelled, false
		end
		-- The box covers everything passed since the last check, so a slow server skips nobody
		local previous = travelled
		travelled = math.min((os.clock() - startedAt) * config.Speed, limit)
		local depth = travelled - previous + config.HitboxReach
		local height = root.Position.Y - origin.Position.Y + (config.HitboxUp - config.HitboxDown) / 2
		local box = origin * CFrame.new(0, height, -(previous + depth / 2))
		local nearest: Model? = nil
		local nearestAhead = math.min(config.Distance, space + 1) -- nobody behind a wall
		local size = Vector3.new(config.HitboxWidth, config.HitboxUp + config.HitboxDown, depth)
		for _, target in Hitbox.GetTargets(character, box, size, true, true) do
			if Ragdoll.IsDown(target) and not isInUppercut(target) then
				continue
			end
			local ahead = -origin:PointToObjectSpace(getRoot(target).Position).Z
			-- A ForceField (spawn protection) stops the damage, so the dash ignores that character
			if ahead > 0 and ahead <= nearestAhead and not target:FindFirstChildOfClass("ForceField") then
				nearest, nearestAhead = target, ahead
			end
		end
		if nearest or travelled >= limit then
			return nearest, travelled, true
		end
		RunService.Heartbeat:Wait()
	end
end

function VoltRush.Run(character: Model, defer: SkillCast.Defer, context: any)
	local root = getRoot(character)
	-- Going backward the user keeps facing the other way, and so already faces whoever they pass through
	local heading: Vector3? = context.Heading
	local facing, hold = SkillCast.Freeze(character, defer, if heading then -heading else nil)
	local path = if heading then CFrame.lookAlong(Vector3.zero, heading) else facing
	-- Already now, so that it has reached every client when the dash starts
	local endPassThrough = PassThrough.Start(character, config.Distance + 10, true)
	defer(function()
		task.delay(PASS_TAIL, endPassThrough)
	end)

	-- Wind-up: the path is visible, any hit cancels
	local castTrack = CombatAnimation.Play(character, animations.Cast, false)
	local pathSize = Vector3.new(config.HitboxWidth, config.HitboxUp + config.HitboxDown, config.Distance)
	local pathOffset = CFrame.new(0, (config.HitboxUp - config.HitboxDown) / 2, -config.Distance / 2)
	local hidePath = Hitbox.ShowAttached(root, facing:Inverse() * path * pathOffset, pathSize)
	local isReady = SkillCast.WindUp(character, config.WindUp)
	hidePath(true)
	if not isReady then
		if castTrack then
			castTrack:Stop()
		end
		return
	end

	local function canGoOn(): boolean
		return SkillCast.IsAlive(character) and not Stun.IsStunned(character) and not Ragdoll.IsDown(character)
	end
	local origin = path + root.Position
	local space = getSpace(character, origin, config.Distance + config.BehindDistance)
	local limit = math.min(config.Distance, space)
	local goal = origin * Vector3.new(0, 0, -limit)
	local move = startMove(hold, goal)
	character:SetAttribute("Vanished", true) -- Hitbox skips the user, and other players do not see them
	character:SetAttribute("SkillHidden", true) -- the same for the user's own screen, where the dash ends earlier
	defer(function()
		character:SetAttribute("Vanished", nil)
		character:SetAttribute("SkillHidden", nil)
	end)
	local dashTrack = CombatAnimation.Play(character, animations.Dash, false)
	defer(function()
		if dashTrack then
			dashTrack:Stop()
		end
	end)

	local target, travelled, isFree = findTarget(character, origin, limit, space, canGoOn)
	if not isFree then
		return
	end
	local function endDash()
		move:Destroy()
		character:SetAttribute("Vanished", nil)
		character:SetAttribute("SkillHidden", nil)
	end
	if target and Counter.Check({ target }, character, config.Counterable, endDash) then
		return
	end

	-- Turning around takes the body a moment, so this is called when the target is reached and not at the end
	local function face(direction: CFrame)
		if direction.LookVector:Dot(facing.LookVector) > 0.99 then
			return
		end
		facing = direction
		local turn = hold:FindFirstChildOfClass("AlignOrientation") :: AlignOrientation
		turn.RigidityEnabled = false -- a rigid one needs 0.25 seconds for half a turn
		turn.MaxTorque = math.huge
		turn.Responsiveness = 200
		turn.CFrame = facing
		local player = Players:GetPlayerFromCharacter(character)
		if player then
			cameraRemote:FireClient(player, facing.LookVector)
		end
	end

	local wasBlocked, isBehind = false, false
	if target then
		local offset = origin:PointToObjectSpace(getRoot(target).Position)
		local ahead = -offset.Z
		wasBlocked = Block.Check(target, character, origin.Position)
		if not wasBlocked then
			isBehind = space - ahead >= MIN_ROOM
			if HealthService.ApplyDamage(target, config.Damage * context.DamageMultiplier) > 0 then
				EscapeCooldown.CountHit(target, character)
				effectRemote:FireAllClients(character, target, EFFECT_TIME)
				if Ragdoll.IsDown(target) then
					bringDown(target)
				end
				if not Ragdoll.IsGettingUp(target) then
					Stun.Apply(target, config.HitStun)
					character:SetAttribute("RestartPunchChain", true) -- PunchServer: the next punch is punch 1
				end
			end
		end

		local goalAhead: number
		if isBehind then
			goalAhead = math.min(ahead + config.BehindDistance, space)
			goal = origin * Vector3.new(offset.X, 0, -goalAhead)
			face(path * CFrame.Angles(0, math.pi, 0))
		else
			goalAhead = math.max(ahead - config.FrontDistance, 0)
			goal = origin * Vector3.new(0, 0, -goalAhead)
			if not wasBlocked then
				face(path)
			end
		end
		move.Position = goal
		if not SkillCast.WaitWhile(math.abs(goalAhead - travelled) / config.Speed, canGoOn) then
			return
		end
	end

	character:SetAttribute("SkillHidden", nil)

	-- The server sees the user arrive and turn late. Until then a punch would start from the wrong place
	local function hasArrived(): boolean
		return ((root.Position - goal) * FLAT).Magnitude <= CATCH_UP_DISTANCE
			and root.CFrame.LookVector:Dot(facing.LookVector) >= math.cos(math.rad(CATCH_UP_ANGLE))
	end
	local giveUpAt = os.clock() + CATCH_UP_TIME
	while canGoOn() and os.clock() < giveUpAt and not hasArrived() do
		RunService.Heartbeat:Wait()
	end
	if wasBlocked then
		Stun.Apply(character, config.BlockedStun)
	end
end

return VoltRush
