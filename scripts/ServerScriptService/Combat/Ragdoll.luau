--!strict
-- Makes an R6 character go limp: for good when it dies, or for a short time when it is knocked down. Server only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Shared.CombatConfig)

local SWING_LIMIT = 70 -- degrees each limb can swing
local TOPPLE_SPEED = 3 -- radians per second, tips a dead body backwards
local STAND_LIFT = 2.5 -- studs from the root of a lying R6 body to the root of a standing one

type Knockdown = {
	endsAt: number,
	restore: () -> (),
}

local knockdowns: { [Model]: Knockdown } = {}

local Ragdoll = {}

local function newAttachment(part: BasePart, cframe: CFrame): Attachment
	local attachment = Instance.new("Attachment")
	attachment.CFrame = cframe
	attachment.Parent = part
	return attachment
end

-- A living Humanoid keeps turning limb collisions off, so limbs would sink into the floor.
-- This invisible copy of the limb collides instead.
local function newCollider(part: BasePart): BasePart
	local collider = Instance.new("Part")
	collider.Name = "RagdollCollider"
	collider.Size = part.Size
	collider.CFrame = part.CFrame
	collider.Transparency = 1
	collider.Massless = true
	collider.CanQuery = false
	collider.CanTouch = false

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = part
	weld.Part1 = collider
	weld.Parent = collider

	collider.Parent = part
	return collider
end

-- Swaps the joints for ball sockets. Returns a function that puts the joints back.
local function loosen(character: Model): () -> ()
	local undo: { () -> () } = {}
	local humanoid = character:FindFirstChildOfClass("Humanoid")

	for _, motor in character:GetDescendants() do
		-- RootJoint stays: it holds HumanoidRootPart to the torso
		if not motor:IsA("Motor6D") or motor.Name == "RootJoint" or not motor.Enabled then
			continue
		end
		local part0, part1 = motor.Part0, motor.Part1
		if not part0 or not part1 then
			continue
		end

		local socket = Instance.new("BallSocketConstraint")
		local attachment0 = newAttachment(part0, motor.C0)
		local attachment1 = newAttachment(part1, motor.C1)
		socket.Attachment0 = attachment0
		socket.Attachment1 = attachment1
		socket.LimitsEnabled = true
		socket.UpperAngle = SWING_LIMIT
		socket.Parent = part1

		local isAlive = humanoid ~= nil and humanoid.Health > 0
		local collider = if isAlive and part1.Name ~= "Head" then newCollider(part1) else nil

		local noCollision = Instance.new("NoCollisionConstraint")
		noCollision.Part0 = part0
		noCollision.Part1 = collider or part1
		noCollision.Parent = part1

		local couldCollide = part1.CanCollide
		part1.CanCollide = true
		motor.Enabled = false

		table.insert(undo, function()
			motor.Enabled = true
			part1.CanCollide = couldCollide
			socket:Destroy()
			noCollision:Destroy()
			if collider then
				collider:Destroy()
			end
			attachment0:Destroy()
			attachment1:Destroy()
		end)
	end

	return function()
		for _, step in undo do
			step()
		end
	end
end

-- Loose limbs would each get their own physics owner, which makes the body freeze in the air.
-- This keeps the whole body with its player, or with the server for dummies.
local function keepOwner(character: Model)
	local owner = Players:GetPlayerFromCharacter(character)
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") and part:CanSetNetworkOwnership() then
			part:SetNetworkOwner(owner)
		end
	end
end

-- Puts a lying character on its feet. Left to itself, the Humanoid can throw the body into the air.
local function standUp(character: Model)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	-- On its back it rises facing its feet, on its front it rises facing its head
	local up, look = root.CFrame.UpVector, root.CFrame.LookVector
	local isLying = math.abs(up.Y) < 0.7
	local facing = if not isLying then look elseif look.Y > 0 then -up else up
	facing = Vector3.new(facing.X, 0, facing.Z)
	if facing.Magnitude < 0.01 then
		facing = Vector3.zAxis
	end

	local position = root.Position + Vector3.yAxis * (if isLying then STAND_LIFT else 0)
	character:PivotTo(CFrame.lookAlong(position, facing.Unit))
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
end

-- For dead characters only. Cannot be undone.
function Ragdoll.Apply(character: Model)
	loosen(character)

	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.AssemblyAngularVelocity += root.CFrame.RightVector * TOPPLE_SPEED
	end
end

-- True while the character lies limp. Hitbox skips such characters, so no attack can hit them.
function Ragdoll.IsDown(character: Model): boolean
	return character:GetAttribute("KnockedDown") == true
end

-- True for a short time after a knockdown. Attacks may deal damage then, but must not stun or knock back.
function Ragdoll.IsGettingUp(character: Model): boolean
	return character:GetAttribute("GettingUp") == true
end

-- Makes a living character limp, then lets it get up again. Does not stop it from attacking: use Stun for that.
-- A new knockdown never shortens one that is already running. Does nothing to a character with the attribute SuperArmor.
function Ragdoll.Knockdown(character: Model, duration: number)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or character:GetAttribute("SuperArmor") then
		return
	end

	local endsAt = os.clock() + duration
	local current = knockdowns[character]
	if current then
		current.endsAt = math.max(current.endsAt, endsAt)
		return
	end

	local requiredNeck = humanoid.RequiresNeck
	humanoid.RequiresNeck = false -- otherwise the loose neck kills the character
	humanoid.PlatformStand = true
	character:SetAttribute("KnockedDown", true)
	local tighten = loosen(character)
	keepOwner(character)

	local knockdown: Knockdown = {
		endsAt = endsAt,
		restore = function()
			tighten()
			keepOwner(character)
			standUp(character)
			humanoid.PlatformStand = false
			humanoid.RequiresNeck = requiredNeck
		end,
	}
	knockdowns[character] = knockdown

	task.spawn(function()
		while os.clock() < knockdown.endsAt do
			task.wait(knockdown.endsAt - os.clock())
		end
		-- Ragdoll.GetUp may have ended it already
		if knockdowns[character] == knockdown then
			Ragdoll.GetUp(character)
		end
	end)
end

-- Ends a running knockdown at once. The character counts as getting up for GetUpTime, as after any knockdown,
-- unless isUnprotected is true: then the next hit can stun it again.
function Ragdoll.GetUp(character: Model, isUnprotected: boolean?)
	local knockdown = knockdowns[character]
	if not knockdown then
		return
	end
	knockdowns[character] = nil
	-- Died while knocked down: stay limp
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		knockdown.restore()
		if isUnprotected then
			character:SetAttribute("KnockedDown", nil)
			return
		end
		character:SetAttribute("GettingUp", true)
		character:SetAttribute("KnockedDown", nil)
		task.delay(CombatConfig.Punch.GetUpTime, function()
			character:SetAttribute("GettingUp", nil)
		end)
	end
end

return Ragdoll
