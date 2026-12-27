--!strict
-- While a player is in lightning mode, ragged electricity crawls over both arms and both legs and jumps off them.
-- Looks only. The server sets the character attribute Mode; this script draws it for every player on this screen.
-- It begins earlier, while the mode turns on, when ModePose says so. If that is cancelled it is gone at once.
-- What it looks like is in ReplicatedStorage.Effects.LightningLimbs: the parts, the light and the attributes there.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ModePose = require(ReplicatedStorage:WaitForChild("Client"):WaitForChild("ModePose"))
local effect = ReplicatedStorage:WaitForChild("Effects"):WaitForChild("LightningLimbs")

local MAX_DISTANCE = 150 -- studs from the camera; farther characters are not drawn
local MAX_CHARACTERS = 8 -- on screen at once, to stay light on phones
local LIMBS = { "Left Arm", "Right Arm", "Left Leg", "Right Leg" }
local BOLT_SEGMENTS = 8 -- pieces of a bolt that crawls over a limb
local ARC_SEGMENTS = 4 -- pieces of a spark that jumps off
local HIDDEN = CFrame.new(0, -5000, 0)

type Bolt = {
	isArc: boolean,
	cores: { BasePart },
	glows: { BasePart },
	offsets: { CFrame? }, -- of each piece, seen from the limb. nil: a gap
}
type Limb = { part: BasePart, bolts: { Bolt } }
type Aura = {
	folder: Folder,
	limbs: { Limb },
	lightPart: BasePart,
	light: PointLight?,
	brightness: number,
	nextStepAt: number,
	endedAt: number?, -- when the mode ended; from then on it fades
	isEarly: boolean, -- the mode is not on yet
}

local random = Random.new()
local auras: { [Model]: Aura } = {}
local auraCount = 0

local container = Instance.new("Folder")
container.Name = "LightningLimbEffects"
container.Parent = Workspace

local function read(name: string, default: number): number
	local value = effect:GetAttribute(name)
	return if type(value) == "number" then value else default
end

local function readCount(name: string, default: number, maximum: number): number
	return math.clamp(math.floor(read(name, default)), 0, maximum)
end

local function cloneParts(name: string, count: number, parent: Instance): { BasePart }
	local template = effect:FindFirstChild(name)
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

local function randomVector(): Vector3
	return Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1))
end

-- A point just above the surface of the limb. The limb is a box that is longest along Y.
local function surfacePoint(size: Vector3, angle: number, height: number, above: number): Vector3
	local x, z = math.cos(angle), math.sin(angle)
	local toEdge = 1 / math.max(math.abs(x), math.abs(z))
	return Vector3.new(x * (size.X / 2 * toEdge + above), height * size.Y / 2, z * (size.Z / 2 * toEdge + above))
end

-- Sets piece number index of a bolt, seen from the limb
local function setPiece(bolt: Bolt, index: number, from: Vector3, to: Vector3, width: number, glowWidth: number)
	local length = (to - from).Magnitude
	if length < 0.01 or width < 0.005 then
		bolt.offsets[index] = nil
		return
	end
	-- A little longer, so that no gap shows at the corners
	bolt.cores[index].Size = Vector3.new(width, width, length + width * 0.4)
	bolt.glows[index].Size = Vector3.new(glowWidth, glowWidth, length + glowWidth * 0.4)
	bolt.offsets[index] = CFrame.lookAt((from + to) / 2, to)
end

-- A bolt that winds along the limb
local function shapeBolt(bolt: Bolt, size: Vector3, strength: number)
	local width, glowWidth = read("BoltWidth", 0.05) * strength, read("GlowWidth", 0.15) * strength
	local jitter, above, gaps = read("Jitter", 0.16), read("Distance", 0.12), read("Gaps", 0.12)
	local angle = random:NextNumber(0, 2 * math.pi)
	local turn = random:NextNumber(-0.5, 0.5)
	local height = random:NextNumber(-1, 0.2)
	local step = random:NextNumber(0.7, 1.4) / #bolt.cores
	local from = surfacePoint(size, angle, height, above)
	for index = 1, #bolt.cores do
		angle += turn + random:NextNumber(-0.45, 0.45)
		height = math.clamp(height + step * random:NextNumber(0.5, 1.5), -1.05, 1)
		local to = surfacePoint(size, angle, height, above + random:NextNumber(0, jitter))
			+ Vector3.yAxis * random:NextNumber(-jitter, jitter)
		local uneven = if random:NextNumber() < gaps then 0 else random:NextNumber(0.5, 1.4)
		setPiece(bolt, index, from, to, width * uneven, glowWidth * uneven)
		from = to
	end
end

-- A short spark that jumps off the limb into the air
local function shapeArc(bolt: Bolt, size: Vector3, strength: number)
	local width, glowWidth = read("BoltWidth", 0.05) * strength, read("GlowWidth", 0.15) * strength
	local length = read("ArcLength", 0.9) * random:NextNumber(0.5, 1.2) / #bolt.cores
	local angle = random:NextNumber(0, 2 * math.pi)
	local from = surfacePoint(size, angle, random:NextNumber(-1, 0.8), 0)
	local outwards = Vector3.new(math.cos(angle), random:NextNumber(-0.7, 0.7), math.sin(angle))
	for index = 1, #bolt.cores do
		local to = from + (outwards + randomVector() * 0.9) * length
		local thinner = 0.8 - 0.5 * (index - 1) / #bolt.cores
		setPiece(bolt, index, from, to, width * thinner, glowWidth * thinner)
		from = to
	end
end

