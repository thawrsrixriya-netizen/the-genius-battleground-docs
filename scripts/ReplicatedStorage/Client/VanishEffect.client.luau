--!strict
-- Hides characters during a lightning dash or the dash of a skill, on this screen only. Looks only: the server decides who can be hit.
-- Other players: the character attribute Vanished, set by the server. This player: the Player attribute Vanishing, set by
-- DashInput, so it does not wait for the network. In the dash of a skill the server moves this player, so there the character
-- attribute SkillHidden is right: it arrives together with the movement.
-- The forward dash in lightning mode only looks invisible: it can be hit, so it has LightningForward instead of Vanished.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local localPlayer = Players.LocalPlayer :: Player

local TAIL_TIME = 0.3 -- seconds another player may stay hidden after Vanished ends
local TAIL_SPEED = 60 -- studs per second; faster than any run, so the body is still sliding to where the dash ended

type Hidden = {
	displayType: Enum.HumanoidDisplayDistanceType, -- the name display to put back
	position: Vector3, -- in the last frame
	vanishedAt: number, -- last os.clock() time the character was really vanished
}

local hidden: { [Model]: Hidden } = {}

local function setModifier(character: Model, value: number)
	for _, item in character:GetDescendants() do
		if item:IsA("BasePart") or item:IsA("Decal") then
			(item :: any).LocalTransparencyModifier = value
		end
	end
end

local function isVanished(player: Player, character: Model): boolean
	if player == localPlayer then
		return player:GetAttribute("Vanishing") == true or character:GetAttribute("SkillHidden") == true
	end
	if character:GetAttribute("LightningForward") == "Hidden" then
		return true
	end
	-- SkillShown: visible again, although still impossible to hit
	return character:GetAttribute("Vanished") == true and character:GetAttribute("SkillShown") ~= true
end

local function update(player: Player, character: Model, humanoid: Humanoid, root: BasePart, dt: number)
	local now = os.clock()
	local entry = hidden[character]
	local vanished = isVanished(player, character)
	-- Positions of other players arrive later than attributes
	local isSliding = entry ~= nil
		and player ~= localPlayer
		and now - entry.vanishedAt < TAIL_TIME
		and (root.Position - entry.position).Magnitude > TAIL_SPEED * dt

	if vanished or isSliding then
		if not entry then
			entry = { displayType = humanoid.DisplayDistanceType, position = root.Position, vanishedAt = now }
			hidden[character] = entry
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
		entry.position = root.Position
		if vanished then
			entry.vanishedAt = now
		end
		setModifier(character, 1)
	elseif entry then
		hidden[character] = nil
		setModifier(character, 0)
		humanoid.DisplayDistanceType = entry.displayType
	end
end

-- After the camera script, which writes LocalTransparencyModifier of this player's own character too
RunService:BindToRenderStep("VanishEffect", Enum.RenderPriority.Last.Value, function(dt: number)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if character and humanoid and root then
			update(player, character, humanoid, root, dt)
		end
	end
	for character in hidden do
		if not character.Parent then
			hidden[character] = nil
		end
	end
end)
