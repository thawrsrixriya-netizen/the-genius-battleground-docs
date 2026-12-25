--!strict
-- The normal punch looks like a swipe with electricity: ragged bolts follow the hand like the marks of a claw, fork, and fade,
-- and small lightning flickers all around them. No two swipes look the same.
-- Looks only. The server fires PunchSwipe for each normal punch, not for the slam and the uppercut.
-- What it looks like is in ReplicatedStorage.Effects.Swipe: the parts, the light and the attributes there.
-- An attacker in lightning mode (character attribute Mode) has a stronger one: ReplicatedStorage.Effects.SwipeLightning replaces
-- these values, and what is missing there comes from Swipe. The times and the movement of the body always come from Swipe.
-- One punch can differ: attributes and a Light in Swipe<punch> inside either folder win over those of the folder. Punch 4 is stronger.
-- The movement of the body is in SwipePose.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SwipePose = require(ReplicatedStorage:WaitForChild("Client"):WaitForChild("SwipePose"))
local effect = ReplicatedStorage:WaitForChild("Effects"):WaitForChild("Swipe")
local lightningEffect = ReplicatedStorage:WaitForChild("Effects"):WaitForChild("SwipeLightning")
local swipeRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("PunchSwipe") :: RemoteEvent

local MAX_DISTANCE = 200 -- studs from the camera; farther swipes are not drawn
local MAX_SWIPES = 10 -- on screen at once, to stay light on phones
local STEP_TIME = 0.035 -- seconds between two shapes of the lightning
local SEGMENTS = 12 -- pieces of one claw mark
local BRANCH_SEGMENTS = 3 -- pieces of a fork
local ARC_SEGMENTS = 4 -- pieces of a lightning around the swipe
local STRIKE_SEGMENTS = 7 -- pieces of a long lightning that shoots out of the swipe
local HIDDEN = CFrame.new(0, -5000, 0)
-- Any of these ends the marks early. Blocked punches still show them, because the attacker is stunned after the swing
local INTERRUPTS = { "KnockedDown", "Grabbed", "Vanished", "Stunned" }

type Claw = {
	offset: number, -- studs beside the middle of the swipe
	from: number, -- radians
	to: number,
	cores: { BasePart },
	glows: { BasePart },
	jitter: { Vector3 }, -- for each corner, from -1 to 1
	widths: { number }, -- for each piece, a multiple of the normal thickness. 0: a gap
}
type Arc = { cores: { BasePart }, glows: { BasePart } }
type Swipe = {
	character: Model,
	settings: { Instance }, -- where the values come from, the first one that has it wins
	root: BasePart,
	hand: BasePart?,
	folder: Folder,
	center: CFrame, -- middle of the circle the marks lie on
	travel: Vector3, -- direction of the hand, seen from the attacker
	scale: number,
	claws: { Claw },
	branches: { { BasePart } },
	arcs: { Arc },
	strikes: { Arc },
	handArcs: { BasePart },
	light: PointLight?,
	brightness: number,
	startedAt: number,
	endsAt: number, -- when the marks begin to fade
	nextStepAt: number,
}

local random = Random.new()
local swipes: { Swipe } = {}

local container = Instance.new("Folder")
container.Name = "SwipeEffects"
container.Parent = Workspace

local function readFrom(settings: { Instance }, name: string, default: number): number
	for _, from in settings do
		local value = from:GetAttribute(name)
		if type(value) == "number" then
			return value
		end
	end
	return default
end

local function findIn(settings: { Instance }, name: string): Instance?
	for _, from in settings do
		local child = from:FindFirstChild(name)
		if child then
			return child
		end
	end
	return nil
end

local function clonePart(settings: { Instance }, name: string, parent: Instance): BasePart
	local template = findIn(settings, name)
	local part = if template and template:IsA("BasePart") then template:Clone() else Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.CFrame = HIDDEN
	part.Parent = parent
	return part
end

local function clonePartsFrom(settings: { Instance }, name: string, count: number, parent: Instance): { BasePart }
	local parts = {}
	for _ = 1, count do
		table.insert(parts, clonePart(settings, name, parent))
	end
	return parts
end

