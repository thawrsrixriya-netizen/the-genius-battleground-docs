--!strict
-- Tesla, skill 3. After a short wind-up it pulls everyone in a square ahead to one place, where they float and are shocked, and
-- then flings them apart. The user can move meanwhile, and only the user can hit them. Whoever comes near is pulled in too.
-- Started by SkillServer. Numbers are in CombatConfig.Skills.StormField.
-- Run returns after the pull; the field goes on by itself until the fling, or until the user dies or leaves.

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
local SkillCast = require(ServerScriptService.Combat.SkillCast)
local Stun = require(ServerScriptService.Combat.Stun)

local config = CombatConfig.Skills.StormField
local animations = ReplicatedStorage.Animations.Skills.StormField
local effectRemote = ReplicatedStorage.Remotes.SkillEffect :: RemoteEvent

local FLAT = Vector3.new(1, 0, 1)
local STAND_HEIGHT = 3 -- studs from the ground to the centre of a standing R6 body
local WALL_GAP = 2 -- studs left between the floating targets and a wall or ceiling
local SCAN_INTERVAL = 0.1 -- seconds between two looks for characters that came near
local SLOT_GAP = 2.5 -- studs between floating targets
local SLOTS_PER_RING = 6 -- targets in the first ring around the middle one; each next ring has this many more
local FLING_PASS_TIME = 0.4 -- seconds flung targets pass through each other

type Victim = {
	release: () -> (),
	hasCounted: boolean,
}

type Field = {
	user: Model,
	center: CFrame, -- on the height of a standing body, facing away from the user
	lift: number, -- studs from there up to the floating targets
	damage: number, -- of one shock
	startsAt: number, -- os.clock() time the shocks begin
	endsAt: number,
	victims: { [Model]: Victim },
	caught: { [Model]: boolean }, -- everyone caught so far; nobody is caught twice
	count: number,
}

local StormField = {}

local function getRoot(character: Model): BasePart
	return character:FindFirstChild("HumanoidRootPart") :: BasePart
end

-- Where the targets will float: less far ahead at a wall, and lower under a ceiling.
local function findPlace(origin: CFrame): (CFrame, number)
	local ignored: { Instance } = {}
	for _, part in Workspace:GetPartBoundsInRadius(origin.Position, config.PullDistance + config.FloatHeight * 2) do
		local model = part:FindFirstAncestorOfClass("Model")
		if model and model:FindFirstChildOfClass("Humanoid") then
			table.insert(ignored, model)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignored
	params.RespectCanCollide = true

	local wall = Workspace:Raycast(origin.Position, origin.LookVector * (config.PullDistance + WALL_GAP), params)
	local ahead = if wall then math.max(wall.Distance - WALL_GAP, 0) else config.PullDistance
	local center = origin * CFrame.new(0, 0, -ahead)
	local ground = Workspace:Raycast(center.Position, -Vector3.yAxis * 100, params)
	if ground then
		center += Vector3.yAxis * (STAND_HEIGHT - ground.Distance)
	end
	local ceiling = Workspace:Raycast(center.Position, Vector3.yAxis * (config.FloatHeight + STAND_HEIGHT + WALL_GAP), params)
	local lift = if ceiling then math.max(ceiling.Distance - STAND_HEIGHT - WALL_GAP, 0) else config.FloatHeight
	return center, lift
end

-- The first target floats in the middle, the next ones in rings around it.
local function getSlot(index: number): Vector3
	local ring, left, places = 0, index - 1, 1
	while left >= places do
		left -= places
		ring += 1
		places = ring * SLOTS_PER_RING
	end
	if ring == 0 then
		return Vector3.zero
	end
	local angle = left / places * 2 * math.pi
	return Vector3.new(math.cos(angle), 0, math.sin(angle)) * ring * SLOT_GAP
end

