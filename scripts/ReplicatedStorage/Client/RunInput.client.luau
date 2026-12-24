--!strict
-- The run button turns run mode on and off. A dash while walking and every escape dash turn it on. The server changes the speed (see ServerScriptService.Combat.RunServer).
-- Also plays ReplicatedStorage.Animations.Movement.Run while this player really runs. Nothing plays while its AnimationId is empty.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")

local runAction = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("CombatContext"):WaitForChild("Run") :: InputAction
local runRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Run") :: RemoteEvent
local escapeRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("EscapeDash") :: RemoteEvent
local runAnimation = ReplicatedStorage:WaitForChild("Animations"):WaitForChild("Movement"):WaitForChild("Run") :: Animation
local player = Players.LocalPlayer :: Player

local isOn = false

local function setOn(value: boolean)
	if value ~= isOn then
		isOn = value
		runRemote:FireServer(value)
	end
end

runAction.Pressed:Connect(function()
	setOn(not isOn)
end)

-- A dash started while walking turns run mode on. DashInput sets these attributes at the start of every normal dash,
-- so a refused dash does not count.
local function onDash()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.MoveDirection.Magnitude > 0.1 then
		setOn(true)
	end
end

player:GetAttributeChangedSignal("MainDashReadyAt"):Connect(onDash)
player:GetAttributeChangedSignal("SideDashReadyAt"):Connect(onDash)
player:GetAttributeChangedSignal("LightningDashAt"):Connect(onDash)

-- The server allowed an escape dash. The player was lying down, so this counts without any movement key
escapeRemote.OnClientEvent:Connect(function()
	setOn(true)
end)

local track: AnimationTrack? = nil
local trackOwner: Humanoid? = nil

local function isRunning(humanoid: Humanoid): boolean
	return isOn
		and humanoid.Health > 0
		and humanoid.WalkSpeed > StarterPlayer.CharacterWalkSpeed -- false while a slowdown pauses the run
		and humanoid.MoveDirection.Magnitude > 0.1
		and humanoid:GetState() == Enum.HumanoidStateType.Running
end

RunService.Heartbeat:Connect(function()
	if runAnimation.AnimationId == "" then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid ~= trackOwner then
		track, trackOwner = nil, humanoid
	end
	if not humanoid then
		return
	end
	if not track then
		local animator = humanoid:FindFirstChildOfClass("Animator")
		if not animator then
			return
		end
		local loaded = animator:LoadAnimation(runAnimation)
		loaded.Priority = Enum.AnimationPriority.Movement -- above the default walk, below every attack
		loaded.Looped = true
		track = loaded
	end
	local shouldPlay = isRunning(humanoid)
	if track and track.IsPlaying ~= shouldPlay then
		if shouldPlay then
			track:Play()
		else
			track:Stop()
		end
	end
end)
