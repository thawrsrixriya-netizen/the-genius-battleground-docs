--!strict
-- Makes a dummy punch any player who comes close, at a steady rhythm, for practising blocks and counters. It does not walk.
-- It throws punches 1 to 4 like a player. The fourth is in turn the normal one, a slam and an uppercut.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local CombatConfig = require(ReplicatedStorage.Shared.CombatConfig)
local Hitbox = require(ServerScriptService.Combat.Hitbox)
local PunchHit = require(ServerScriptService.Combat.PunchHit)
local Ragdoll = require(ServerScriptService.Combat.Ragdoll)
local Stun = require(ServerScriptService.Combat.Stun)

local config = CombatConfig.Dummy
local punchConfig = CombatConfig.Punch
local lastStep = #punchConfig.Damage

local WARNING_COLOR = Color3.fromRGB(255, 70, 70)
local FINISHERS: { PunchHit.Finisher | false } = { false, "Slam", "Uppercut" } -- false: the normal fourth punch

local AttackingDummy = {}

local function face(dummy: Model, root: BasePart, direction: Vector3)
	local flat = direction * Vector3.new(1, 0, 1)
	if flat.Magnitude > 0.01 then
		dummy:PivotTo(CFrame.lookAlong(root.Position, flat.Unit))
	end
end

-- The closest player in range who can be hit right now.
local function findTarget(root: BasePart): BasePart?
	local nearest: BasePart? = nil
	local nearestDistance = config.AttackRange
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local targetRoot = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not character or not humanoid or humanoid.Health <= 0 or not targetRoot then
			continue
		end
		if Ragdoll.IsDown(character) or character:GetAttribute("Vanished") or character:GetAttribute("Grabbed") then
			continue
		end
		local distance = (targetRoot.Position - root.Position).Magnitude
		if distance <= nearestDistance then
			nearest, nearestDistance = targetRoot, distance
		end
	end
	return nearest
end

-- Runs until the dummy dies or is removed. label shows its name and turns red before each punch.
function AttackingDummy.Run(dummy: Model, label: TextLabel)
	local humanoid = dummy:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = dummy:FindFirstChild("HumanoidRootPart") :: BasePart
	local homeLook = root.CFrame.LookVector
	local labelColor = label.TextColor3
	local step, finisherIndex = 0, 0
	local nextHitAt = 0 -- os.clock() time

	local function isAlive(): boolean
		return humanoid.Health > 0 and dummy:IsDescendantOf(Workspace)
	end
	local function canAct(): boolean
		return isAlive() and not Stun.IsStunned(dummy) and not Ragdoll.IsDown(dummy)
	end
	-- Keeps turning to the target. Returns false when the dummy was hit or everyone left.
	local function aimUntil(time: number): boolean
		while true do
			local target = if canAct() then findTarget(root) else nil
			if not target then
				return false
			end
			face(dummy, root, target.Position - root.Position)
			if os.clock() >= time then
				return true
			end
			task.wait()
		end
	end

	-- The special version of the next punch, if it has one, and the seconds from its start to its hitbox
	local function getNext(): (PunchHit.Finisher?, number)
		local finisher: PunchHit.Finisher? = nil
		if step % lastStep + 1 == lastStep then
			finisher = FINISHERS[finisherIndex % #FINISHERS + 1] or nil
		end
		return finisher, if finisher == "Uppercut" then punchConfig.Uppercut.HitDelay else punchConfig.HitDelay
	end

	local function punch()
		local finisher, hitDelay = getNext()
		step = step % lastStep + 1
		if step == lastStep then
			finisherIndex = finisherIndex % #FINISHERS + 1
		end
		PunchHit.PlayAnimation(dummy, step, finisher)
		task.wait(hitDelay)
		if not canAct() then
			return
		end
		local special = if finisher == "Slam" then punchConfig.Slam elseif finisher == "Uppercut" then punchConfig.Uppercut else nil
		local drop = if special then special.HitboxDrop else 0
		local size = if special then special.HitboxSize else punchConfig.HitboxSize
		local origin = root.CFrame
		local box = origin * CFrame.new(0, -drop, -punchConfig.HitboxDistance)
		PunchHit.Apply(dummy, Hitbox.GetTargets(dummy, box, size), origin, step, finisher)
	end

	while isAlive() do
		if canAct() and findTarget(root) then
			-- At least one whole warning, also for someone who has just come near
			nextHitAt = math.max(nextHitAt, os.clock() + config.AttackWarning)
			if aimUntil(nextHitAt - config.AttackWarning) then
				label.TextColor3 = WARNING_COLOR
				local _, hitDelay = getNext()
				if aimUntil(nextHitAt - hitDelay) then
					punch()
					nextHitAt += config.AttackInterval
				end
				label.TextColor3 = labelColor
			end
			if canAct() and not findTarget(root) then
				face(dummy, root, homeLook)
			end
		end
		task.wait()
	end
end

return AttackingDummy
