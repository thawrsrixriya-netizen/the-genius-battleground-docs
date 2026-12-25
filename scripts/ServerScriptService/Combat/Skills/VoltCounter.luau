--!strict
-- Tesla, skill 4. The user stands still in a stance. Whoever hits them in it is held on the spot while the user, invisible, dashes
-- through them several times. The user then reappears, draws back a fist, and the punch blows the attacker away together with
-- everyone near. Without a hit the user is stunned.
-- Started by SkillServer. Numbers are in CombatConfig.Skills.VoltCounter. Which attacks can be countered: see Combat.Counter.
-- Hits are worked out here from the planned path, so they do not depend on how late the server sees the user move.

local Debris = game:GetService("Debris")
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

local config = CombatConfig.Skills.VoltCounter
local animations = ReplicatedStorage.Animations.Skills.VoltCounter
local effectRemote = ReplicatedStorage.Remotes.SkillEffect :: RemoteEvent
local trailRemote = ReplicatedStorage.Remotes.SkillTrail :: RemoteEvent
local cameraRemote = ReplicatedStorage.Remotes.TurnCamera :: RemoteEvent
local focusRemote = ReplicatedStorage.Remotes.FocusCamera :: RemoteEvent

local FLAT = Vector3.new(1, 0, 1)
local BODY_SIZE = Vector3.new(2, 3, 1) -- the part of the user that a wall stops. Low steps are left out
local STAND_HEIGHT = 3 -- studs from the ground to the centre of a standing R6 body
local GROUND_REACH = 12 -- studs below the attacker in which ground is looked for
local TURN = math.rad(160) -- between the ends of two dashes, seen from the attacker. Near 180, so each dash goes through them
local ARRIVE_SHARE = 0.8 -- share of the time of a dash in which the user covers the way
local MAX_FIRST_DASH = 60 -- studs; from farther away, or from behind a wall, the user appears beside the attacker
local HIT_HEIGHT = 8 -- studs, of the box around the path that hits others
local CATCH_UP_TIME = 0.5 -- seconds to wait at most until the server sees the user arrive
local CATCH_UP_DISTANCE = 2 -- studs from the goal that count as arrived
local CATCH_UP_ANGLE = 10 -- degrees from the wanted facing that count as turned
local PASS_TAIL = 0.3 -- seconds the user still passes through others afterwards
local TRAIL_TIME = 0.25 -- seconds the lightning along a dash is drawn
local EXPLOSION_BOLTS = 10
local AURA_SIZE = 8 -- studs
local AURA_COLOR = Color3.fromRGB(120, 210, 255)

local VoltCounter = {}

local function getRoot(character: Model): BasePart
	return character:FindFirstChild("HumanoidRootPart") :: BasePart
end

-- The pivot of a player's character is the head, not the root.
local function placeRoot(character: Model, cframe: CFrame)
	character:PivotTo(cframe * getRoot(character).CFrame:ToObjectSpace(character:GetPivot()))
end

local function newBall(name: string, size: number, color: Color3, transparency: number): Part
	local ball = Instance.new("Part")
	ball.Name = name
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.one * size
	ball.Color = color
	ball.Material = Enum.Material.SmoothPlastic
	ball.Transparency = transparency
	ball.CanCollide = false
	ball.CanQuery = false
	ball.CanTouch = false
	ball.CastShadow = false
	ball.Massless = true
	return ball
end

-- Stands in for the missing animation, so that opponents can see the stance.
local function showAura(root: BasePart): () -> ()
	if not config.ShowAura then
		return function() end
	end
	local aura = newBall("CounterAura", AURA_SIZE, AURA_COLOR, 0.7)
	aura.CFrame = root.CFrame
	local weld = Instance.new("Weld")
	weld.Part0 = root
	weld.Part1 = aura
	weld.Parent = aura
	aura.Parent = root.Parent
	return function()
		aura:Destroy()
	end
end

