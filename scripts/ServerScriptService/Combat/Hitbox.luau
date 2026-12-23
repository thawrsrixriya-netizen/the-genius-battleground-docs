--!strict
-- Finds the characters inside a box. Server only. Can be shared by every attack.
-- Draws the box in see-through red while CombatConfig.HitboxDebug.Visible is true.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local CombatConfig = require(ReplicatedStorage.Shared.CombatConfig)
local Ragdoll = require(ServerScriptService.Combat.Ragdoll)

local Hitbox = {}

local function draw(cframe: CFrame, size: Vector3)
	local box = Instance.new("Part")
	box.Name = "HitboxDebug"
	box.Anchored = true
	box.CanCollide = false
	box.CanQuery = false
	box.CanTouch = false
	box.CastShadow = false
	box.Material = Enum.Material.SmoothPlastic
	box.Color = Color3.new(1, 0, 0)
	box.Transparency = 0.6
	box.Size = size
	box.CFrame = cframe
	box.Parent = Workspace
	Debris:AddItem(box, CombatConfig.HitboxDebug.ShowTime)
end

-- Checks the box once, at this moment. Returns each living character in it one time, without the attacker
-- and without characters that are knocked down.
function Hitbox.GetTargets(attacker: Model, cframe: CFrame, size: Vector3): { Model }
	if CombatConfig.HitboxDebug.Visible then
		draw(cframe, size)
	end

	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { attacker }

	local found: { [Model]: boolean } = {}
	local targets: { Model } = {}
	for _, part in Workspace:GetPartBoundsInBox(cframe, size, params) do
		local character = part:FindFirstAncestorOfClass("Model")
		if not character or found[character] then
			continue
		end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 and not Ragdoll.IsDown(character) then
			found[character] = true
			table.insert(targets, character)
		end
	end
	return targets
end

return Hitbox