local function newAura(character: Model): Aura
	local folder = Instance.new("Folder")
	folder.Name = "LightningLimbs"
	local boltCount, arcCount = readCount("BoltCount", 5, 12), readCount("ArcCount", 3, 12)
	local limbs: { Limb } = {}
	for _, name in LIMBS do
		local part = character:FindFirstChild(name)
		if not part or not part:IsA("BasePart") then
			continue
		end
		local bolts: { Bolt } = {}
		for index = 1, boltCount + arcCount do
			local isArc = index > boltCount
			local segments = if isArc then ARC_SEGMENTS else BOLT_SEGMENTS
			table.insert(bolts, {
				isArc = isArc,
				cores = cloneParts("Bolt", segments, folder),
				glows = cloneParts("Glow", segments, folder),
				offsets = {},
			})
		end
		table.insert(limbs, { part = part, bolts = bolts })
	end

	local lightPart = cloneParts("Bolt", 1, folder)[1]
	lightPart.Transparency = 1
	local template = effect:FindFirstChild("Light")
	local light: PointLight? = nil
	if template and template:IsA("PointLight") then
		light = template:Clone();
		(light :: PointLight).Parent = lightPart
	end
	folder.Parent = container
	return {
		folder = folder,
		limbs = limbs,
		lightPart = lightPart,
		light = light,
		brightness = if light then light.Brightness else 0,
		nextStepAt = 0,
		endedAt = nil,
		isEarly = false,
	}
end

local function remove(character: Model)
	local aura = auras[character]
	if aura then
		auras[character] = nil
		auraCount -= 1
		aura.folder:Destroy()
	end
end

local function reshape(aura: Aura, strength: number)
	for _, limb in aura.limbs do
		for _, bolt in limb.bolts do
			-- Some vanish, some change and some stay for another moment, so they flicker out of step
			local chance = random:NextNumber()
			if chance < (if bolt.isArc then 0.45 else 0.15) or random:NextNumber() > strength then
				table.clear(bolt.offsets)
			elseif chance < 0.8 then
				if bolt.isArc then
					shapeArc(bolt, limb.part.Size, strength)
				else
					shapeBolt(bolt, limb.part.Size, strength)
				end
			end
		end
	end
	if aura.light then
		aura.light.Brightness = aura.brightness * strength * random:NextNumber(0.5, 1)
	end
end

local function draw(aura: Aura, root: BasePart, now: number, parts: { BasePart }, frames: { CFrame })
	if now >= aura.nextStepAt then
		aura.nextStepAt = now + math.max(read("StepTime", 0.05), 0.02)
		local fade = if aura.endedAt then (now - aura.endedAt) / math.max(read("FadeTime", 0.2), 0.01) else 0
		reshape(aura, math.clamp(1 - fade, 0, 1))
	end
	local anyVisible = false
	for _, limb in aura.limbs do
		-- Invisible in a lightning dash, in the dash of a skill and in first person. VanishEffect and the camera set this
		local isVisible = limb.part.LocalTransparencyModifier < 0.9 and limb.part:IsDescendantOf(Workspace)
		anyVisible = anyVisible or isVisible
		local limbFrame = limb.part.CFrame
		for _, bolt in limb.bolts do
			for index, core in bolt.cores do
				local offset = bolt.offsets[index]
				local frame = if isVisible and offset then limbFrame * offset else HIDDEN
				table.insert(parts, core)
				table.insert(frames, frame)
				table.insert(parts, bolt.glows[index])
				table.insert(frames, frame)
			end
		end
	end
	table.insert(parts, aura.lightPart)
	table.insert(frames, if anyVisible then root.CFrame else HIDDEN)
end

-- After VanishEffect (Last), so that nothing shows for a frame where a hidden character is
local impacts: {[Model]:number} = {}
ReplicatedStorage:WaitForChild("DashPunchImpact").OnClientEvent:Connect(function(target: Model)
 if target and target:IsA("Model") then impacts[target]=os.clock()+0.35 end
end)
RunService:BindToRenderStep("LightningLimbs", Enum.RenderPriority.Last.Value + 1, function()
	local now = os.clock()
	local camera = Workspace.CurrentCamera
	local parts: { BasePart } = {}
	local frames: { CFrame } = {}
	local seen: { [Model]: boolean } = {}
	local candidates: {[Model]:boolean} = {}
 for target,deadline in impacts do
  if not target.Parent or now>deadline+read("FadeTime",0.2) then impacts[target]=nil
  else candidates[target]=true end
 end
 for active in auras do candidates[active]=true end
 for _, player in Players:GetPlayers() do
  local model=player.Character
  if model then candidates[model]=true end
 end
 for character in candidates do
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not character or not root or not root:IsA("BasePart") or not camera then
			continue
		end
		if (camera.CFrame.Position - root.Position).Magnitude > MAX_DISTANCE then
			continue
		end
		local aura = auras[character]
		local isOn = character:GetAttribute("Mode") == "Lightning" or (impacts[character] or 0)>now
		local isEarly = not isOn and ModePose.IsCharged(character)
		if aura and aura.isEarly and not isOn and not isEarly then
			continue -- cancelled
		end
		if isOn or isEarly then
			if not aura and auraCount < MAX_CHARACTERS then
				aura = newAura(character)
				auras[character] = aura
				auraCount += 1
			elseif aura then
				aura.endedAt = nil
			end
		elseif aura then
			aura.endedAt = aura.endedAt or impacts[character] or now
			if now - (aura.endedAt :: number) > read("FadeTime", 0.2) then
				continue
			end
		end
		if aura then
			aura.isEarly = isEarly
			seen[character] = true
			draw(aura, root, now, parts, frames)
		end
	end
	for character in auras do
		if not seen[character] then
			remove(character)
		end
	end
	if #parts > 0 then
		Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)
