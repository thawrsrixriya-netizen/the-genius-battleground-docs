--!strict
-- Makes a dummy block all the time. With counters = true it also punches back once each time it is attacked.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local CombatConfig = require(ReplicatedStorage.Shared.CombatConfig)
local Block = require(ServerScriptService.Combat.Block)
local Hitbox = require(ServerScriptService.Combat.Hitbox)
local PunchHit = require(ServerScriptService.Combat.PunchHit)
local Ragdoll = require(ServerScriptService.Combat.Ragdoll)
local Stun = require(ServerScriptService.Combat.Stun)

local punchConfig = CombatConfig.Punch
local counterStep = #punchConfig.Damage -- the last punch of the chain, which knocks down

local BlockingDummy = {}

local function face(dummy: Model, root: BasePart, direction: Vector3)
	local flat = direction * Vector3.new(1, 0, 1)
	if flat.Magnitude > 0.01 then
		dummy:PivotTo(CFrame.lookAlong(root.Position, flat.Unit))
	end
end

-- Runs until the dummy dies or is removed.
function BlockingDummy.Run(dummy: Model, counters: boolean)
	local humanoid = dummy:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = dummy:FindFirstChild("HumanoidRootPart") :: BasePart
	local homeLook = root.CFrame.LookVector
	local attacker: Model? = nil

	local function isAlive(): boolean
		return humanoid.Health > 0 and dummy:IsDescendantOf(Workspace)
	end
	local function canAct(): boolean
		return isAlive() and not Stun.IsStunned(dummy) and not Ragdoll.IsDown(dummy)
	end

	-- One punch, the same as the last punch of a player's chain, so it knocks the target down.
	-- The block is down for punchConfig.Interval.
	local function punchBack(target: Model)
		local targetRoot = target:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not targetRoot then
			return
		end
		Block.Release(dummy)
		face(dummy, root, targetRoot.Position - root.Position)
		PunchHit.PlayAnimation(dummy, counterStep)
		task.wait(punchConfig.HitDelay)
		if canAct() then
			local origin = root.CFrame
			local box = origin * CFrame.new(0, 0, -punchConfig.HitboxDistance)
			PunchHit.Apply(dummy, Hitbox.GetTargets(dummy, box, punchConfig.HitboxSize), origin, counterStep)
			task.wait(punchConfig.Interval - punchConfig.HitDelay)
		end
		if canAct() then
			face(dummy, root, homeLook)
		end
		Block.Hold(dummy)
	end

	Block.Hold(dummy)
	local connection: RBXScriptConnection? = nil
	if counters then
		connection = Block.Attacked:Connect(function(target: Model, from: Model)
			if target == dummy then
				attacker = from
			end
		end)
	end

	while isAlive() do
		if attacker and canAct() then
			task.wait(CombatConfig.Dummy.CounterDelay)
			-- Hit again during the delay: wait until it can act, and still answer only once
			if canAct() then
				local target = attacker :: Model
				attacker = nil
				punchBack(target)
			end
		end
		task.wait()
	end

	if connection then
		connection:Disconnect()
	end
	Block.Release(dummy)
end

return BlockingDummy