-- Holds the attacker where they are, whatever they were doing. In the air they fall. No other attack can hit them.
-- Returns a function that lets them go; pass it true when a knockdown follows, which needs the stun.
local function catch(target: Model): (keepStun: boolean?) -> ()
	local root = getRoot(target)
	target:SetAttribute("Grabbed", true) -- also ends a Shock Grab of theirs
	target:SetAttribute("SuperArmor", nil)
	Knockback.Recover(target) -- they may be lying while a Storm Field of theirs goes on
	Stun.Apply(target, config.DashTime + config.PunchWindUp + 1) -- the explosion or the release ends it

	local attachment = Instance.new("Attachment")
	attachment.Name = "SkillHold"
	local stop = Instance.new("LinearVelocity")
	stop.Attachment0 = attachment
	stop.RelativeTo = Enum.ActuatorRelativeTo.World
	stop.ForceLimitsEnabled = false
	stop.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	stop.PrimaryTangentAxis = Vector3.xAxis
	stop.SecondaryTangentAxis = Vector3.zAxis
	stop.PlaneVelocity = Vector2.zero
	stop.Parent = attachment
	local look = root.CFrame.LookVector * FLAT
	local turn = Instance.new("AlignOrientation")
	turn.Mode = Enum.OrientationAlignmentMode.OneAttachment
	turn.Attachment0 = attachment
	turn.RigidityEnabled = true
	turn.CFrame = CFrame.lookAlong(Vector3.zero, if look.Magnitude > 0.01 then look else -Vector3.zAxis)
	turn.Parent = attachment
	attachment.Parent = root

	local track = CombatAnimation.Play(target, animations.Held, true)
	local isReleased = false
	return function(keepStun: boolean?)
		if isReleased then
			return
		end
		isReleased = true
		attachment:Destroy()
		target:SetAttribute("Grabbed", nil)
		if not keepStun then
			Stun.Clear(target)
		end
		if track then
			track:Stop()
		end
	end
end

-- Only walls and ground count, not characters.
local function newSolidParams(center: Vector3): RaycastParams
	local ignored: { Instance } = {}
	for _, part in Workspace:GetPartBoundsInRadius(center, MAX_FIRST_DASH + 5) do
		local model = part:FindFirstAncestorOfClass("Model")
		if model and model:FindFirstChildOfClass("Humanoid") then
			table.insert(ignored, model)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignored
	params.RespectCanCollide = true
	return params
end

-- The end of a dash on that side of the attacker, before any wall. The second value is false when there is no ground below.
local function getEnd(center: Vector3, angle: number, params: RaycastParams, distance: number): (Vector3, boolean)
	local direction = Vector3.new(math.cos(angle), 0, math.sin(angle))
	local from = CFrame.lookAlong(center, direction)
	local wall = Workspace:Blockcast(from, BODY_SIZE, direction * distance, params)
	local point = center + direction * (if wall then math.max(wall.Distance - 0.5, 0) else distance)
	local ground = Workspace:Raycast(point, -Vector3.yAxis * GROUND_REACH, params)
	if not ground then
		return point, false
	end
	return Vector3.new(point.X, math.max(ground.Position.Y + STAND_HEIGHT, point.Y), point.Z), true
end

-- The last dash must not leave the user above a drop, so other sides are tried first.
local function getLastEnd(center: Vector3, angle: number, params: RaycastParams): Vector3
	for _, offset in { 0, 30, -30, 60, -60, 90, -90, 135, -135, 180 } do
		local point, hasGround = getEnd(center, angle + math.rad(offset), params, config.PunchDistance)
		if hasGround and ((point - center) * FLAT).Magnitude > 1 then
			return point
		end
	end
	return center
end

-- Moves the user through the air as well: they follow the attacker, who falls when hit in the air.
local function startMove(hold: Attachment): AlignPosition
	local move = Instance.new("AlignPosition")
	move.Mode = Enum.PositionAlignmentMode.OneAttachment
	move.Attachment0 = hold
	move.MaxForce = math.huge
	move.Responsiveness = 200
	move.Position = (hold.Parent :: BasePart).Position;
	(hold:FindFirstChildOfClass("LinearVelocity") :: LinearVelocity).Enabled = false -- it keeps the user in place
	move.Parent = hold
	return move
end

local function showExplosion(center: Vector3)
	local lines: { { Vector3 } } = {}
	for index = 1, EXPLOSION_BOLTS do
		local angle = index / EXPLOSION_BOLTS * 2 * math.pi
		local height = if index % 2 == 0 then 0.5 else 0
		local direction = Vector3.new(math.cos(angle), height, math.sin(angle)).Unit
		table.insert(lines, { center, center + direction * config.ExplosionRadius })
	end
	trailRemote:FireAllClients(lines, TRAIL_TIME)

	if CombatConfig.HitboxDebug.Visible then
		local ball = newBall("HitboxDebug", config.ExplosionRadius * 2, Color3.new(1, 0, 0), 0.6)
		ball.Anchored = true
		ball.Position = center
		ball.Parent = Workspace
		Debris:AddItem(ball, CombatConfig.HitboxDebug.ShowTime)
	end
