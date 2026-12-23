--!strict
-- Makes a dead R6 character fall over. R6 joints are rigid, so without this the body stays standing.
-- One-way: only use it on a character that is about to be replaced.

local SWING_LIMIT = 70 -- degrees each limb can swing
local TOPPLE_SPEED = 3 -- radians per second, tips the body backwards

local Ragdoll = {}

local function newAttachment(part: BasePart, cframe: CFrame): Attachment
	local attachment = Instance.new("Attachment")
	attachment.CFrame = cframe
	attachment.Parent = part
	return attachment
end

function Ragdoll.Apply(character: Model)
	for _, motor in character:GetDescendants() do
		-- RootJoint stays: it holds HumanoidRootPart to the torso
		if not motor:IsA("Motor6D") or motor.Name == "RootJoint" then
			continue
		end
		local part0, part1 = motor.Part0, motor.Part1
		if not part0 or not part1 then
			continue
		end

		local socket = Instance.new("BallSocketConstraint")
		socket.Attachment0 = newAttachment(part0, motor.C0)
		socket.Attachment1 = newAttachment(part1, motor.C1)
		socket.LimitsEnabled = true
		socket.UpperAngle = SWING_LIMIT
		socket.Parent = part1

		local noCollision = Instance.new("NoCollisionConstraint")
		noCollision.Part0 = part0
		noCollision.Part1 = part1
		noCollision.Parent = part1

		part1.CanCollide = true
		motor.Enabled = false
	end

	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.AssemblyAngularVelocity += root.CFrame.RightVector * TOPPLE_SPEED
	end
end

return Ragdoll
