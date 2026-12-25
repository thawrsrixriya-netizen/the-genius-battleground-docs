--!strict
-- The lightning of the slam: ragged bolts trail behind the right hand on its whole way, from above the head down and round
-- in a circle with the body, small lightning flickers around them, and bolts run over the ground where the hand lands.
-- Looks only. The server fires SlamSwipe when a player starts a slam, hit or miss.
-- What it looks like is in ReplicatedStorage.Effects.SlamSwipe: the parts, the light and the attributes there.
-- An attacker in lightning mode (character attribute Mode) has a stronger one: ReplicatedStorage.Effects.SlamSwipeLightning
-- replaces these values, and what is missing there comes from SlamSwipe.
-- The movement of the body is in SlamPose. Rocks and dust where the target lands are in GroundImpact.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SlamPose = require(ReplicatedStorage:WaitForChild("Client"):WaitForChild("SlamPose"))
local effect = ReplicatedStorage:WaitForChild("Effects"):WaitForChild("SlamSwipe")
local lightningEffect = ReplicatedStorage:WaitForChild("Effects"):WaitForChild("SlamSwipeLightning")
local slamRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("SlamSwipe") :: RemoteEvent

local MAX_DISTANCE = 200 -- studs from the camera; farther slams are not drawn
local MAX_SLAMS = 6 -- on screen at once, to stay light on phones
local STEP_TIME = 0.035 -- seconds between two shapes of the lightning
local SEGMENTS = 26 -- pieces of one bolt behind the hand
local BRANCH_SEGMENTS = 3 -- pieces of a fork
local ARC_SEGMENTS = 4 -- pieces of a small lightning
local STRIKE_SEGMENTS = 7 -- pieces of a long lightning
local HAND = 0.9 -- studs from the middle of the arm to the hand
local HIDDEN = CFrame.new(0, -5000, 0)

type Bolt = { cores: { BasePart }, glows: { BasePart } }
type Mark = {
	cores: { BasePart },
	glows: { BasePart },
	reach: number, -- studs beyond the hand
	jitter: { Vector3 }, -- for each corner, from -1 to 1
	widths: { number }, -- for each piece, a multiple of the normal thickness. 0: a gap
}
type Sample = { time: number, hand: CFrame } -- where the arm was
type Effect = {
	slam: SlamPose.Slam,
	settings: Instance, -- effect or lightningEffect
	arm: BasePart,
	folder: Folder,
	samples: { Sample }, -- oldest first
	marks: { Mark },
	branches: { { BasePart } },
	arcs: { Bolt },
	strikes: { Bolt },
	handArcs: { BasePart },
	lamp: BasePart,
	light: PointLight?,
	brightness: number,
	endedAt: number?, -- when the hand stopped drawing
	ground: Vector3?, -- where the hand came down
	nextStepAt: number,
}

local random = Random.new()
local active: { Effect } = {}

local container = Instance.new("Folder")
container.Name = "SlamEffects"
container.Parent = Workspace

local function readFrom(settings: Instance, name: string, default: number): number
	local value = settings:GetAttribute(name)
	if type(value) ~= "number" then
		value = effect:GetAttribute(name)
	end
	return if type(value) == "number" then value else default
end

local function readCount(settings: Instance, name: string, default: number, highest: number): number
	return math.clamp(math.floor(readFrom(settings, name, default)), 0, highest)
end

local function cloneParts(settings: Instance, name: string, count: number, parent: Instance): { BasePart }
	local template = settings:FindFirstChild(name) or effect:FindFirstChild(name)
	local parts = {}
	for _ = 1, count do
		local part = if template and template:IsA("BasePart") then template:Clone() else Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.CFrame = HIDDEN
		part.Parent = parent
		table.insert(parts, part)
	end
	return parts
end