-- Pulls the target to its place in the air and keeps it there until release is called.
local function catch(field: Field, target: Model)
	local root = getRoot(target)
	field.caught[target] = true
	field.count += 1
	Knockback.Recover(target) -- a target that is lying is picked up
	Stun.Apply(target, field.endsAt - os.clock() + 0.5) -- the fling or release ends it
	target:SetAttribute("Grabbed", true) -- no other attack can hit it
	target:SetAttribute("SuperArmor", true) -- the user's own attacks deal damage but do not move it
	Hitbox.SetFloating(target, field.user, field.lift)

	local goal = field.center * CFrame.new(getSlot(field.count) + Vector3.yAxis * field.lift) * CFrame.Angles(0, math.pi, 0)
	local distance = (goal.Position - root.Position).Magnitude
	local endPassThrough = PassThrough.Start(target, distance + 5, true)
	local attachment = Instance.new("Attachment")
	attachment.Name = "SkillHold"
	local move = Instance.new("AlignPosition")
	move.Mode = Enum.PositionAlignmentMode.OneAttachment
	move.Attachment0 = attachment
	move.MaxForce = math.huge
	move.Responsiveness = 200
	move.MaxVelocity = math.max(distance / config.PullTime, 20)
	move.Position = goal.Position
	move.Parent = attachment
	local turn = Instance.new("AlignOrientation")
	turn.Mode = Enum.OrientationAlignmentMode.OneAttachment
	turn.Attachment0 = attachment
	turn.RigidityEnabled = true
	turn.CFrame = goal.Rotation
	turn.Parent = attachment
	attachment.Parent = root

	local track = CombatAnimation.Play(target, animations.Held, true)
	effectRemote:FireAllClients(field.user, target, field.endsAt - os.clock())

	field.victims[target] = {
		hasCounted = false,
		release = function()
			field.victims[target] = nil
			attachment:Destroy()
			endPassThrough()
			Hitbox.SetFloating(target)
			target:SetAttribute("Grabbed", nil)
			target:SetAttribute("SuperArmor", nil)
			Stun.Clear(target)
			if track then
				track:Stop()
			end
		end,
	}
end

-- One shock, or for a target that cannot be pulled the only one.
local function shock(field: Field, target: Model)
	local victim = field.victims[target]
	if HealthService.ApplyDamage(target, field.damage) > 0 and not (victim and victim.hasCounted) then
		-- The whole field counts as one hit
		EscapeCooldown.CountHit(target, field.user)
		if victim then
			victim.hasCounted = true
		end
	end
end

-- Catches everyone who came near and does not block. Returns true when one of them counters the field, which must end then.
local function catchNear(field: Field): boolean
	local height = field.lift + 2 * STAND_HEIGHT
	local box = field.center * CFrame.new(0, height / 2 - STAND_HEIGHT, 0)
	local size = Vector3.new(config.LateRadius * 2, height, config.LateRadius * 2)
	for _, target in Hitbox.GetTargets(field.user, box, size, true, true) do
		if field.caught[target] or target:GetAttribute("SuperArmor") or target:FindFirstChildOfClass("ForceField") then
			continue
		end
		local root = target:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root or ((root.Position - field.center.Position) * FLAT).Magnitude > config.LateRadius then
			continue
		end
		if Counter.Check({ target }, field.user, config.Counterable) then
			return true
		end
		-- Blocking towards the user or towards the field both work
		local isBlocked = Block.Check(target, field.user, getRoot(field.user).Position)
			or Block.Check(target, field.user, field.center.Position)
		if not isBlocked then
			catch(field, target)
		end
	end
	return false
end