local function place(part: BasePart, from: Vector3, to: Vector3, width: number)
	local length = (to - from).Magnitude
	if length > 0.01 and width > 0.01 then
		-- A little longer, so that no gap shows at the corners
		part.Size = Vector3.new(width, width, length + width * 0.4)
		part.CFrame = CFrame.lookAt((from + to) / 2, to)
	else
		part.CFrame = HIDDEN
	end
end

local function randomVector(): Vector3
	return Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1))
end

-- Draws a zigzag through the parts
local function zigzag(cores: { BasePart }, glows: { BasePart }?, start: Vector3, direction: Vector3, length: number, width: number, glowWidth: number)
	local step = length / #cores
	local from = start
	for index, core in cores do
		local to = from + (direction + randomVector() * 0.9) * step
		local thinner = 1 - 0.6 * (index - 1) / #cores
		place(core, from, to, width * thinner)
		if glows then
			place(glows[index], from, to, glowWidth * thinner)
		end
		from = to
	end
end

local function hide(parts: { BasePart })
	for _, part in parts do
		part.CFrame = HIDDEN
	end
end

local function newSwipe(character: Model, root: BasePart, step: number)
	if #swipes >= MAX_SWIPES then
		return
	end
	local settings: { Instance } = if character:GetAttribute("Mode") == "Lightning" then { lightningEffect, effect } else { effect }
	local ofPunch = settings[1]:FindFirstChild("Swipe" .. step)
	if ofPunch then
		table.insert(settings, 1, ofPunch)
	end
	local function read(name: string, default: number): number
		return readFrom(settings, name, default)
	end
	local function cloneParts(name: string, count: number, parent: Instance): { BasePart }
		return clonePartsFrom(settings, name, count, parent)
	end

	local folder = Instance.new("Folder")
	folder.Name = "Swipe"
	local angle = SwipePose.GetAngle(step)
	local scale = math.clamp(SwipePose.Read(SwipePose.GetSettings(step), "Scale", 1) * read("Size", 1), 0.1, 5)
	local count = math.clamp(math.floor(read("ClawCount", 3)), 1, 8)
	local half = math.rad(math.clamp(read("ClawLength", 120), 10, 300)) / 2

	local claws: { Claw } = {}
	for index = 1, count do
		-- -1 to 1 from the first claw to the last. Each starts and ends somewhere else, so they do not look like a drawn claw
		local side = if count > 1 then (index - 1) / (count - 1) * 2 - 1 else 0
		local claw: Claw = {
			offset = (side * (count - 1) / 2 + random:NextNumber(-0.35, 0.35)) * read("ClawSpacing", 0.8) * scale,
			from = -half * random:NextNumber(0.5, 1),
			to = half * random:NextNumber(0.55, 1),
			cores = cloneParts("Bolt", SEGMENTS, folder),
			glows = cloneParts("Glow", SEGMENTS, folder),
			jitter = table.create(SEGMENTS + 1, Vector3.zero),
			widths = table.create(SEGMENTS, 1),
		}
		table.insert(claws, claw)
	end

	local branches: { { BasePart } } = {}
	for _ = 1, math.clamp(math.floor(read("BranchCount", 7)), 0, 20) do
		table.insert(branches, cloneParts("Bolt", BRANCH_SEGMENTS, folder))
	end
	local arcs: { Arc } = {}
	for _ = 1, math.clamp(math.floor(read("ArcCount", 16)), 0, 30) do
		table.insert(arcs, { cores = cloneParts("Bolt", ARC_SEGMENTS, folder), glows = cloneParts("Glow", ARC_SEGMENTS, folder) })
	end
	local strikes: { Arc } = {}
	for _ = 1, math.clamp(math.floor(read("StrikeCount", 0)), 0, 12) do
		table.insert(strikes, { cores = cloneParts("Bolt", STRIKE_SEGMENTS, folder), glows = cloneParts("Glow", STRIKE_SEGMENTS, folder) })
	end

	local light = findIn(settings, "Light")
	local hand = character:FindFirstChild("Right Arm")
	local swingEnd = SwipePose.GetWindUp() + math.max(SwipePose.Read(effect, "SwingTime", 0.1), 0.01)
	local now = os.clock()
	local swipe: Swipe = {
		character = character,
		settings = settings,
		root = root,
		hand = if hand and hand:IsA("BasePart") then hand else nil,
		folder = folder,
		center = root.CFrame,
		travel = Vector3.new(-math.cos(angle), -math.sin(angle), 0),
		scale = scale,
		claws = claws,
		branches = branches,
		arcs = arcs,
		strikes = strikes,
		handArcs = cloneParts("Bolt", math.clamp(math.floor(read("HandArcCount", 5)), 0, 20), folder),
		light = nil,
		brightness = 0,
		startedAt = now,
		endsAt = now + swingEnd,
		nextStepAt = 0,
	}
	if light and light:IsA("PointLight") then
		local copy = light:Clone()
		copy.Parent = claws[math.ceil(count / 2)].glows[math.ceil(SEGMENTS / 2)]
		swipe.light = copy
		swipe.brightness = copy.Brightness
	end
	folder.Parent = container
	table.insert(swipes, swipe)
