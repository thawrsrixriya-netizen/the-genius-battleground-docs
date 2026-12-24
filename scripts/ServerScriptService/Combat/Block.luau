--!strict
-- Blocking: stops attacks that come from the front. Server only. Used by players and by the blocking dummies.
-- Every attack must call Block.Check for each target before it deals damage.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local CombatConfig = require(ReplicatedStorage.Shared.CombatConfig)
local MoveSpeed = require(ServerScriptService.Combat.MoveSpeed)
local Ragdoll = require(ServerScriptService.Combat.Ragdoll)
local LightningMode = require(ServerScriptService.Combat.Skills.LightningMode)
local Stun = require(ServerScriptService.Combat.Stun)

local config = CombatConfig.Block
local animation = ReplicatedStorage.Animations.Block.Hold :: Animation

type BlockState = {
	stop: (() -> ())?, -- set while the block is up; takes it down
}

-- Characters that want to block. The block itself is up only while they are able to.
local held: { [Model]: BlockState } = {}

local attacked = Instance.new("BindableEvent")

local Block = {}

-- Fires for every attack that reaches a character, blocked or not: (target: Model, attacker: Model)
Block.Attacked = attacked.Event

local function canBlock(character: Model): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil
		and humanoid.Health > 0
		and character:IsDescendantOf(Workspace)
		and not Stun.IsStunned(character)
		and not Ragdoll.IsDown(character)
		and character:GetAttribute("Dashing") == nil
		and character:GetAttribute("Punching") == nil
		and character:GetAttribute("UsingSkill") == nil
end

-- Stands in for the missing animation, so it is visible who is blocking.
local function newShield(root: BasePart): Part
	local shield = Instance.new("Part")
	shield.Name = "BlockShield"
	shield.Size = Vector3.new(4, 5, 0.2)
	shield.Color = Color3.fromRGB(0, 140, 255)
	shield.Material = Enum.Material.SmoothPlastic
	shield.Transparency = 0.6
	shield.CanCollide = false
	shield.CanQuery = false
	shield.CanTouch = false
	shield.CastShadow = false
	shield.Massless = true
	local weld = Instance.new("Weld")
	weld.Part0 = root
	weld.Part1 = shield
	weld.C0 = CFrame.new(0, 0, -1.5)
	weld.Parent = shield
	return shield
end

-- Plays ReplicatedStorage.Animations.Block.Hold. Does nothing while its AnimationId is empty.
local function playAnimation(character: Model): AnimationTrack?
	local animator = character:FindFirstChild("Animator", true) :: Animator?
	if animation.AnimationId == "" or not animator then
		return nil
	end
	local track = animator:LoadAnimation(animation)
	track.Priority = Enum.AnimationPriority.Action
	track.Looped = true
	track.Ended:Once(function()
		track:Destroy()
	end)
	track:Play()
	return track
end

local function raise(character: Model): () -> ()
	local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local track = playAnimation(character)
	local shield: Part? = nil
	if config.ShowShield and root then
		shield = newShield(root);
		(shield :: Part).Parent = character
	end
	MoveSpeed.Set(humanoid, "Block", config.WalkSpeedMultiplier)
	character:SetAttribute("Blocking", true)

	return function()
		MoveSpeed.Set(humanoid, "Block", nil)
		character:SetAttribute("Blocking", nil)
		if track then
			track:Stop()
		end
		if shield then
			shield:Destroy()
		end
	end
end

local function update(character: Model, state: BlockState)
	local able = canBlock(character)
	if able and not state.stop then
		state.stop = raise(character)
	elseif not able and state.stop then
		state.stop()
		state.stop = nil
	end
end

-- Keeps the block up until Release. It drops while the character is stunned, knocked down, punching or dashing,
-- and comes back by itself.
function Block.Hold(character: Model)
	if held[character] then
		return
	end
	local state: BlockState = { stop = nil }
	held[character] = state
	update(character, state)
end

function Block.Release(character: Model)
	local state = held[character]
	held[character] = nil
	if state and state.stop then
		state.stop()
	end
end

function Block.IsBlocking(character: Model): boolean
	return character:GetAttribute("Blocking") == true and canBlock(character)
end

-- Call once for each target of an attack, before damage. origin is where the attacker is.
-- Returns true when the target blocks it: then deal no damage, stun or knockback, and stun the attacker instead.
function Block.Check(target: Model, attacker: Model, origin: Vector3): boolean
	attacked:Fire(target, attacker)
	local root = target:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or not Block.IsBlocking(target) then
		return false
	end
	local flat = Vector3.new(1, 0, 1)
	local toAttacker = (origin - root.Position) * flat
	local look = root.CFrame.LookVector * flat
	if toAttacker.Magnitude < 0.01 or look.Magnitude < 0.01 then
		return true
	end
	local frontAngle = math.min(config.FrontAngle * LightningMode.GetBlockAngleMultiplier(target), 360)
	return look.Unit:Dot(toAttacker.Unit) >= math.cos(math.rad(frontAngle / 2))
end

RunService.Heartbeat:Connect(function()
	for character, state in held do
		if character:IsDescendantOf(Workspace) then
			update(character, state)
		else
			Block.Release(character)
		end
	end
end)

return Block
