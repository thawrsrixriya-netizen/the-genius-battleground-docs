--!strict
-- Shift lock: the mouse turns the camera and the character faces where the camera looks. Shift turns it on and off.
-- Replaces Roblox's own shift lock (StarterPlayer.EnableMouseLockOption is off), which players must first allow in their settings.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local CombatConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CombatConfig"))

local shiftLockAction = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("CombatContext"):WaitForChild("ShiftLock") :: InputAction
local gameSettings = UserSettings():GetService("UserGameSettings")
local player = Players.LocalPlayer :: Player
local gui = player:WaitForChild("PlayerGui"):WaitForChild("ShiftLockGui") :: ScreenGui

local STEP_NAME = "ShiftLock"
local FIRST_PERSON_DISTANCE = 1 -- studs between the camera and its focus below which the view counts as first person
local WALL_CHECK = 2 -- studs behind the focus in which a wall, not the zoom, may be what holds the camera close

local isOn = false
local isFirstPerson = false
local currentHumanoid: Humanoid? = nil
local isTurnStopped = false -- true while this script has AutoRotate turned off on currentHumanoid

-- A stunned, held or skill-using character must not turn with the camera. While knocked down it lies limp and cannot turn anyway.
local function cannotTurn(character: Model): boolean
	return character:GetAttribute("Stunned") == true
		or character:GetAttribute("Grabbed") == true
		or character:GetAttribute("UsingSkill") ~= nil
end

local function updateTurning(character: Model, humanoid: Humanoid, root: BasePart)
	if isOn and cannotTurn(character) then
		humanoid.AutoRotate = false
		isTurnStopped = true
	elseif isTurnStopped and not root:FindFirstChild("DashAttachment") then
		-- During a dash, DashInput controls AutoRotate
		humanoid.AutoRotate = true
		isTurnStopped = false
	end
end

local function updateFirstPerson(camera: Camera, character: Model)
	local focus = camera.Focus.Position
	if (camera.CFrame.Position - focus).Magnitude >= FIRST_PERSON_DISTANCE then
		isFirstPerson = false
	elseif not isFirstPerson then
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { character }
		isFirstPerson = Workspace:Raycast(focus, -camera.CFrame.LookVector * WALL_CHECK, params) == nil
	end
end

-- Runs just before the default camera script, which adds Humanoid.CameraOffset to the point it looks at.
local function update()
	-- Set every frame: the default camera script changes both in first person and while the right mouse button is held
	UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	gameSettings.RotationType = Enum.RotationType.CameraRelative

	local camera = Workspace.CurrentCamera
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if humanoid ~= currentHumanoid then
		currentHumanoid = humanoid
		isTurnStopped = false
	end
	if not camera or not character or not humanoid or not root then
		return
	end

	updateTurning(character, humanoid, root)
	updateFirstPerson(camera, character)

	-- CameraOffset is relative to the followed part, which may lie on the ground or face elsewhere, so it is converted
	local followed = root
	if humanoid:GetState() == Enum.HumanoidStateType.Dead then
		followed = (character:FindFirstChild("Head") or root) :: BasePart
	end
	local offset = if isFirstPerson then Vector3.zero else CombatConfig.ShiftLock.CameraOffset
	humanoid.CameraOffset = followed.CFrame:VectorToObjectSpace(camera.CFrame:VectorToWorldSpace(offset))
end

local function setOn(value: boolean)
	isOn = value
	gui.Enabled = value
	UserInputService.MouseIconEnabled = not value
	if value then
		RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Camera.Value - 1, update)
		return
	end

	RunService:UnbindFromRenderStep(STEP_NAME)
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	gameSettings.RotationType = Enum.RotationType.MovementRelative
	local humanoid = currentHumanoid
	if humanoid then
		humanoid.CameraOffset = Vector3.zero
		local character = humanoid.Parent
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if character and root then
			updateTurning(character :: Model, humanoid, root :: BasePart)
		end
	end
end

shiftLockAction.Pressed:Connect(function()
	setOn(not isOn)
end)
