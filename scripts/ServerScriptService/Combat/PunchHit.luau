--!strict
-- What a normal punch does when it lands. Server only. Shared by players (PunchServer) and the counter dummy.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CombatConfig = require(ReplicatedStorage.Shared.CombatConfig)
local Block = require(ServerScriptService.Combat.Block)
local Counter = require(ServerScriptService.Combat.Counter)
local EscapeCooldown = require(ServerScriptService.Combat.EscapeCooldown)
local HealthService = require(ServerScriptService.Combat.HealthService)
local Knockback = require(ServerScriptService.Combat.Knockback)
local LightningMode = require(ServerScriptService.Combat.Skills.LightningMode)
local Ragdoll = require(ServerScriptService.Combat.Ragdoll)
local Stun = require(ServerScriptService.Combat.Stun)

local config = CombatConfig.Punch
local lastStep = #config.Damage
local animations = ReplicatedStorage.Animations.Punch
local swipeRemote = ReplicatedStorage.Remotes.PunchSwipe :: RemoteEvent
local slamRemote = ReplicatedStorage.Remotes.SlamSwipe :: RemoteEvent
local uppercutRemote = ReplicatedStorage.Remotes.UppercutSwipe :: RemoteEvent

-- Special versions of the last punch. Each has its own numbers in CombatConfig.Punch and its own animation.
export type Finisher = "Slam" | "Uppercut"

local PunchHit = {}

-- Plays ReplicatedStorage.Animations.Punch.Punch<step>, Slam or Uppercut, if its AnimationId is not empty.
-- A normal punch also shows the electric claws, and a swipe while it has no animation (SwipeEffect on the clients).
-- The slam and the uppercut each have their own lightning, and a movement while they have no animation (SlamEffect and
-- UppercutEffect on the clients).
function PunchHit.PlayAnimation(character: Model, step: number, finisher: Finisher?)
	if not finisher then
		swipeRemote:FireAllClients(character, step)
	elseif finisher == "Slam" then
		slamRemote:FireAllClients(character)
	elseif finisher == "Uppercut" then
		uppercutRemote:FireAllClients(character)
	end
	local animation = animations:FindFirstChild(finisher or "Punch" .. step) :: Animation?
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
-- finisher turns the punch into the slam or the uppercut.
function PunchHit.Apply(attacker: Model, targets: { Model }, origin: CFrame, step: number, finisher: Finisher?)
	if Counter.Check(targets, attacker, config.Counterable) then
		return
	end
	local special = if finisher == "Slam" then config.Slam elseif finisher == "Uppercut" then config.Uppercut else nil
	local damage = (if special then special.Damage else config.Damage[step]) * LightningMode.GetPunchMultiplier(attacker)
	local ignoresBlock = special ~= nil and special.IgnoresBlock
	local hitsDown = finisher == "Slam" and config.Slam.HitsDown
	local wasBlocked, hasHit = false, false
	for _, target in targets do
		-- Block.Check is also called for an attack that ignores blocks, because it reports the attack to Block.Attacked
		local isBlocked = Block.Check(target, attacker, origin.Position)
		if isBlocked and not ignoresBlock then
			wasBlocked = true
			continue
		end
		if LightningMode.TryDodge(target, attacker) then
			continue
		end
		local dealt = HealthService.ApplyDamage(target, damage)
		if dealt > 0 then
			(game:GetService("ReplicatedStorage"):WaitForChild("TGBPunchRecoil") :: RemoteEvent):FireAllClients(target, attacker)
			hasHit = true
			EscapeCooldown.CountHit(target, attacker)
		end
		if dealt > 0 and (hitsDown or not Ragdoll.IsGettingUp(target)) then
			if finisher == "Slam" then
				Knockback.Slam(target, origin.LookVector)
			elseif finisher == "Uppercut" then
				Knockback.Uppercut(target, origin.LookVector)
			elseif step == lastStep then
				Knockback.Launch(target, origin.LookVector)
			else
				Stun.Apply(target, config.HitStun)
			end
		end
	end
	if hasHit then
		LightningMode.CountPunch(attacker)
	end
	if wasBlocked then
		Stun.Apply(attacker, CombatConfig.Block.PunchStun)
	end
end

return PunchHit
