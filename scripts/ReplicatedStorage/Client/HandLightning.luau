--!strict
-- Draws ragged lightning behind a hand: bolts along its way, with forks, small and long lightning around them. Looks only.
-- Used by SlamEffect and UppercutEffect, which say which arm to follow and when the hand draws.
-- The look comes from a folder in ReplicatedStorage.Effects: the parts Bolt and Glow, the PointLight Light and the attributes.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local MAX_EFFECTS = 6 -- on screen at once, to stay light on phones
local STEP_TIME = 0.035 -- seconds between two shapes of the lightning
local SEGMENTS = 26 -- pieces of one bolt behind the hand
local BRANCH_SEGMENTS = 3 -- pieces of a fork
local ARC_SEGMENTS = 4 -- pieces of a small lightning
local STRIKE_SEGMENTS = 7 -- pieces of a long lightning
local HAND = 0.9 -- studs from the middle of the arm to the hand
local CUT_FADE = 0.06 -- seconds in which lightning that is left at GetCutAt disappears
local HIDDEN = CFrame.new(0, -5000, 0)

export type Phase = "Before" | "Draw" | "After"
export type Options = {
	Name: string,
	Arm: BasePart,
	Root: BasePart, -- long lightning shoots away from it
	Settings: Instance,
	Fallback: Instance, -- has what is missing in Settings
	GetPhase: (now: number) -> Phase, -- the hand draws only during Draw. After is final
	GetCutAt: (() -> number?)?, -- os.clock() from which everything that is left disappears quickly
	MaxTurn: number?, -- radians. A faster arm gets extra corners in between, so that its way stays round
}
type Look = { settings: Instance, fallback: Instance }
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
	options: Options,
	look: Look,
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
	nextStepAt: number,
}

local random = Random.new()
local active: { Effect } = {}

local container = Instance.new("Folder")
container.Name = "HandLightning"
container.Parent = Workspace

local HandLightning = {}

local function readFrom(look: Look, name: string, default: number): number
	local value = look.settings:GetAttribute(name)
	if type(value) ~= "number" then
		value = look.fallback:GetAttribute(name)
	end
	return if type(value) == "number" then value else default
end

local function readCount(look: Look, name: string, default: number, highest: number): number
	return math.clamp(math.floor(readFrom(look, name, default)), 0, highest)
end

local function cloneParts(look: Look, name: string, count: number, parent: Instance): { BasePart }
	local template = look.settings:FindFirstChild(name) or look.fallback:FindFirstChild(name)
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

