--!strict
-- Tesla, skill 1. After a short wind-up it pulls everyone in a square ahead. The nearest one who does not block is held,
-- shocked and thrown behind the user. The others fly behind the user at once.
-- Started by SkillServer. Numbers are in CombatConfig.Skills.ShockGrab.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local CombatConfig = require(ReplicatedStorage.Shared.CombatConfig)
local Block = require(ServerScriptService.Combat.Block)
local CombatAnimation = require(ServerScriptService.Combat.CombatAnimation)
local Counter = require(ServerScriptService.Combat.Counter)
local EscapeCooldown = require(ServerScriptService.Combat.EscapeCooldown)
local HealthService = require(ServerScriptService.Combat.HealthService)
local Hitbox = require(ServerScriptService.Combat.Hitbox)
local Knockback = require(ServerScriptService.Combat.Knockback)
local SkillCast = require(ServerScriptService.Combat.SkillCast)
local Stun = require(ServerScriptService.Combat.Stun)

local config = CombatConfig.Skills.ShockGrab
local animations = ReplicatedStorage.Animations.Skills.ShockGrab
local effectRemote = ReplicatedStorage.Remotes.SkillEffect :: RemoteEvent

local SOLID_PARTS = { "Head", "Torso" } -- the only parts of a standing R6 body that collide
local WALL_GAP = 2 -- studs left between the landing point of the others and a wall behind the user

local ShockGrab = {}

local function getRoot(character: Model): BasePart?
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Lets the target fly through these characters. Call it after a knockdown, because that adds solid parts.
local function passThrough(target: Model, others: { Model }, seconds: number)
	local folder = Instance.new("Folder")
	folder.Name = "SkillPassThrough"
	for _, part in target:GetDescendants() do
		if not part:IsA("BasePart") or not part.CanCollide then
			continue
		end
		for _, other in others do
			for _, name in SOLID_PARTS do
				local solid = other:FindFirstChild(name)
				if solid and solid:IsA("BasePart") then
					local constraint = Instance.new("NoCollisionConstraint")
					constraint.Part0 = part
					constraint.Part1 = solid
					constraint.Parent = folder
				end
			end
		end
	end
	folder.Parent = target
	Debris:AddItem(folder, seconds)
end

-- How far behind the user the others may land, less when there is a wall.
local function getSpaceBehind(character: Model, origin: CFrame): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignored: { Instance } = { character }
	for _, part in Workspace:GetPartBoundsInRadius(origin.Position, config.OthersDistance + WALL_GAP) do
		local model = part:FindFirstAncestorOfClass("Model")
		if model and model:FindFirstChildOfClass("Humanoid") then
			table.insert(ignored, model)
		end
	end
	params.FilterDescendantsInstances = ignored
	params.RespectCanCollide = true
	local hit = Workspace:Raycast(origin.Position, -origin.LookVector * (config.OthersDistance + WALL_GAP), params)
	return if hit then math.max(hit.Distance - WALL_GAP, 0) else config.OthersDistance
end

-- Pulls one of the others past the user and drops it behind.
local function flingPast(target: Model, origin: CFrame, spaceBehind: number)
	local root = getRoot(target) :: BasePart
	local offset = origin:PointToObjectSpace(root.Position)
	local landing = origin:PointToWorldSpace(Vector3.new(offset.X * config.OthersSpread, 0, spaceBehind))
	local path = (landing - root.Position) * Vector3.new(1, 0, 1)
	Knockback.Throw(
		target,
		path / config.OthersFlyTime + Vector3.yAxis * config.OthersLift,
		-origin.LookVector * config.OthersEndSpeed,
		config.OthersFlyTime,
		config.ThrowSpin,
		config.OthersKnockdownTime
	)
end

-- Pulls the target in front of the user and keeps it there, also while the user falls. Everything is undone by defer.
local function grab(target: Model, user: BasePart, origin: CFrame, defer: SkillCast.Defer)
	local root = getRoot(target) :: BasePart
	target:SetAttribute("Grabbed", true) -- no other attack can hit it
	Knockback.Recover(target) -- a target that is lying is picked up
	Stun.Apply(target, config.PullTime + config.HoldTime + 0.5) -- the throw or defer ends it

	local goal = origin * CFrame.new(0, 0, -config.HoldDistance) * CFrame.Angles(0, math.pi, 0)
	local attachment = Instance.new("Attachment")
	attachment.Name = "SkillHold"
	local move = Instance.new("AlignPosition")
	move.Mode = Enum.PositionAlignmentMode.OneAttachment
	move.Attachment0 = attachment
	move.MaxForce = math.huge
	move.Responsiveness = 200
	move.MaxVelocity = math.max((goal.Position - root.Position).Magnitude / config.PullTime, 20)
	move.Position = goal.Position
	move.Parent = attachment
	-- The place follows the user, who may still be falling. Not an attachment on the user (TwoAttachment): that also copies
	-- the user's speed, which pushes a target that stands on the ground into it.
	local pulledAt = os.clock() + config.PullTime
	local follow = RunService.Heartbeat:Connect(function()
		move.Position = goal.Position + (user.Position - origin.Position)
		if os.clock() >= pulledAt then
			move.MaxVelocity = math.huge -- once pulled in, it keeps up with any fall
		end
	end)
	local turn = Instance.new("AlignOrientation")
	turn.Mode = Enum.OrientationAlignmentMode.OneAttachment
	turn.Attachment0 = attachment
	turn.RigidityEnabled = true
	turn.CFrame = goal.Rotation
	turn.Parent = attachment
	attachment.Parent = root

	local track = CombatAnimation.Play(target, animations.Held, true)
	local isReleased = false
	local function release()
		if isReleased then
			return
		end
		isReleased = true
		attachment:Destroy()
		follow:Disconnect()
		target:SetAttribute("Grabbed", nil)
		if track then
			track:Stop()
		end
	end
	defer(function()
		if not isReleased then
			release()
			Stun.Clear(target)
		end
	end)
	return release