end

local function blowAway(target: Model, direction: Vector3)
	Knockback.Throw(
		target,
		direction * config.KnockbackSpeed + Vector3.yAxis * config.KnockbackLift,
		direction * config.KnockbackSpeed * 0.5,
		config.KnockbackTime,
		config.KnockbackSpin,
		config.KnockdownTime
	)
end

function VoltCounter.Run(character: Model, defer: SkillCast.Defer, context: any)
	local root = getRoot(character)
	local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
	local _, hold = SkillCast.Freeze(character, defer)

	local attacker: Model? = nil
	local release: ((keepStun: boolean?) -> ())? = nil
	defer(function()
		if release then
			release()
			character:SetAttribute("Vanished", nil)
			character:SetAttribute("SkillHidden", nil)
			character:SetAttribute("SkillShown", nil)
			character:SetAttribute("SkillPose", nil)
		end
	end)

	-- The stance
	local hideAura = showAura(root)
	local stanceTrack = CombatAnimation.Play(character, animations.Stance, true)
	local endStance = Counter.Start(character, function(from: Model)
		attacker = from
		release = catch(from)
		character:SetAttribute("Vanished", true) -- Hitbox skips the user, and other players do not see them
		character:SetAttribute("SkillHidden", true) -- the same for the user's own screen
	end)
	defer(function()
		endStance()
		hideAura()
		if stanceTrack then
			stanceTrack:Stop()
		end
	end)
	local lastHealth = humanoid.Health
	local wasUndisturbed = SkillCast.WaitWhile(config.StanceTime, function()
		local wasHit = humanoid.Health < lastHealth -- by something that cannot be countered
		lastHealth = humanoid.Health
		return attacker == nil
			and not wasHit
			and SkillCast.IsAlive(character)
			and not Stun.IsStunned(character)
			and not Ragdoll.IsDown(character)
	end)
	endStance()
	hideAura()
	if stanceTrack then
		stanceTrack:Stop()
	end
	if not attacker or not release then
		if wasUndisturbed then
			Stun.Apply(character, config.MissStun)
		end
		return
	end
	local target = attacker :: Model
	if not SkillCast.IsAlive(character) then
		return
	end

	local center = root.Position
	local function updateCenter()
		local targetRoot = target:FindFirstChild("HumanoidRootPart") :: BasePart?
		if targetRoot and target:IsDescendantOf(Workspace) then
			center = targetRoot.Position
		end
	end
	updateCenter()

	local hasCounted: { [Model]: boolean } = {} -- the whole skill counts as one hit
	local function damage(victim: Model, amount: number): boolean
		if HealthService.ApplyDamage(victim, amount * context.DamageMultiplier) <= 0 then
			return false
		end
		if not hasCounted[victim] then
			hasCounted[victim] = true
			EscapeCooldown.CountHit(victim, character)
		end
		return true
	end

	-- The dashes
	local params = newSolidParams(center)
	local position = root.Position -- where the user is on the planned path
	local offset = (position - center) * FLAT
	local angle = if offset.Magnitude > 0.01 then math.atan2(offset.Z, offset.X) else 0
	local reach = math.max((position - center).Magnitude, config.DashRadius) + config.DashRadius
	local endPassThrough = PassThrough.Start(character, math.min(reach, MAX_FIRST_DASH) + 10, true)
	defer(function()
		task.delay(PASS_TAIL, endPassThrough)
	end)
	if (position - center).Magnitude > MAX_FIRST_DASH or Workspace:Raycast(position, center - position, params) then
		position = getEnd(center, angle, params, config.DashRadius)
		placeRoot(character, root.CFrame.Rotation + position)
	end
	local move = startMove(hold)
	effectRemote:FireAllClients(character, target, config.DashTime + config.PunchWindUp)
	local player = Players:GetPlayerFromCharacter(character)
	if player then
		focusRemote:FireClient(player, target, config.DashTime) -- following the user would shake the view
	end

	local startedAt = os.clock()
	local dashTime = config.DashTime / config.DashCount
	local facing = root.CFrame.Rotation
	for index = 1, config.DashCount do
		updateCenter()
		angle += TURN
		local goal: Vector3
		if index < config.DashCount then
			goal = getEnd(center, angle, params, config.DashRadius)
		else
			-- The user reappears here, looking at the attacker
			goal = getLastEnd(center, angle, params)
			local look = (center - goal) * FLAT
			if look.Magnitude > 0.01 then
				facing = CFrame.lookAlong(Vector3.zero, look)
				local turn = hold:FindFirstChildOfClass("AlignOrientation") :: AlignOrientation
				turn.RigidityEnabled = false -- a rigid one needs 0.25 seconds for half a turn
				turn.MaxTorque = math.huge
				turn.Responsiveness = 200
				turn.CFrame = facing
				if player then
					cameraRemote:FireClient(player, facing.LookVector)
				end
			end
		end
		local from = position
		local length = (goal - from).Magnitude
		move.MaxVelocity = math.max(length / (dashTime * ARRIVE_SHARE), 20)
		move.Position = goal
		position = goal
		trailRemote:FireAllClients({ { from, goal } }, TRAIL_TIME)

		-- Halfway the user is at the attacker
		local function isGoing(): boolean
			return SkillCast.IsAlive(character) and SkillCast.IsAlive(target)
		end
		SkillCast.WaitWhile(startedAt + (index - 0.5) * dashTime - os.clock(), isGoing)
		if isGoing() then
			damage(target, config.DashDamage)
			if length > 0.01 then
				local box = CFrame.lookAt((from + goal) / 2, goal)
				for _, other in Hitbox.GetTargets(character, box, Vector3.new(config.DashWidth, HIT_HEIGHT, length)) do
					if not Block.Check(other, character, center) then
						damage(other, config.DashDamage * config.OthersDamageMultiplier)
					end
				end
			end
			SkillCast.WaitWhile(startedAt + index * dashTime - os.clock(), isGoing)
		end
		if not SkillCast.IsAlive(character) then
			return
		end
		if not SkillCast.IsAlive(target) then
			break -- dead or gone: the explosion comes at once
		end
	end

	-- The user is seen again, but still cannot be hit. A pose stands in for each missing animation
	local function show(animation: Animation): AnimationTrack?
		character:SetAttribute("SkillPose", if animation.AnimationId == "" then `VoltCounter{animation.Name}` else nil)
		return CombatAnimation.Play(character, animation, false)
	end
	character:SetAttribute("SkillShown", true)
	character:SetAttribute("SkillHidden", nil)

	-- The wind-up of the punch. It is left out when the attacker died or left
	if SkillCast.IsAlive(target) then
		local windUpTrack = show(animations.WindUp)
		SkillCast.WaitWhile(config.PunchWindUp, function()
			return SkillCast.IsAlive(character) and SkillCast.IsAlive(target)
		end)
		if windUpTrack then
			windUpTrack:Stop()
		end
		if not SkillCast.IsAlive(character) then
			return
		end
	end

	-- The punch and the explosion
	updateCenter()
	show(animations.Explode)
	showExplosion(center)
	for _, other in Hitbox.GetTargets(character, CFrame.new(center), Vector3.one * config.ExplosionRadius * 2, true) do
		local otherRoot = other:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not otherRoot or (otherRoot.Position - center).Magnitude > config.ExplosionRadius then
			continue
		end
		if Block.Check(other, character, center) then
			continue
		end
		if damage(other, config.ExplosionDamage * config.OthersDamageMultiplier) and not Ragdoll.IsGettingUp(other) then
			local away = (otherRoot.Position - center) * FLAT
			blowAway(other, if away.Magnitude > 0.01 then away.Unit else facing.LookVector)
		end
	end
	if SkillCast.IsAlive(target) then
		damage(target, config.ExplosionDamage)
		release(true)
		blowAway(target, facing.LookVector)
	end
	SkillCast.WaitWhile(config.PunchHoldTime, function()
		return SkillCast.IsAlive(character)
	end)

	-- The server sees the user arrive and turn late. Until then they could be hit in the wrong place, and hit the wrong way
	local giveUpAt = os.clock() + CATCH_UP_TIME
	local function hasArrived(): boolean
		return ((root.Position - position) * FLAT).Magnitude <= CATCH_UP_DISTANCE
	end
	local function hasTurned(): boolean
		return root.CFrame.LookVector:Dot(facing.LookVector) >= math.cos(math.rad(CATCH_UP_ANGLE))
	end
	while SkillCast.IsAlive(character) and os.clock() < giveUpAt and not (hasArrived() and hasTurned()) do
		RunService.Heartbeat:Wait()
	end
	if SkillCast.IsAlive(character) and not hasArrived() then
		placeRoot(character, facing + position) -- something was in the way
	end
end

return VoltCounter
