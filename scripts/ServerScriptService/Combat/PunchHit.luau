--!strict
-- What a normal punch does when it lands. Server only. Shared by players (PunchServer) and the counter dummy.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CombatConfig = require(ReplicatedStorage.Shared.CombatConfig)
local Block = require(ServerScriptService.Combat.Block)
local EscapeCooldown = require(ServerScriptService.Combat.EscapeCooldown)
local HealthService = require(ServerScriptService.Combat.HealthService)
local Knockback = require(ServerScriptService.Combat.Knockback)
local Ragdoll = require(ServerScriptService.Combat.Ragdoll)
local Stun = require(ServerScriptService.Combat.Stun)

local config = CombatConfig.Punch
local lastStep = #config.Damage
local animations = ReplicatedStorage.Animations.Punch

local PunchHit = {}

-- Plays ReplicatedStorage.Animations.Punch.Punch<step>, or Slam. Does nothing while its AnimationId is empty.
function PunchHit.PlayAnimation(character: Model, step: number, isSlam: boolean?)
	local animation = animations:FindFirstChild(if isSlam then "Slam" else "Punch" .. step) :: Animation?
	local animator = character:FindFirstChild("Animator", true) :: Animator?
	if not animation or animation.AnimationId == "" or not animator then
		return
	end
	local track = animator:LoadAnimation(animation)
	track.Priority = Enum.AnimationPriority.Action
	track.Looped = false
	track.Ended:Once(function()
		track:Destroy()
	end)
	track:Play()
end

-- step is the punch of the chain, 1 to 4. origin is where the attacker stands and faces.
-- isSlam turns the punch into the slam (CombatConfig.Punch.Slam).
function PunchHit.Apply(attacker: Model, targets: { Model }, origin: CFrame, step: number, isSlam: boolean?)
	local damage = if isSlam then config.Slam.Damage else config.Damage[step]
	local wasBlocked = false
	for _, target in targets do
		-- Block.Check is also called for a slam, because it reports the attack to Block.Attacked
		local isBlocked = Block.Check(target, attacker, origin.Position)
		if isBlocked and not (isSlam and config.Slam.IgnoresBlock) then
			wasBlocked = true
			continue
		end
		local dealt = HealthService.ApplyDamage(target, damage)
		if dealt > 0 then
			EscapeCooldown.CountHit(target, attacker)
		end
		if dealt > 0 and not Ragdoll.IsGettingUp(target) then
			if isSlam then
				Knockback.Slam(target, origin.LookVector)
			elseif step == lastStep then
				Knockback.Launch(target, origin.LookVector)
			else
				Stun.Apply(target, config.HitStun)
			end
		end
	end
	if wasBlocked then
		Stun.Apply(attacker, CombatConfig.Block.PunchStun)
	end
end

return PunchHit