end

-- Returns whom to hold (nil when nobody can be), who else is pulled, and whether someone blocked.
local function pickTargets(character: Model, origin: CFrame, area: CFrame, size: Vector3): (Model?, { Model }, boolean)
	local distances: { [Model]: number } = {}
	local targets: { Model } = {}
	for _, target in Hitbox.GetTargets(character, area, size, true, true) do
		local root = getRoot(target)
		-- A ForceField (spawn protection) stops the damage, so it stops the pull too
		if root and not target:FindFirstChildOfClass("ForceField") then
			distances[target] = ((root.Position - origin.Position) * Vector3.new(1, 0, 1)).Magnitude
			table.insert(targets, target)
		end
	end
	table.sort(targets, function(a, b)
		return distances[a] < distances[b]
	end)
	if Counter.Check(targets, character, config.Counterable) then
		return nil, {}, false -- the skill ends without pulling anyone
	end

	local held: Model? = nil
	local others: { Model } = {}
	local wasBlocked = false
	for _, target in targets do
		if Block.Check(target, character, origin.Position) then
			wasBlocked = true
		elseif not held and not target:GetAttribute("SuperArmor") then
			held = target
		else
			table.insert(others, target)
		end
	end
	return held, others, wasBlocked
end

function ShockGrab.Run(character: Model, defer: SkillCast.Defer, context: any)
	local root = getRoot(character) :: BasePart
	local damageMultiplier: number = context.DamageMultiplier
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
	local held, others, wasBlocked = pickTargets(character, origin, origin * offset, size)

	if #others > 0 then
		local spaceBehind = getSpaceBehind(character, origin)
		for _, target in others do
			if HealthService.ApplyDamage(target, config.OthersDamage * damageMultiplier) > 0 then
				EscapeCooldown.CountHit(target, character)
				if not target:GetAttribute("SuperArmor") then
					flingPast(target, origin, spaceBehind)
					passThrough(target, if held then { character, held } else { character }, config.OthersFlyTime + 0.2)
				end
				effectRemote:FireAllClients(character, target, config.OthersFlyTime)
			end
		end
	end

	if not held then
		if wasBlocked then
			Stun.Apply(character, config.BlockedStun)
		end
		return
	end

	-- From here on hits still hurt the user, but do not interrupt
	character:SetAttribute("SuperArmor", true)
	defer(function()
		character:SetAttribute("SuperArmor", nil)
	end)
	local release = grab(held, root, origin, defer)
	passThrough(held, { character }, config.PullTime + 0.1)
	effectRemote:FireAllClients(character, held, config.PullTime + config.HoldTime)
	local holdTrack = CombatAnimation.Play(character, animations.Hold, true)
	defer(function()
		if holdTrack then
			holdTrack:Stop()
		end
	end)

	-- The user is grabbed when a counter catches them, which can happen here through a Storm Field that is still going on
	local function isHolding(): boolean
		return SkillCast.IsAlive(character) and SkillCast.IsAlive(held) and not character:GetAttribute("Grabbed")
	end
	if not SkillCast.WaitWhile(config.PullTime, isHolding) then
		return
	end
	local hasCounted = false
	for _ = 1, config.ShockTicks do
		if not SkillCast.WaitWhile(config.HoldTime / config.ShockTicks, isHolding) then
			return
		end
		-- The whole grab counts as one hit
		if HealthService.ApplyDamage(held, config.ShockDamage / config.ShockTicks * damageMultiplier) > 0 and not hasCounted then
			hasCounted = true
			EscapeCooldown.CountHit(held, character)
		end
	end
	if not isHolding() then
		return
	end

	CombatAnimation.Play(character, animations.Throw, false)
	HealthService.ApplyDamage(held, config.ThrowDamage * damageMultiplier)
	local back = -origin.LookVector
	Knockback.Throw(
		held,
		back * config.ThrowSpeed + Vector3.yAxis * config.ThrowLift,
		back * config.ThrowSpeed * 0.5,
		config.ThrowTime,
		config.ThrowSpin,
		config.ThrowKnockdownTime
	)
	passThrough(held, { character }, config.ThrowTime + 0.3)
	release()
	-- Wait until the throw has cleared the grab before clients track the landing.
	task.delay(config.ThrowTime, function()
		if held:IsDescendantOf(workspace) and held:GetAttribute("KnockedDown") and not held:GetAttribute("Grabbed") then
			local impact = ReplicatedStorage.Remotes.GroundImpact :: RemoteEvent
			impact:FireAllClients("Slam", held)
		end
	end)
end

return ShockGrab
