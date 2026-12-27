--!strict
-- Draws lightning from the user of a skill to a target, and lightning between fixed points. Looks only: nothing here touches gameplay.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CombatConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CombatConfig"))
local ShockLightning = require(ReplicatedStorage:WaitForChild("Client"):WaitForChild("ShockLightning"))

local effectRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("SkillEffect") :: RemoteEvent
local trailRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("SkillTrail") :: RemoteEvent

local COLOR = Color3.fromRGB(120, 210, 255)
local STEP_TIME = 0.04 -- seconds between two shapes of the lightning
local BOLT_SEGMENTS = 7
local BOLT_JITTER = 0.8 -- studs
local ARCS = 5 -- short sparks around the target
local ARC_RADIUS = 2 -- studs

local random = Random.new()

local function newSegment(parent: Instance): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = COLOR
	part.Parent = parent
	return part
end

local function place(part: Part, from: Vector3, to: Vector3, width: number)
	local length = (to - from).Magnitude
	if length > 0.01 then
		part.Size = Vector3.new(width, width, length)
		part.CFrame = CFrame.lookAt((from + to) / 2, to)
	end
end

local function drawBolt(segments: { Part }, from: Vector3, to: Vector3)
	local previous = from
	for index, segment in segments do
		local point = from:Lerp(to, index / #segments)
		if index < #segments then
			point += random:NextUnitVector() * random:NextNumber(0, BOLT_JITTER)
		end
		place(segment, previous, point, 0.15)
		previous = point
	end
end

-- lines: one { from, to } for each bolt
trailRemote.OnClientEvent:Connect(function(lines: { { Vector3 } }, duration: number)
	local folder = Instance.new("Folder")
	folder.Name = "SkillLightning"
	local bolts: { { Part } } = {}
	for index in lines do
		bolts[index] = {}
		for _ = 1, BOLT_SEGMENTS do
			table.insert(bolts[index], newSegment(folder))
		end
	end
	folder.Parent = Workspace
	local endsAt = os.clock() + duration
	while os.clock() < endsAt do
		for index, line in lines do
			drawBolt(bolts[index], line[1], line[2])
		end
		task.wait(STEP_TIME)
	end
	folder:Destroy()
end)

effectRemote.OnClientEvent:Connect(function(user: Model?, target: Model?, duration: number)
	-- Far away characters may not be streamed in
	local from = user and user:FindFirstChild("Right Arm") :: BasePart?
	local to = target and target:FindFirstChild("Torso") :: BasePart?
	if not target or not from or not to then
		return
	end
	-- The Shock Grab has its own lightning. Only the held target gets more than the time the others fly
	if ShockLightning.IsFor(user) then
		local isHeld = duration > CombatConfig.Skills.ShockGrab.OthersFlyTime + 0.01
		ShockLightning.Start(target, from, to, duration, isHeld)
		return
	end

	local folder = Instance.new("Folder")
	folder.Name = "SkillLightning"
	local bolt: { Part } = {}
	for _ = 1, BOLT_SEGMENTS do
		table.insert(bolt, newSegment(folder))
	end
	local arcs: { Part } = {}
	for _ = 1, ARCS do
		table.insert(arcs, newSegment(folder))
	end
	local light = Instance.new("PointLight")
	light.Color = COLOR
	light.Range = 12
	light.Parent = bolt[BOLT_SEGMENTS]
	folder.Parent = Workspace

	local endsAt = os.clock() + duration
	local wasGrabbed = false
	while os.clock() < endsAt and from:IsDescendantOf(Workspace) and to:IsDescendantOf(Workspace) do
		-- A held target can be let go early
		local isGrabbed = target:GetAttribute("Grabbed") == true
		if wasGrabbed and not isGrabbed then
			break
		end
		wasGrabbed = isGrabbed

		drawBolt(bolt, from.CFrame * Vector3.new(0, -1, 0), to.Position)
		for _, arc in arcs do
			local start = to.Position + random:NextUnitVector() * ARC_RADIUS
			place(arc, start, start + random:NextUnitVector() * random:NextNumber(0.6, 1.6), 0.1)
		end
		light.Brightness = random:NextNumber(1, 4)
		task.wait(STEP_TIME)
	end
	folder:Destroy()
end)