end

local function draw(swipe: Swipe, now: number)
	local function read(name: string, default: number): number
		return readFrom(swipe.settings, name, default)
	end
	local progress = SwipePose.GetProgress(now - swipe.startedAt)
	local fade = math.clamp((now - swipe.endsAt) / math.max(read("FadeTime", 0.28), 0.01), 0, 1)
	local isNewShape = now >= swipe.nextStepAt
	if isNewShape then
		swipe.nextStepAt = now + STEP_TIME
	end

	local radius = read("ClawRadius", 4.2) * swipe.scale
	local width = read("ClawWidth", 0.11) * swipe.scale * (1 - fade)
	local glowWidth = read("GlowWidth", 0.3) * swipe.scale * (1 - fade)
	local jitter = read("Jitter", 0.34) * (1 + fade)
	local gaps = read("Gaps", 0.07)
	local forward = Vector3.new(0, 0, -1)
	local across = forward:Cross(swipe.travel)
	local function pointAt(claw: Claw, share: number, bend: Vector3): Vector3
		local angle = claw.from + (claw.to - claw.from) * share
		local direction = forward * math.cos(angle) + swipe.travel * math.sin(angle)
		return swipe.center * (direction * radius + across * claw.offset + bend * jitter)
	end

	-- The marks grow with the hand; while they fade, their start catches up
	local tail = fade * 0.7
	for _, claw in swipe.claws do
		if isNewShape then
			for corner = 1, SEGMENTS + 1 do
				claw.jitter[corner] = randomVector()
			end
			for index = 1, SEGMENTS do
				-- More and more of the bolt breaks away while it fades
				claw.widths[index] = if random:NextNumber() < gaps + 0.5 * fade then 0 else random:NextNumber(0.45, 1.35)
			end
		end
		for index = 1, SEGMENTS do
			local from = math.clamp((index - 1) / SEGMENTS, tail, progress)
			local to = math.clamp(index / SEGMENTS, tail, progress)
			if to - from < 0.001 then
				claw.cores[index].CFrame = HIDDEN
				claw.glows[index].CFrame = HIDDEN
				continue
			end
			local start = pointAt(claw, from, claw.jitter[index])
			local finish = pointAt(claw, to, claw.jitter[index + 1])
			-- Only a little thinner at both ends, and uneven in between
			local taper = (0.5 + 0.5 * math.sin(math.pi * (index - 0.5) / SEGMENTS)) * claw.widths[index]
			place(claw.cores[index], start, finish, width * taper)
			place(claw.glows[index], start, finish, glowWidth * taper)
		end
	end

	if isNewShape then
		-- Forks start at a corner of a bolt and run on along the swipe
		local travel = swipe.center:VectorToWorldSpace(swipe.travel)
		for _, branch in swipe.branches do
			local claw = swipe.claws[random:NextInteger(1, #swipe.claws)]
			local corner = random:NextInteger(1, SEGMENTS)
			local share = (corner - 1) / SEGMENTS
			if share < tail or share > progress or progress <= 0.05 or random:NextNumber() < fade then
				hide(branch)
				continue
			end
			local direction = travel * 0.5 + randomVector()
			zigzag(branch, nil, pointAt(claw, share, claw.jitter[corner]), direction, 1.7 * swipe.scale, width * 0.6, 0)
		end

		-- Lightning in the air all around the swipe. Each one stays for one or a few shapes, so they flicker out of step
		local spread = read("ArcSpread", 2.2) * swipe.scale
		local arcLength = read("ArcLength", 1.8) * swipe.scale
		for _, arc in swipe.arcs do
			if progress <= 0.05 or random:NextNumber() < 0.25 + 0.6 * fade then
				hide(arc.cores)
				hide(arc.glows)
			elseif random:NextNumber() < 0.65 then
				local claw = swipe.claws[random:NextInteger(1, #swipe.claws)]
				local middle = pointAt(claw, random:NextNumber(0, progress), Vector3.zero)
				local start = middle + random:NextUnitVector() * random:NextNumber(0.4, 1) * spread
				local thickness = random:NextNumber(0.4, 0.8)
				local length = arcLength * random:NextNumber(0.6, 1.3)
				zigzag(arc.cores, arc.glows, start, random:NextUnitVector(), length, width * thickness, glowWidth * thickness)
			end
		end
		-- Long lightning that shoots outwards from the swipe
		local strikeLength = read("StrikeLength", 3.5) * swipe.scale
		for _, strike in swipe.strikes do
			if progress <= 0.05 or random:NextNumber() < 0.2 + 0.7 * fade then
				hide(strike.cores)
				hide(strike.glows)
			elseif random:NextNumber() < 0.7 then
				local claw = swipe.claws[random:NextInteger(1, #swipe.claws)]
				local start = pointAt(claw, random:NextNumber(0, progress), Vector3.zero)
				local direction = (start - swipe.center.Position).Unit + travel * 0.4 + randomVector() * 0.5
				zigzag(strike.cores, strike.glows, start, direction, strikeLength * random:NextNumber(0.6, 1.2), width, glowWidth)
			end
		end
		local hand = swipe.hand
		for _, arc in swipe.handArcs do
			if not hand or not hand.Parent or fade > 0.6 then
				arc.CFrame = HIDDEN
				continue
			end
			local start = hand.CFrame * Vector3.new(random:NextNumber(-0.6, 0.6), random:NextNumber(-1.2, -0.3), random:NextNumber(-0.6, 0.6))
			place(arc, start, start + randomVector() * 0.8, 0.08)
		end
	end
	if swipe.light then
		swipe.light.Brightness = swipe.brightness * progress * (1 - fade)
	end
end

local function isInterrupted(swipe: Swipe): boolean
	for _, name in INTERRUPTS do
		if swipe.character:GetAttribute(name) then
			return true
		end
	end
	return false
end

RunService.PreRender:Connect(function()
	local now = os.clock()
	for index = #swipes, 1, -1 do
		local swipe = swipes[index]
		local isGone = not swipe.root:IsDescendantOf(Workspace)
		-- Hit before the swing began: no marks at all
		local isStopped = now < swipe.endsAt and SwipePose.GetProgress(now - swipe.startedAt) < 0.5 and isInterrupted(swipe)
		if isGone or isStopped or now - swipe.endsAt > readFrom(swipe.settings, "FadeTime", 0.28) then
			swipe.folder:Destroy()
			table.remove(swipes, index)
			continue
		end
		if now < swipe.endsAt then
			-- The marks move with the attacker until the swing is over, then they stay where they are.
			-- Only the heading of the body counts, and the circle starts at the height of the shoulders
			local look = swipe.root.CFrame.LookVector * Vector3.new(1, 0, 1)
			if look.Magnitude > 0.01 then
				swipe.center = CFrame.lookAlong(swipe.root.Position, look) * CFrame.new(0.3, 0.4, 0)
			end
		end
		draw(swipe, now)
	end
end)

swipeRemote.OnClientEvent:Connect(function(character: Model?, step: number)
	-- nil when the attacker is not streamed in
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local camera = Workspace.CurrentCamera
	if not character or not root or not root:IsA("BasePart") or not camera or character:GetAttribute("Vanished") then
		return
	end
	if (camera.CFrame.Position - root.Position).Magnitude > MAX_DISTANCE then
		return
	end
	SwipePose.Start(character, step)
	newSwipe(character, root, step)
end)
