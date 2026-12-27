--!strict
-- The lightning of the Shock Grab (skill 1). Looks only: nothing here touches gameplay.
-- Wind-up: sparks on the arm that grabs. Pull: ragged bolts from the hand to every target. Hold: lightning crawls over the
-- held target and jumps off it. Throw: one short burst.
-- SkillEffects calls Start for each target. The look comes from ReplicatedStorage.Effects.ShockGrab: the parts Bolt and Glow,
-- the PointLight Light and the attributes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local settings = ReplicatedStorage:WaitForChild("Effects"):WaitForChild("ShockGrab")

local SKILL_ID = "ShockGrab" -- value of the character attribute UsingSkill
local MAX_TARGETS = 8 -- drawn at once, to stay light on phones
local MAX_DISTANCE = 200 -- studs from the camera; farther ones are not drawn
local STEP_TIME = 0.04 -- seconds between two shapes of the lightning
local STRAND_SEGMENTS = 9 -- pieces of a bolt from the hand to the target
local FORK_SEGMENTS = 3
local CRAWL_SEGMENTS = 5 -- pieces of a bolt on the body
local ARC_SEGMENTS = 4 -- pieces of a spark in the air
local STRIKE_SEGMENTS = 6 -- pieces of a long lightning away from the body
local FADE_TIME = 0.08 -- seconds in which it disappears when there is no burst
local HAND = Vector3.new(0, -1, 0) -- in the space of the arm
local LIMBS = { "Torso", "Head", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }
local HIDDEN = CFrame.new(0, -5000, 0)

type Bolt = {
	cores: { BasePart },
	glows: { BasePart },
	anchor: BasePart?, -- the pieces move along with it
	offsets: { CFrame? }, -- of each piece, seen from the anchor. nil: a gap
}
type Strand = { bolt: Bolt, jitter: { Vector3 }, widths: { number } }
type Effect = {
	folder: Folder,
	arm: BasePart,
	torso: BasePart?, -- nil: only the sparks on the arm of the user
	limbs: { BasePart },
	strands: { Strand },
	forks: { Bolt },
	crawls: { Bolt },
	arcs: { Bolt },
	strikes: { Bolt },
	lamp: BasePart?,
	light: PointLight?,
	brightness: number,
	nextStepAt: number,
	endedAt: number?,
	fadeTime: number,
	isBurst: boolean,
	isOver: () -> (boolean, boolean), -- whether it is over, and whether it ends with a burst
}

local random = Random.new()
local active: { Effect } = {}
local targetCount = 0
local charging: { [Model]: boolean } = {}

local container = Instance.new("Folder")
container.Name = "ShockLightning"
container.Parent = Workspace

local ShockLightning = {}

local function read(name: string, default: number): number
	local value = settings:GetAttribute(name)
	return if type(value) == "number" then value else default
end

local function readCount(name: string, default: number, highest: number): number
	return math.clamp(math.floor(read(name, default)), 0, highest)
end

local function randomVector(): Vector3
	return Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1))
end

local function cloneParts(name: string, count: number, parent: Instance): { BasePart }
	local template = settings:FindFirstChild(name)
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

local function newBolts(count: number, segments: number, parent: Instance): { Bolt }
	local bolts: { Bolt } = {}
	for _ = 1, count do
		table.insert(bolts, {
			cores = cloneParts("Bolt", segments, parent),
			glows = cloneParts("Glow", segments, parent),
			anchor = nil,
			offsets = {},
		})
	end
	return bolts
end

-- Sets piece number index of a bolt. The points are in the space of its anchor
local function setPiece(bolt: Bolt, index: number, from: Vector3, to: Vector3, width: number, glowWidth: number)
	local length = (to - from).Magnitude
	if length < 0.01 or width < 0.01 then
		bolt.offsets[index] = nil
		return
	end
	-- A little longer, so that no gap shows at the corners
	bolt.cores[index].Size = Vector3.new(width, width, length + width * 0.4)
	bolt.glows[index].Size = Vector3.new(glowWidth, glowWidth, length + glowWidth * 0.4)
	bolt.offsets[index] = CFrame.lookAt((from + to) / 2, to)
end

