--!strict
-- Spawns one training dummy on every part in Workspace.DummySpawns and keeps it alive.
-- The part's attribute DummyType picks the kind: "Block", "BlockCounter", "Attack", or not set for the plain dummy.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local CombatConfig = require(ReplicatedStorage.Shared.CombatConfig)
local Ragdoll = require(ServerScriptService.Combat.Ragdoll)
local AttackingDummy = require(ServerScriptService.Dummy.AttackingDummy)
local BlockingDummy = require(ServerScriptService.Dummy.BlockingDummy)

local CHECK_INTERVAL = 0.1 -- seconds between idle checks
local MOVE_TOLERANCE = 0.5 -- studs; smaller movement does not count as being moved
local WAKE_RANGE = 15 -- studs from the dummy within which a player gets it woken up, see wakeFor
local WAKE_TIME = 0.2 -- seconds

local BLOCKING_NAMES: { [string]: string } = {
	Block = "Block Dummy",
	BlockCounter = "Counter Dummy",
}

local template = ServerStorage.Templates.Dummy :: Model
local dummies = Workspace.Dummies

-- R6 rig: HipHeight is measured from the bottom of the legs, so the leg length is added.
local function getStandCFrame(spawnPart: BasePart, dummy: Model, humanoid: Humanoid, root: BasePart): CFrame
	local leg = dummy:FindFirstChild("Left Leg") :: BasePart
	local height = leg.Size.Y + humanoid.HipHeight + root.Size.Y / 2
	return spawnPart.CFrame * CFrame.new(0, spawnPart.Size.Y / 2 + height, 0)
end

-- A player who joins after the dummy was spawned sees its first knockdown about a second late: it stands still, then falls.
-- Lending the dummy's physics to that player for a moment, before the first hit, prevents this.
-- Returns false if a player has the physics at the moment; then try again later.
local function wakeFor(player: Player, root: BasePart): boolean
	if not root:CanSetNetworkOwnership() or root:GetNetworkOwner() then
		return false
	end
	root:SetNetworkOwner(player)
	task.delay(WAKE_TIME, function()
		if root:IsDescendantOf(Workspace) and root:CanSetNetworkOwnership() then
			root:SetNetworkOwner(nil)
		end
	end)
	return true
end

-- Runs one life of the dummy. Returns when it died or was removed (for example, fell into the void).
local function runLife(spawnPart: BasePart)
	local dummy = template:Clone()
	local humanoid = dummy:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = dummy:FindFirstChild("HumanoidRootPart") :: BasePart
	local overhead = (dummy:FindFirstChild("Head") :: Instance):FindFirstChild("Overhead") :: any
	local fill = overhead.Bar.Fill :: Frame

	humanoid.MaxHealth = CombatConfig.MaxHealth
	humanoid.Health = CombatConfig.MaxHealth

	local home = getStandCFrame(spawnPart, dummy, humanoid, root)
	dummy:PivotTo(home)
	dummy.Parent = dummies
	root:SetNetworkOwner(nil)

	local animator = humanoid:FindFirstChildOfClass("Animator") :: Animator
	local idle = animator:LoadAnimation(dummy:FindFirstChild("IdleAnimation") :: Animation)
	idle.Looped = true
	idle:Play()

	local dummyType = spawnPart:GetAttribute("DummyType")
	local blockingName = BLOCKING_NAMES[dummyType :: any]
	if blockingName then
		dummy.Name = blockingName
		overhead.NameLabel.Text = blockingName
		task.spawn(BlockingDummy.Run, dummy, dummyType == "BlockCounter")
	elseif dummyType == "Attack" then
		dummy.Name = "Attack Dummy"
		overhead.NameLabel.Text = "Attack Dummy"
		task.spawn(AttackingDummy.Run, dummy, overhead.NameLabel)
	end

	local lastDisturbed = os.clock()
	local lastHealth = humanoid.Health
	local lastPosition = root.Position
	local wokenFor: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any -- forgets players who left

	humanoid.HealthChanged:Connect(function(health: number)
		if health < lastHealth then
			lastDisturbed = os.clock()
		end
		lastHealth = health
		fill.Size = UDim2.fromScale(math.clamp(health / humanoid.MaxHealth, 0, 1), 1)
	end)

	humanoid.Died:Once(function()
		Ragdoll.Apply(dummy)
	end)

	while humanoid.Health > 0 and root:IsDescendantOf(Workspace) do
		if (root.Position - lastPosition).Magnitude > MOVE_TOLERANCE then
			lastPosition = root.Position
			lastDisturbed = os.clock()
		end

		if os.clock() - lastDisturbed >= CombatConfig.Dummy.ResetDelay then
			humanoid.Health = humanoid.MaxHealth
			if (root.Position - home.Position).Magnitude > MOVE_TOLERANCE then
				root.AssemblyLinearVelocity = Vector3.zero
				root.AssemblyAngularVelocity = Vector3.zero
				dummy:PivotTo(home)
				lastPosition = root.Position
			end
			lastDisturbed = os.clock()
		end

		for _, player in Players:GetPlayers() do
			local playerRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not playerRoot or wokenFor[player] or Ragdoll.IsDown(dummy) or dummy:GetAttribute("Grabbed") then
				continue
			end
			if (playerRoot.Position - root.Position).Magnitude <= WAKE_RANGE and wakeFor(player, root) then
				wokenFor[player] = true
			end
		end

		task.wait(CHECK_INTERVAL)
	end

	task.wait(CombatConfig.Dummy.RespawnTime)
	dummy:Destroy()
end

for _, spawnPart in Workspace.DummySpawns:GetChildren() do
	if spawnPart:IsA("BasePart") then
		task.spawn(function()
			while true do
				runLife(spawnPart)
			end
		end)
	end
end
