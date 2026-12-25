--!strict
-- Lets a character move past others without their bodies catching on each other. Used by the forward dash and by skills.
-- The server and the dashing player's client both call it: the client for an instant effect, the server for everyone else.

local Workspace = game:GetService("Workspace")

-- The only parts of a standing R6 body that collide
local SOLID_PARTS = { "Head", "Torso" }

local PassThrough = {}

-- Turns off collisions between the character and everyone within the radius. Returns a function that turns them on again.
-- includeLimp also covers the loose limbs of knocked down characters, which are solid. Without it they can throw the character up.
function PassThrough.Start(character: Model, radius: number, includeLimp: boolean?): () -> ()
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return function() end
	end

	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }

	local folder = Instance.new("Folder")
	folder.Name = "DashPassThrough"
	local done: { [Model]: boolean } = {}
	for _, part in Workspace:GetPartBoundsInRadius(root.Position, radius, params) do
		local other = part:FindFirstAncestorOfClass("Model")
		if not other or done[other] or not other:FindFirstChildOfClass("Humanoid") then
			continue
		end
		done[other] = true
		local solids: { Instance } = {}
		for _, item in other:GetDescendants() do
			local isSolid = item.Parent == other and table.find(SOLID_PARTS, item.Name) ~= nil
			if item:IsA("BasePart") and (isSolid or (includeLimp and item.CanCollide)) then
				table.insert(solids, item)
			end
		end
		for _, ownName in SOLID_PARTS do
			for _, theirs in solids do
				local own = character:FindFirstChild(ownName)
				if own and own:IsA("BasePart") and theirs:IsA("BasePart") then
					local constraint = Instance.new("NoCollisionConstraint")
					constraint.Part0 = own
					constraint.Part1 = theirs
					constraint.Parent = folder
				end
			end
		end
	end
	folder.Parent = character
	return function()
		folder:Destroy()
	end
end

return PassThrough