-- A zigzag that gets thinner towards its end
local function zigzag(bolt: Bolt, anchor: BasePart, start: Vector3, path: Vector3, width: number, glowWidth: number)
	bolt.anchor = anchor
	local step = path / #bolt.cores
	local from = start
	for index = 1, #bolt.cores do
		local to = from + step + randomVector() * step.Magnitude * 0.75
		local thinner = 1 - 0.6 * (index - 1) / #bolt.cores
		setPiece(bolt, index, from, to, width * thinner, glowWidth * thinner)
		from = to
	end
end

-- A bolt over the surface of a body part
local function crawl(bolt: Bolt, limb: BasePart, width: number, glowWidth: number, gaps: number)
	bolt.anchor = limb
	local half = limb.Size / 2
	local angle = random:NextNumber(0, 2 * math.pi)
	local turn = random:NextNumber(-0.7, 0.7)
	local height = random:NextNumber(-1, 1)
	local rise = if height > 0 then -1 else 1
	local function point(): Vector3
		local x, z = math.cos(angle), math.sin(angle)
		local toEdge = 1 / math.max(math.abs(x), math.abs(z))
		local above = random:NextNumber(0.08, 0.3)
		return Vector3.new(x * (half.X * toEdge + above), height * half.Y, z * (half.Z * toEdge + above))
	end
	local from = point()
	for index = 1, #bolt.cores do
		angle += turn + random:NextNumber(-0.5, 0.5)
		height = math.clamp(height + rise * random:NextNumber(0.1, 0.5), -1.05, 1.05)
		local to = point()
		local uneven = if random:NextNumber() < gaps then 0 else random:NextNumber(0.5, 1.3)
		setPiece(bolt, index, from, to, width * uneven, glowWidth * uneven)
		from = to
	end
end

local function clear(bolt: Bolt)
	table.clear(bolt.offsets)
end

-- The bolts from the hand to the target follow both in every frame, only their shape changes in steps
local function drawStrands(effect: Effect, isNewShape: boolean, strength: number)
	local torso = effect.torso
	if not torso or #effect.strands == 0 then
		return
	end
	local from, to = effect.arm.CFrame * HAND, torso.Position
	local jitter = math.min(read("Jitter", 0.9), 0.25 + 0.1 * (to - from).Magnitude)
	local width, glowWidth = read("BoltWidth", 0.17) * strength, read("GlowWidth", 0.5) * strength
	local gaps = read("Gaps", 0.07)
	for _, strand in effect.strands do
		if isNewShape then
			for index = 1, STRAND_SEGMENTS do
				strand.jitter[index] = randomVector()
				strand.widths[index] = if random:NextNumber() < gaps then 0 else random:NextNumber(0.45, 1.35)
			end
		end
		local previous = from
		for index = 1, STRAND_SEGMENTS do
			local point = from:Lerp(to, index / STRAND_SEGMENTS)
			if index < STRAND_SEGMENTS then
				point += strand.jitter[index] * jitter
			end
			setPiece(strand.bolt, index, previous, point, width * strand.widths[index], glowWidth * strand.widths[index])
			previous = point
		end
	end
end

