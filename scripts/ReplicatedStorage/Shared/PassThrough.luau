--!strict
-- Lets a character move past others without their bodies catching on each other. Used by the forward dash.
-- The server and the dashing player's client both call it: the client for an instant effect, the server for everyone else.

local Workspace = game:GetService("Workspace")

-- The only parts of a standing R6 body that collide
local SOLID_PARTS = { "Head", "Torso" }

local PassThrough = {}

-- Turns off collisions between the character and everyone within the radius. Returns a function that turns them on again.
function PassThrough.Start(character: Model, radius: number): () -> ()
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
		for _, ownName in SOLID_PARTS do
			for _, otherName in SOLID_PARTS do
				local own, theirs = character:FindFirstChild(ownName), other:FindFirstChild(otherName)
				if own and theirs and own:IsA("BasePart") and theirs:IsA("BasePart") then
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