local function newBolts(settings: Instance, count: number, segments: number, parent: Instance): { Bolt }
	local bolts: { Bolt } = {}
	for _ = 1, count do
		table.insert(bolts, {
			cores = cloneParts(settings, "Bolt", segments, parent),
			glows = cloneParts(settings, "Glow", segments, parent),
		})
	end
	return bolts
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

local function hide(parts: { BasePart })
	for _, part in parts do
		part.CFrame = HIDDEN
	end
end

local function hideBolt(bolt: Bolt)
	hide(bolt.cores)
	hide(bolt.glows)
end

local function randomVector(): Vector3
	return Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1))
end

-- Draws a zigzag through the parts. flat: it stays at the height where it starts
local function zigzag(
	cores: { BasePart },
	glows: { BasePart }?,
	start: Vector3,
	direction: Vector3,
	length: number,
	width: number,
	glowWidth: number,
	flat: boolean?
)
	local step = length / #cores
	local from = start
	for index, core in cores do
		local stray = randomVector() * 0.9
		if flat then
			stray *= Vector3.new(1, 0, 1)
		end
		local to = from + (direction + stray) * step
		local thinner = 1 - 0.6 * (index - 1) / #cores
		place(core, from, to, width * thinner)
		if glows then
			place(glows[index], from, to, glowWidth * thinner)
		end
		from = to
	end
end

local function newEffect(slam: SlamPose.Slam, arm: BasePart)
	local settings = if slam.character:GetAttribute("Mode") == "Lightning" then lightningEffect else effect
	local folder = Instance.new("Folder")
	folder.Name = "Slam"

	local marks: { Mark } = {}
	for index, bolt in newBolts(settings, math.max(readCount(settings, "ClawCount", 4, 8), 1), SEGMENTS, folder) do
		table.insert(marks, {
			cores = bolt.cores,
			glows = bolt.glows,
			reach = (index - 1 + random:NextNumber(-0.25, 0.25)) * readFrom(settings, "ClawSpacing", 0.75),
			jitter = table.create(SEGMENTS + 1, Vector3.zero),
			widths = table.create(SEGMENTS, 1),
		})
	end
	local branches: { { BasePart } } = {}
	for _ = 1, readCount(settings, "BranchCount", 10, 20) do
		table.insert(branches, cloneParts(settings, "Bolt", BRANCH_SEGMENTS, folder))
	end

	local lamp = cloneParts(settings, "Glow", 1, folder)[1]
	lamp.Transparency = 1
	local entry: Effect = {
		slam = slam,
		settings = settings,
		arm = arm,
		folder = folder,
		samples = {},
		marks = marks,
		branches = branches,
		arcs = newBolts(settings, readCount(settings, "ArcCount", 18, 30), ARC_SEGMENTS, folder),
		strikes = newBolts(settings, readCount(settings, "StrikeCount", 8, 16), STRIKE_SEGMENTS, folder),
		handArcs = cloneParts(settings, "Bolt", readCount(settings, "HandArcCount", 8, 20), folder),
		lamp = lamp,
		light = nil,
		brightness = 0,
		endedAt = nil,
		ground = nil,
		nextStepAt = 0,
	}
	local light = settings:FindFirstChild("Light") or effect:FindFirstChild("Light")
	if light and light:IsA("PointLight") then
		local copy = light:Clone()
		entry.brightness = copy.Brightness
		copy.Brightness = 0
		copy.Parent = lamp
		entry.light = copy
	end
	folder.Parent = container
	table.insert(active, entry)
end

local function pointAt(sample: Sample, reach: number): Vector3
	return sample.hand * Vector3.new(0, -HAND - reach, 0)
end