local function reshape(effect: Effect, strength: number)
	local size = if effect.isBurst then read("BurstSize", 1.5) else 1
	local width = read("BoltWidth", 0.17) * strength
	local glowWidth = read("GlowWidth", 0.5) * strength
	local gaps = read("Gaps", 0.07)
	local limbs = effect.limbs

	for _, bolt in effect.crawls do
		-- Some vanish, some change and some stay for another moment, so they flicker out of step
		local chance = random:NextNumber()
		if chance < 0.15 or random:NextNumber() > strength then
			clear(bolt)
		elseif chance < 0.8 then
			crawl(bolt, limbs[random:NextInteger(1, #limbs)], width * 0.6, glowWidth * 0.6, gaps)
		end
	end

	local torso = effect.torso
	if not torso then
		return
	end
	for _, bolt in effect.forks do
		local strand = effect.strands[random:NextInteger(1, #effect.strands)]
		local offset = strand.bolt.offsets[random:NextInteger(2, STRAND_SEGMENTS)]
		if effect.isBurst or not offset or random:NextNumber() < 0.3 then
			clear(bolt)
		else
			-- Strands are in world space, so the anchor's place has to be taken out
			local start = torso.CFrame:PointToObjectSpace(offset.Position)
			zigzag(bolt, torso, start, random:NextUnitVector() * random:NextNumber(0.9, 2), width * 0.6, glowWidth * 0.6)
		end
	end
	for _, bolt in effect.arcs do
		local chance = random:NextNumber()
		if chance < 0.25 or random:NextNumber() > strength then
			clear(bolt)
		elseif chance < 0.85 then
			local outwards = random:NextUnitVector()
			local length = read("ArcLength", 1.9) * random:NextNumber(0.5, 1.2) * size
			local path = (outwards + randomVector() * 0.6) * length
			zigzag(bolt, torso, outwards * random:NextNumber(1.2, 2.6) * size, path, width * 0.65, glowWidth * 0.65)
		end
	end
	for _, bolt in effect.strikes do
		if random:NextNumber() < (if effect.isBurst then 0.15 else 0.45) or random:NextNumber() > strength then
			clear(bolt)
			continue
		end
		-- Half of them reach for the ground, the others go sideways and up
		local angle = random:NextNumber(0, 2 * math.pi)
		local reach = read("StrikeLength", 4) * random:NextNumber(0.6, 1.2) * size
		local rise = if random:NextNumber() < 0.5 then -2.8 else random:NextNumber(0, 0.8) * reach
		local path = Vector3.new(math.cos(angle) * reach, rise, math.sin(angle) * reach)
		zigzag(bolt, torso, Vector3.zero, torso.CFrame:VectorToObjectSpace(path), width, glowWidth)
	end
end

-- Collects where every piece is now, to move all of them in one call
local function collect(bolts: { Bolt }, parts: { BasePart }, places: { CFrame })
	for _, bolt in bolts do
		local anchor = if bolt.anchor then bolt.anchor.CFrame else CFrame.identity
		for index, core in bolt.cores do
			local offset = bolt.offsets[index]
			local place = if offset then anchor * offset else HIDDEN
			table.insert(parts, core)
			table.insert(places, place)
			table.insert(parts, bolt.glows[index])
			table.insert(places, place)
		end
	end
end

local function isGone(effect: Effect): boolean
	local torso = effect.torso
	return not effect.arm:IsDescendantOf(Workspace) or (torso ~= nil and not torso:IsDescendantOf(Workspace))
end

local function update(effect: Effect, now: number)
	if not effect.endedAt then
		local isOver, isBurst = effect.isOver()
		if isOver then
			effect.endedAt = now
			effect.isBurst = isBurst
			effect.fadeTime = if isBurst then math.max(read("BurstTime", 0.3), 0.05) else FADE_TIME
			effect.nextStepAt = 0
			for _, strand in effect.strands do
				clear(strand.bolt)
			end
		end
	end
	local endedAt = effect.endedAt
	local strength = if endedAt then math.clamp(1 - (now - endedAt) / effect.fadeTime, 0, 1) else 1
	local isNewShape = now >= effect.nextStepAt
	if not endedAt then
		drawStrands(effect, isNewShape, strength)
	end
	if isNewShape then
		effect.nextStepAt = now + STEP_TIME
		reshape(effect, if effect.isBurst then math.sqrt(strength) else strength)
		if effect.light then
			local flash = if effect.isBurst then 2.5 else random:NextNumber(0.4, 1)
			effect.light.Brightness = effect.brightness * flash * strength
		end
	end

	local parts: { BasePart }, places: { CFrame } = {}, {}
	for _, strand in effect.strands do
		collect({ strand.bolt }, parts, places)
	end
	collect(effect.forks, parts, places)
	collect(effect.crawls, parts, places)
	collect(effect.arcs, parts, places)
	collect(effect.strikes, parts, places)
	if effect.lamp and effect.torso then
		table.insert(parts, effect.lamp)
		table.insert(places, CFrame.new(effect.torso.Position))
	end
	Workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
end

local function isNear(position: Vector3): boolean
	local camera = Workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - position).Magnitude <= MAX_DISTANCE
end

-- Sparks on the arm that grabs, from the press until the skill is over, however it ends
local function startCharge(character: Model)
	local arm = character:FindFirstChild("Right Arm")
	if not arm or not arm:IsA("BasePart") or not isNear(arm.Position) then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "Charge"
	table.insert(active, {
		folder = folder,
		arm = arm,
		torso = nil,
		limbs = { arm },
		strands = {},
		forks = {},
		crawls = newBolts(readCount("HandBoltCount", 5, 10), CRAWL_SEGMENTS, folder),
		arcs = {},
		strikes = {},
		lamp = nil,
		light = nil,
		brightness = 0,
		nextStepAt = 0,
		endedAt = nil,
		fadeTime = FADE_TIME,
		isBurst = false,
		isOver = function()
			return character:GetAttribute("UsingSkill") ~= SKILL_ID, false
		end,
	})
	folder.Parent = container
end

-- Whether this lightning belongs to the Shock Grab. The other skills use the same remote
function ShockLightning.IsFor(user: Model?): boolean
	return user ~= nil and user:GetAttribute("UsingSkill") == SKILL_ID
end

-- duration: seconds. isHeld: the target that is held and thrown; the others are only pulled past the user
function ShockLightning.Start(target: Model, arm: BasePart, torso: BasePart, duration: number, isHeld: boolean)
	if targetCount >= MAX_TARGETS or not isNear(torso.Position) then
		return
	end
	targetCount += 1
	local folder = Instance.new("Folder")
	folder.Name = "Target"

	local limbs: { BasePart } = {}
	for _, name in LIMBS do
		local limb = target:FindFirstChild(name)
		if limb and limb:IsA("BasePart") then
			table.insert(limbs, limb)
		end
	end
	local strands: { Strand } = {}
	for _, bolt in newBolts(math.max(readCount("StrandCount", 3, 6) - (if isHeld then 0 else 1), 1), STRAND_SEGMENTS, folder) do
		table.insert(strands, {
			bolt = bolt,
			jitter = table.create(STRAND_SEGMENTS, Vector3.zero),
			widths = table.create(STRAND_SEGMENTS, 1),
		})
	end

	-- The others are gone after a moment and can be many, so they get less
	local share = if isHeld then 1 else 0.4
	local lamp: BasePart? = nil
	local light: PointLight? = nil
	local template = settings:FindFirstChild("Light")
	if isHeld and template and template:IsA("PointLight") then
		local part = cloneParts("Bolt", 1, folder)[1]
		part.Transparency = 1
		local copy = template:Clone()
		copy.Parent = part
		lamp, light = part, copy
	end

	local endsAt = os.clock() + duration
	local wasGrabbed = false
	table.insert(active, {
		folder = folder,
		arm = arm,
		torso = torso,
		limbs = limbs,
		strands = strands,
		forks = newBolts(math.floor(readCount("ForkCount", 6, 12) * share), FORK_SEGMENTS, folder),
		crawls = newBolts(math.floor(readCount("CrawlCount", 10, 20) * share), CRAWL_SEGMENTS, folder),
		arcs = newBolts(math.floor(readCount("ArcCount", 12, 24) * share), ARC_SEGMENTS, folder),
		strikes = newBolts(math.floor(readCount("StrikeCount", 6, 12) * share), STRIKE_SEGMENTS, folder),
		lamp = lamp,
		light = light,
		brightness = if light then light.Brightness else 0,
		nextStepAt = 0,
		endedAt = nil,
		fadeTime = FADE_TIME,
		isBurst = false,
		isOver = function()
			-- The throw knocks the target down before it lets go. Any other end lets go without a burst
			local isGrabbed = target:GetAttribute("Grabbed") == true
			local isLetGo = wasGrabbed and not isGrabbed
			wasGrabbed = isGrabbed
			if isLetGo then
				return true, isHeld and target:GetAttribute("KnockedDown") ~= nil
			end
			-- A little longer for a held target, because the throw arrives a moment after the time is over
			return os.clock() >= endsAt + (if isGrabbed then 0.5 else 0), false
		end,
	})
	folder.Parent = container
end

RunService.PreRender:Connect(function()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character and character:GetAttribute("UsingSkill") == SKILL_ID and not charging[character] then
			charging[character] = true
			startCharge(character)
		end
	end
	for character in charging do
		if not character.Parent or character:GetAttribute("UsingSkill") ~= SKILL_ID then
			charging[character] = nil
		end
	end

	local now = os.clock()
	for index = #active, 1, -1 do
		local effect = active[index]
		local endedAt = effect.endedAt
		if isGone(effect) or (endedAt and now - endedAt >= effect.fadeTime) then
			effect.folder:Destroy()
			table.remove(active, index)
			if effect.torso then
				targetCount -= 1
			end
		else
			update(effect, now)
		end
	end
end)

return ShockLightning
