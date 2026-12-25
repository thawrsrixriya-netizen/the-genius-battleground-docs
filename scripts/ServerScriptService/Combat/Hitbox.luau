--!strict
-- Finds the characters inside a box. Server only. Can be shared by every attack.
-- Draws the box in see-through red while CombatConfig.HitboxDebug.Visible is true.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local CombatConfig = require(ReplicatedStorage.Shared.CombatConfig)
local AttackPose = require(ServerScriptService.Combat.AttackPose)
local Ragdoll = require(ServerScriptService.Combat.Ragdoll)

local BODY_HALF = Vector3.new(1, 3, 0.5) -- studs from the centre of a standing R6 body to its sides

type Floating = {
	owner: Model, -- the only one who can hit the character
	lift: number, -- studs it floats above where it would stand
}
local floating: { [Model]: Floating } = {}

local Hitbox = {}

-- For a skill that lifts a character with the attribute Grabbed: its owner can still hit it, and hits it as if it stood on the
-- ground below, so punches reach it. Nobody else can. Call it without an owner when the character is let go.
function Hitbox.SetFloating(character: Model, owner: Model?, lift: number?)
	floating[character] = if owner then { owner = owner, lift = lift or 0 } else nil
end

local function newBox(cframe: CFrame, size: Vector3): Part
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
	return box
end

-- Shows a red box that follows the root, for attacks that check many times. Returns a function that ends it;
-- pass it true to remove the box at once, for an attacker who moves on.
function Hitbox.ShowAttached(root: BasePart, offset: CFrame, size: Vector3): (atOnce: boolean?) -> ()
	if not CombatConfig.HitboxDebug.Visible then
		return function() end
	end
	local box = newBox(root.CFrame * offset, size)
	box.Massless = true
	-- A Weld with a fixed offset looks right on every screen, even when the server sees the attacker late
	local weld = Instance.new("Weld")
	weld.Part0 = root
	weld.Part1 = box
	weld.C0 = offset
	weld.Parent = box
	box.Anchored = false
	return function(atOnce: boolean?)
		Debris:AddItem(box, if atOnce then 0 else CombatConfig.HitboxDebug.ShowTime)
	end
end

-- Checks the box once, at this moment. Returns each living character in it one time, without the attacker
-- and without characters that are knocked down, held by a skill or invisible in a lightning dash. Pass hideBox = true when ShowAttached already shows
-- the box, and includeDown = true for an attack that may hit characters that are knocked down.
-- A character set with SetFloating is returned to its owner when the place below it is in the box.
function Hitbox.GetTargets(attacker: Model, cframe: CFrame, size: Vector3, hideBox: boolean?, includeDown: boolean?): { Model }
	if CombatConfig.HitboxDebug.Visible and not hideBox then
		Debris:AddItem(newBox(cframe, size), CombatConfig.HitboxDebug.ShowTime)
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
		if not humanoid or humanoid.Health <= 0 or character:GetAttribute("Vanished") then
			continue
		end
		local lifted = floating[character]
		if character:GetAttribute("Grabbed") and not (lifted and lifted.owner == attacker) then
			continue
		end
		if includeDown or not Ragdoll.IsDown(character) then
			found[character] = true
			table.insert(targets, character)
		end
	end
	for character, lifted in floating do
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if lifted.owner ~= attacker or found[character] or not root or not humanoid or humanoid.Health <= 0 then
			continue
		end
		local offset = cframe:PointToObjectSpace(root.Position - Vector3.yAxis * lifted.lift)
		local reach = size / 2 + BODY_HALF
		if math.abs(offset.X) <= reach.X and math.abs(offset.Y) <= reach.Y and math.abs(offset.Z) <= reach.Z then
			table.insert(targets, character)
		end
	end
	return targets
end

-- Keeps checking a box that moves and turns with the attacker, until it touches someone or endsAt (os.clock) is reached.
-- getRoot returns the attacker's root, or nil to cancel. accept can leave out targets: it gets the target and where the
-- attacker is, and returns false to ignore that target for now.
-- includeDown works as in GetTargets. Returns the targets and where the attacker was at that moment.
function Hitbox.Follow(
	attacker: Model,
	offset: CFrame,
	size: Vector3,
	endsAt: number,
	getRoot: (Model) -> BasePart?,
	accept: ((Model, CFrame) -> boolean)?,
	includeDown: boolean?
): ({ Model }, CFrame?)
	local firstRoot = getRoot(attacker)
	if not firstRoot then
		return {}, nil
	end
	local hideBox = Hitbox.ShowAttached(firstRoot, offset, size)
	local targets: { Model } = {}
	local origin: CFrame? = nil
	repeat
		local root = getRoot(attacker)
		if not root then
			break
		end
		local current = AttackPose.Get(attacker) or root.CFrame
		origin = current
		targets = {}
		for _, target in Hitbox.GetTargets(attacker, current * offset, size, true, includeDown) do
			if not accept or accept(target, current) then
				table.insert(targets, target)
			end
		end
		if #targets > 0 then
			break
		end
		RunService.Heartbeat:Wait()
	until os.clock() >= endsAt
	hideBox()
	return targets, origin
end

return Hitbox