-- Throws everyone outwards in a fan away from the user. A single target flies straight away.
local function flingAll(field: Field)
	local away = (field.center.Position - getRoot(field.user).Position) * FLAT
	-- The user stands right below them: then the way the user faces
	if away.Magnitude < 1 then
		away = getRoot(field.user).CFrame.LookVector * FLAT
	end
	local base = CFrame.lookAlong(field.center.Position, if away.Magnitude > 0.01 then away else field.center.LookVector)

	-- From left to right, so that their ways do not cross
	local targets: { Model } = {}
	local sides: { [Model]: number } = {}
	for target in field.victims do
		table.insert(targets, target)
		sides[target] = base:PointToObjectSpace(getRoot(target).Position).X
	end
	table.sort(targets, function(a, b)
		return sides[a] < sides[b]
	end)

	for index, target in targets do
		local angle = ((index - 0.5) / #targets - 0.5) * config.FlingAngle
		local direction = (base * CFrame.Angles(0, -math.rad(angle), 0)).LookVector
		field.victims[target].release()
		Knockback.Throw(
			target,
			direction * config.FlingSpeed + Vector3.yAxis * config.FlingLift,
			direction * config.FlingSpeed,
			config.FlingTime,
			config.FlingSpin,
			config.KnockdownTime
		)
	end
	for _, target in targets do
		task.delay(FLING_PASS_TIME, PassThrough.Start(target, SLOT_GAP * 4, true))
	end
end

-- Shocks until the time is over, then flings. Returns early when the user or every target is gone, or when it is countered.
local function runField(field: Field)
	local nextScanAt = field.startsAt
	for tick = 1, config.ShockTicks do
		local shockAt = field.startsAt + tick * config.ShockTime / config.ShockTicks
		while true do
			for target, victim in table.clone(field.victims) do
				if not SkillCast.IsAlive(target) then
					victim.release()
				end
			end
			if not SkillCast.IsAlive(field.user) or next(field.victims) == nil then
				return
			end
			local now = os.clock()
			if now >= shockAt then
				break
			end
			-- Not at the very end, when there is no time left to pull anyone in
			if now >= nextScanAt and now < field.endsAt - config.PullTime then
				nextScanAt = now + SCAN_INTERVAL
				if catchNear(field) then
					return
				end
			end
			RunService.Heartbeat:Wait()
		end
		for target in table.clone(field.victims) do
			shock(field, target)
		end
	end
	for target, victim in table.clone(field.victims) do
		if not SkillCast.IsAlive(target) then
			victim.release()
		end
	end
	flingAll(field)
end

-- Shows on the ground how near is too near, together with the other red hitboxes.
local function showRadius(field: Field): Part?
	if not CombatConfig.HitboxDebug.Visible then
		return nil
	end
	local disc = Instance.new("Part")
	disc.Name = "HitboxDebug"
	disc.Shape = Enum.PartType.Cylinder
	disc.Anchored = true
	disc.CanCollide = false
	disc.CanQuery = false
	disc.CanTouch = false
	disc.CastShadow = false
	disc.Material = Enum.Material.SmoothPlastic
	disc.Color = Color3.new(1, 0, 0)
	disc.Transparency = 0.6
	disc.Size = Vector3.new(0.2, config.LateRadius * 2, config.LateRadius * 2)
	disc.CFrame = CFrame.new(field.center.Position - Vector3.yAxis * (STAND_HEIGHT - 0.1)) * CFrame.Angles(0, 0, math.pi / 2)
	disc.Parent = Workspace
	return disc
end

function StormField.Run(character: Model, defer: SkillCast.Defer, context: any)
	local root = getRoot(character)
	local facing = SkillCast.Freeze(character, defer)

	-- Wind-up: the area is visible, any hit cancels
	local castTrack = CombatAnimation.Play(character, animations.Cast, false)
	local offset = CFrame.new(0, 0, -config.AreaSide / math.sqrt(2)) * CFrame.Angles(0, math.pi / 4, 0)
	local size = Vector3.new(config.AreaSide, config.AreaHeight, config.AreaSide)
	local hideArea = Hitbox.ShowAttached(root, offset, size)
	local isReady = SkillCast.WindUp(character, config.WindUp)
	hideArea()
	if not isReady then
		if castTrack then
			castTrack:Stop()
		end
		return
	end

	local origin = facing + root.Position
	local center, lift = findPlace(origin)
	local startsAt = os.clock() + config.PullTime
	local field: Field = {
		user = character,
		center = center,
		lift = lift,
		damage = config.Damage / config.ShockTicks * context.DamageMultiplier,
		startsAt = startsAt,
		endsAt = startsAt + config.ShockTime,
		victims = {},
		caught = {},
		count = 0,
	}

	local wasBlocked = false
	local targets = Hitbox.GetTargets(character, origin * offset, size, true, true)
	if Counter.Check(targets, character, config.Counterable) then
		return
	end
	for _, target in targets do
		-- A ForceField (spawn protection) stops the damage, so it stops the pull too
		if not target:FindFirstChild("HumanoidRootPart") or target:FindFirstChildOfClass("ForceField") then
			continue
		end
		if Block.Check(target, character, origin.Position) then
			wasBlocked = true
		elseif target:GetAttribute("SuperArmor") then
			shock(field, target) -- it is holding someone with a skill
		else
			catch(field, target)
		end
	end
	if field.count == 0 then
		if wasBlocked then
			Stun.Apply(character, config.BlockedStun)
		end
		return
	end

	task.spawn(function()
		local disc = showRadius(field)
		local ok, err = xpcall(runField, debug.traceback, field)
		if not ok then
			warn(`[StormField] failed: {err}`)
		end
		-- However it ended, nobody stays in the air
		for _, victim in table.clone(field.victims) do
			victim.release()
		end
		if disc then
			disc:Destroy()
		end
	end)

	character:SetAttribute("RestartPunchChain", true) -- PunchServer: the next punch is punch 1, without the rest after punch 4

	-- During the pull hits still hurt the user, but do not interrupt
	character:SetAttribute("SuperArmor", true)
	defer(function()
		character:SetAttribute("SuperArmor", nil)
	end)
	SkillCast.WaitWhile(config.PullTime, function()
		return SkillCast.IsAlive(character)
	end)
end

return StormField