local function newBolts(look: Look, count: number, segments: number, parent: Instance): { Bolt }
	local bolts: { Bolt } = {}
	for _ = 1, count do
		table.insert(bolts, {
			cores = cloneParts(look, "Bolt", segments, parent),
			glows = cloneParts(look, "Glow", segments, parent),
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

-- Draws a zigzag through the parts
local function zigzag(
	cores: { BasePart },
	glows: { BasePart }?,
	start: Vector3,
	direction: Vector3,
	length: number,
	width: number,
	glowWidth: number
)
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

-- Starts to follow the arm. Does nothing while too much is on screen
function HandLightning.Start(options: Options)
	if #active >= MAX_EFFECTS then
		return
	end
	local look: Look = { settings = options.Settings, fallback = options.Fallback }
	local folder = Instance.new("Folder")
	folder.Name = options.Name

	local marks: { Mark } = {}
	for index, bolt in newBolts(look, math.max(readCount(look, "ClawCount", 4, 8), 1), SEGMENTS, folder) do
		table.insert(marks, {
			cores = bolt.cores,
			glows = bolt.glows,
			reach = (index - 1 + random:NextNumber(-0.25, 0.25)) * readFrom(look, "ClawSpacing", 0.75),
			jitter = table.create(SEGMENTS + 1, Vector3.zero),
			widths = table.create(SEGMENTS, 1),
		})
	end
	local branches: { { BasePart } } = {}
	for _ = 1, readCount(look, "BranchCount", 10, 20) do
		table.insert(branches, cloneParts(look, "Bolt", BRANCH_SEGMENTS, folder))
	end

	local lamp = cloneParts(look, "Glow", 1, folder)[1]
	lamp.Transparency = 1
	local entry: Effect = {
		options = options,
		look = look,
		arm = options.Arm,
		folder = folder,
		samples = {},
		marks = marks,
		branches = branches,
		arcs = newBolts(look, readCount(look, "ArcCount", 18, 30), ARC_SEGMENTS, folder),
		strikes = newBolts(look, readCount(look, "StrikeCount", 8, 16), STRIKE_SEGMENTS, folder),
		handArcs = cloneParts(look, "Bolt", readCount(look, "HandArcCount", 8, 20), folder),
		lamp = lamp,
		light = nil,
		brightness = 0,
		endedAt = nil,
		nextStepAt = 0,
	}
	local light = look.settings:FindFirstChild("Light") or look.fallback:FindFirstChild("Light")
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

-- Notes where the arm is now. After a fast turn, also where it was in between: it turns around the shoulder
local function addSample(entry: Effect, now: number)
	local samples = entry.samples
	local newest = samples[#samples]
	local hand = entry.arm.CFrame
	local maxTurn = entry.options.MaxTurn
	if newest and maxTurn then
		local shoulder = CFrame.new(0, 1, 0)
		local from, to = newest.hand * shoulder, hand * shoulder
		local _, angle = from:ToObjectSpace(to):ToAxisAngle()
		local steps = math.min(math.ceil(math.abs(angle) / maxTurn), SEGMENTS)
		for step = 1, steps - 1 do
			local alpha = step / steps
			table.insert(samples, {
				time = newest.time + (now - newest.time) * alpha,
				hand = from:Lerp(to, alpha) * shoulder:Inverse(),
			})
		end
	end
	table.insert(samples, { time = now, hand = hand })
end

-- Notes where the hand is, until the attack is over
local function follow(entry: Effect, now: number, fadeTime: number)
	local samples = entry.samples
	if not entry.endedAt then
		local phase = entry.options.GetPhase(now)
		if phase == "After" then
			entry.endedAt = now
		elseif phase == "Draw" then
			local newest = samples[#samples]
			if not newest or now - newest.time >= fadeTime / SEGMENTS then
				addSample(entry, now)
			end
		end
	end
	while samples[1] and (now - samples[1].time > fadeTime or #samples > SEGMENTS) do
		table.remove(samples, 1)
	end
end

local function draw(entry: Effect, now: number, fadeTime: number, cutAt: number?)
	local look, samples = entry.look, entry.samples
	local isNewShape = now >= entry.nextStepAt
	if isNewShape then
		entry.nextStepAt = now + STEP_TIME
	end
	local size = readFrom(look, "Size", 1)
	local left = if cutAt then math.clamp(1 - (now - cutAt) / CUT_FADE, 0, 1) else 1
	local width = readFrom(look, "ClawWidth", 0.17) * size * left
	local glowWidth = readFrom(look, "GlowWidth", 0.48) * size * left
	local jitter = readFrom(look, "Jitter", 0.36) * size
	local gaps = readFrom(look, "Gaps", 0.07)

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

	entry.lamp.CFrame = CFrame.new(entry.arm.CFrame * Vector3.new(0, -HAND, 0))
	if entry.light then
		local fade = math.clamp((now - (entry.endedAt or now)) / fadeTime, 0, 1)
		entry.light.Brightness = if #samples > 0 then entry.brightness * (1 - fade) * left else 0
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

	local spread = readFrom(look, "ArcSpread", 2.4) * size
	local arcLength = readFrom(look, "ArcLength", 2) * size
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

	-- Long lightning, away from the body. StrikeLift bends it upwards
	local lift = Vector3.yAxis * readFrom(look, "StrikeLift", 0)
	local strikeLength = readFrom(look, "StrikeLength", 3.2) * size
	for _, strike in entry.strikes do
		local sample, strength = randomCorner()
		if sample and random:NextNumber() < 0.6 * strength then
			local start = pointAt(sample, randomReach())
			local direction = (start - entry.options.Root.Position).Unit + lift + randomVector() * 0.6
			zigzag(strike.cores, strike.glows, start, direction, strikeLength * random:NextNumber(0.6, 1.2), width, glowWidth)
		else
			hideBolt(strike)
		end
	end

	for _, arc in entry.handArcs do
		if entry.endedAt or #samples == 0 then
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
		local fadeTime = math.max(readFrom(entry.look, "FadeTime", 0.18), 0.05)
		local character = entry.arm.Parent
		local isGone = not entry.arm:IsDescendantOf(Workspace) or not character or character:GetAttribute("Vanished") ~= nil
		local getCutAt = entry.options.GetCutAt
		local cutAt = if getCutAt then getCutAt() else nil
		local isFaded = entry.endedAt and now - entry.endedAt > fadeTime or cutAt and now - cutAt > CUT_FADE
		if isGone or isFaded then
			entry.folder:Destroy()
			table.remove(active, index)
			continue
		end
		follow(entry, now, fadeTime)
		draw(entry, now, fadeTime, cutAt)
	end
end)

return HandLightning