-- Notes where the hand is, until it lies on the ground
local function follow(entry: Effect, now: number, fadeTime: number)
	local slam, samples = entry.slam, entry.samples
	if not entry.endedAt then
		local crouchedAt = slam.crouchedAt
		if slam.isOver or slam.cancelledAt then
			entry.endedAt = now
		elseif crouchedAt and now - crouchedAt > 0.09 then
			entry.endedAt = now
			local hand = entry.arm.CFrame * Vector3.new(0, -HAND, 0)
			local ground = slam.root.Position.Y - 2.9 -- a little above the ground, so that the bolts do not sink in
			entry.ground = Vector3.new(hand.X, ground, hand.Z)
		elseif now - slam.startedAt > 0.05 then
			local newest = samples[#samples]
			if not newest or now - newest.time >= fadeTime / SEGMENTS then
				table.insert(samples, { time = now, hand = entry.arm.CFrame })
			end
		end
	end
	while samples[1] and (now - samples[1].time > fadeTime or #samples > SEGMENTS) do
		table.remove(samples, 1)
	end
end

local function draw(entry: Effect, now: number, fadeTime: number)
	local settings, samples = entry.settings, entry.samples
	local isNewShape = now >= entry.nextStepAt
	if isNewShape then
		entry.nextStepAt = now + STEP_TIME
	end
	local size = readFrom(settings, "Size", 1)
	local width = readFrom(settings, "ClawWidth", 0.17) * size
	local glowWidth = readFrom(settings, "GlowWidth", 0.48) * size
	local jitter = readFrom(settings, "Jitter", 0.36) * size
	local gaps = readFrom(settings, "Gaps", 0.07)

	-- Behind the hand. Each piece gets thinner and breaks apart as it gets older
	local corners: { Sample } = table.clone(samples)
	if not entry.endedAt and #samples > 0 then
		table.insert(corners, { time = now, hand = entry.arm.CFrame })
	end
	for _, mark in entry.marks do
		if isNewShape then
			for corner = 1, SEGMENTS + 1 do
				mark.jitter[corner] = randomVector()
			end
			for index = 1, SEGMENTS do
				local corner = corners[index]
				local age = if corner then math.clamp((now - corner.time) / fadeTime, 0, 1) else 0
				mark.widths[index] = if random:NextNumber() < gaps + 0.5 * age * age then 0 else random:NextNumber(0.45, 1.35)
			end
		end
		for index = 1, SEGMENTS do
			local from, to = corners[index], corners[index + 1]
			if not from or not to then
				mark.cores[index].CFrame = HIDDEN
				mark.glows[index].CFrame = HIDDEN
				continue
			end
			local start = pointAt(from, mark.reach * size) + mark.jitter[index] * jitter
			local finish = pointAt(to, mark.reach * size) + mark.jitter[index + 1] * jitter
			local taper = (1 - math.clamp((now - from.time) / fadeTime, 0, 1)) * mark.widths[index]
			place(mark.cores[index], start, finish, width * taper)
			place(mark.glows[index], start, finish, glowWidth * taper)
		end
	end

	local ground = entry.ground
	local sinceEnd = now - (entry.endedAt or now)
	local groundFade = math.clamp(sinceEnd / math.max(readFrom(settings, "GroundTime", 0.35), 0.01), 0, 1)
	entry.lamp.CFrame = if ground
		then CFrame.new(ground + Vector3.yAxis)
		else CFrame.new(entry.arm.CFrame * Vector3.new(0, -HAND, 0))
	if entry.light then
		local fade = if ground then groundFade else math.clamp(sinceEnd / 0.15, 0, 1)
		entry.light.Brightness = if #samples > 0 or ground then entry.brightness * (1 - fade) else 0
	end
	if not isNewShape then
		return
	end

	-- A place on the way of the hand, and how fresh it is: 1 new, 0 faded
	local function randomCorner(): (Sample?, number)
		local sample = if #samples > 0 then samples[random:NextInteger(1, #samples)] else nil
		return sample, if sample then 1 - math.clamp((now - sample.time) / fadeTime, 0, 1) else 0
	end
	local function randomReach(): number
		return entry.marks[random:NextInteger(1, #entry.marks)].reach * size
	end

	for _, branch in entry.branches do
		local sample, strength = randomCorner()
		if sample and random:NextNumber() < strength then
			zigzag(branch, nil, pointAt(sample, randomReach()), randomVector() * 1.2, 1.8 * size, width * 0.6, 0)
		else
			hide(branch)
		end
	end

	local spread = readFrom(settings, "ArcSpread", 2.4) * size
	local arcLength = readFrom(settings, "ArcLength", 2) * size
	for _, arc in entry.arcs do
		local sample, strength = randomCorner()
		if sample and random:NextNumber() < 0.75 * strength + 0.1 then
			local start = pointAt(sample, randomReach()) + random:NextUnitVector() * random:NextNumber(0.3, 1) * spread
			local thickness = random:NextNumber(0.4, 0.8)
			local length = arcLength * random:NextNumber(0.6, 1.3)
			zigzag(arc.cores, arc.glows, start, random:NextUnitVector(), length, width * thickness, glowWidth * thickness)
		else
			hideBolt(arc)
		end
	end

	-- Long lightning: away from the body while the hand moves, then over the ground from where it lands
	local strikeLength = readFrom(settings, "StrikeLength", 3.2) * size
	local groundLength = readFrom(settings, "GroundLength", 5) * size
	for index, strike in entry.strikes do
		if ground then
			if random:NextNumber() < 0.1 + 0.9 * groundFade then
				hideBolt(strike)
			else
				local angle = (index + random:NextNumber(-0.4, 0.4)) / #entry.strikes * 2 * math.pi
				local direction = Vector3.new(math.cos(angle), 0, math.sin(angle))
				local thinner = 1 - 0.6 * groundFade
				local length = groundLength * random:NextNumber(0.6, 1.15)
				zigzag(strike.cores, strike.glows, ground, direction, length, width * thinner, glowWidth * thinner, true)
			end
			continue
		end
		local sample, strength = randomCorner()
		if sample and random:NextNumber() < 0.6 * strength then
			local start = pointAt(sample, randomReach())
			local direction = (start - entry.slam.root.Position).Unit + randomVector() * 0.6
			zigzag(strike.cores, strike.glows, start, direction, strikeLength * random:NextNumber(0.6, 1.2), width, glowWidth)
		else
			hideBolt(strike)
		end
	end

	for _, arc in entry.handArcs do
		if #samples == 0 and not (ground and groundFade < 0.8) then
			arc.CFrame = HIDDEN
			continue
		end
		local offset = Vector3.new(random:NextNumber(-0.6, 0.6), random:NextNumber(-1.2, -0.1), random:NextNumber(-0.6, 0.6))
		local start = entry.arm.CFrame * offset
		place(arc, start, start + randomVector() * 0.9, 0.09)
	end
end

RunService.PreRender:Connect(function()
	local now = os.clock()
	for index = #active, 1, -1 do
		local entry = active[index]
		local fadeTime = math.max(readFrom(entry.settings, "FadeTime", 0.42), 0.05)
		local isGone = not entry.arm:IsDescendantOf(Workspace) or entry.slam.character:GetAttribute("Vanished") ~= nil
		local longest = math.max(fadeTime, if entry.ground then readFrom(entry.settings, "GroundTime", 0.35) else 0)
		if isGone or entry.endedAt and now - entry.endedAt > longest then
			entry.folder:Destroy()
			table.remove(active, index)
			continue
		end
		follow(entry, now, fadeTime)
		draw(entry, now, fadeTime)
	end
end)

slamRemote.OnClientEvent:Connect(function(character: Model?)
	-- nil when the attacker is not streamed in
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local arm = character and character:FindFirstChild("Right Arm")
	local camera = Workspace.CurrentCamera
	if not character or not root or not root:IsA("BasePart") or not camera or character:GetAttribute("Vanished") then
		return
	end
	if (camera.CFrame.Position - root.Position).Magnitude > MAX_DISTANCE then
		return
	end
	local slam = SlamPose.Start(character)
	if slam and arm and arm:IsA("BasePart") and #active < MAX_SLAMS then
		newEffect(slam, arm)
	end
end)
