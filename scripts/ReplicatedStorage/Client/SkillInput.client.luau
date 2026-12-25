--!strict
-- Sends skill presses to the server and shows this player's skills and their cooldowns on the combat HUD.
-- A slot works once ReplicatedStorage.Inputs.CombatContext.Skill<slot> exists. Its touch button is CombatGui.Skill<slot>Button.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CharacterKits = require(Shared:WaitForChild("CharacterKits"))
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local CombatHud = require(ReplicatedStorage:WaitForChild("Client"):WaitForChild("CombatHud"))

local context = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("CombatContext")
local skillRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Skill") :: RemoteEvent
local player = Players.LocalPlayer :: Player
local combatGui = player:WaitForChild("PlayerGui"):WaitForChild("CombatGui")

local BACK_SHARE = 0.5 -- how much of the movement input must point back, 0 to 1, so S together with A or D counts too

-- Where "back" is, seen from the camera, while the player holds S or pulls the thumbstick back. Otherwise nil.
local function getBackHeading(): Vector3?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local camera = Workspace.CurrentCamera
	if not humanoid or not camera or humanoid.MoveDirection.Magnitude < 0.1 then
		return nil
	end
	local _, yaw = camera.CFrame:ToOrientation()
	local back = CFrame.fromOrientation(0, yaw, 0).ZVector
	return if humanoid.MoveDirection.Unit:Dot(back) >= BACK_SHARE then back else nil
end

local function setUp(slot: string, skill: CharacterKits.Skill)
	local hudSlot = slot :: CombatHud.SlotName
	CombatHud.SetSlot(hudSlot, skill.DisplayName)

	local action = context:WaitForChild("Skill" .. slot) :: InputAction
	action.Pressed:Connect(function()
		skillRemote:FireServer(slot, getBackHeading())
	end)

	-- The server sets this when it accepts the press
	local attribute = `Skill{slot}ReadyAt`
	local function updateCooldown()
		local readyAt = player:GetAttribute(attribute)
		if type(readyAt) == "number" then
			CombatHud.ShowSlotCooldown(hudSlot, readyAt, (CombatConfig.Skills :: any)[skill.Id].Cooldown)
		end
	end
	player:GetAttributeChangedSignal(attribute):Connect(updateCooldown)
	updateCooldown()

	-- Set by the server while a skill stays on, such as a mode
	local activeAttribute = `Skill{slot}ActiveUntil`
	local function updateActive()
		CombatHud.ShowSlotActive(hudSlot, player:GetAttribute(activeAttribute) :: number?)
	end
	player:GetAttributeChangedSignal(activeAttribute):Connect(updateActive)
	updateActive()

	-- The binding must point at this player's own copy of the button, not the one in StarterGui
	local button = combatGui:WaitForChild(`Skill{slot}Button`) :: TextButton
	local touchBinding = action:WaitForChild("Touch") :: InputBinding
	touchBinding.UIButton = button
	local function updateButton()
		button.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateButton)
	updateButton()
end

-- A skill started while still rising from a jump ends the rise, so the player falls at once. The server keeps them from
-- moving sideways (SkillCast.Freeze). This part is here because each client simulates its own body.
local function onCharacter(character: Model)
	character:GetAttributeChangedSignal("UsingSkill"):Connect(function()
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root or character:GetAttribute("UsingSkill") == nil then
			return
		end
		local velocity = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(velocity.X, math.min(velocity.Y, 0), velocity.Z)
	end)
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then
	onCharacter(player.Character)
end

for slot, skill in CharacterKits.GetKit(player) do
	task.spawn(setUp, slot, skill)
end
