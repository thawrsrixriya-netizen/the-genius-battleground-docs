--!strict
-- The dashes of lightning mode: the body turns into static like an old TV, becomes a lightning bolt that follows
-- the path, and turns back at the end, in a forward dash just before the hit. Looks only: nothing here touches gameplay.
-- What it looks like is in ReplicatedStorage.Effects.LightningDash: the parts, the light and the attributes there.
-- The real body is hidden and shown again by VanishEffect. The static is made of separate parts in front of it, so this script
-- never changes the character.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local effect = ReplicatedStorage:WaitForChild("Effects"):WaitForChild("LightningDash")
local localPlayer = Players.LocalPlayer :: Player

local MAX_DISTANCE = 200 -- studs from the camera; farther dashes are not drawn
local MAX_BOLTS = 10 -- on screen at once, to stay light on phones
local MAX_PIXELS = 600 -- the same, for all static together
local STEP_TIME = 0.04 -- seconds between two shapes of the lightning and the static
local POINT_DISTANCE = 2.5 -- studs between two corners of the bolt
local MAX_POINTS = 24
local ARC_RADIUS = 2.2 -- studs around the hidden body
local SQUASH_START = 0.6 -- share of the static after which the body collapses into a line, like a TV that is turned off
local LIMBS = { "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }

type Bolt = {
	folder: Folder,
	points: { Vector3 },
	segments: { BasePart }, -- one after another for each strand: core, glow, then the thin ones
	arcs: { BasePart },
	light: PointLight?,
	nextStepAt: number,
	endedAt: number?,
}

type Limb = {
	part: BasePart,
	source: BasePart?, -- the limb to follow; nil: stay where the dash started
	pose: CFrame,
	size: Vector3,
	tear: number, -- studs to the side, like a torn picture
}

type Pixel = { part: BasePart, limb: number, offset: CFrame }

type Static = {
	player: Player,
	folder: Folder,
	limbs: { Limb },
	pixels: { Pixel },
	center: CFrame,
	startedAt: number,
	duration: number,
	nextStepAt: number,
	isArrival: boolean,
}

type Dash = { character: Model, id: any, bolt: Bolt? }

local random = Random.new()
local dashes: { [Player]: Dash } = {}
local bolts: { Bolt } = {}
local statics: { Static } = {}

local container = Instance.new("Folder")
container.Name = "LightningDashEffects"
container.Parent = Workspace

-- An attribute that was deleted or has the wrong type falls back to the default.
local function read<T>(name: string, default: T): T
	local value: any = effect:GetAttribute(name)
	return if typeof(value) == typeof(default) then value else default
end

local function clonePart(template: Instance?, parent: Instance): BasePart
	local part = if template and template:IsA("BasePart") then template:Clone() else Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = parent
	return part
end

local function place(part: BasePart, from: Vector3, to: Vector3, width: number)
	local length = (to - from).Magnitude
	if length > 0.01 then
		part.Size = Vector3.new(width, width, length)
		part.CFrame = CFrame.lookAt((from + to) / 2, to)
	end
end

---- Lightning ----

local function newBolt(from: Vector3): Bolt?
	if #bolts >= MAX_BOLTS then
		return nil
	end
	local folder = Instance.new("Folder")
	folder.Name = "Bolt"
	local bolt: Bolt = { folder = folder, points = { from, from }, segments = {}, arcs = {}, light = nil, nextStepAt = 0, endedAt = nil }
	for _ = 1, math.clamp(read("ArcCount", 7), 0, 30) do
		local arc = clonePart(effect:FindFirstChild("Bolt"), folder)
		arc.Size = Vector3.zero
		arc.Position = from
		table.insert(bolt.arcs, arc)
	end
	local light = effect:FindFirstChild("Light")
	if light and light:IsA("PointLight") and bolt.arcs[1] then
		bolt.light = light:Clone()
		;(bolt.light :: PointLight).Parent = bolt.arcs[1]
	end
	folder.Parent = container
	table.insert(bolts, bolt)
	return bolt
end

-- The last point follows the body; a new corner stays behind every few studs, so the bolt bends with the path.
local function extendBolt(bolt: Bolt, position: Vector3)
	local points = bolt.points
	points[#points] = position
	if #points < MAX_POINTS and (position - points[#points - 1]).Magnitude >= POINT_DISTANCE then
		table.insert(points, position)
	end
end

local function drawBolt(bolt: Bolt, share: number)
	local points = bolt.points
	local jitter = read("Jitter", 1.3)
	local width = read("BoltWidth", 0.4) * share
	local glowWidth = read("GlowWidth", 1.2) * share
	local used = 0

	local function segment(templateName: string, from: Vector3, to: Vector3, thickness: number)
		used += 1
		local part = bolt.segments[used]
		if not part then
			part = clonePart(effect:FindFirstChild(templateName), bolt.folder)
			bolt.segments[used] = part
		end
		place(part, from, to, thickness)
	end

	local strands = math.clamp(math.floor(read("Strands", 2)), 0, 5)
	-- Corner by corner, so that a longer path only adds parts at the end of the list
	local previous = table.create(strands + 1, points[1])
	for index = 2, #points do
		local isEnd = index == #points
		for strand = 1, strands + 1 do
			local reach = if isEnd then 0 elseif strand == 1 then jitter * 0.6 else jitter * 1.4
			local point = points[index] + random:NextUnitVector() * random:NextNumber(0, reach)
			if strand == 1 then
				segment("Bolt", previous[strand], point, width)
				segment("Glow", previous[strand], point, glowWidth)
			else
				segment("Bolt", previous[strand], point, width * 0.35)
			end
			previous[strand] = point
		end
	end

	local head = points[#points]
	for _, arc in bolt.arcs do
		local start = head + random:NextUnitVector() * random:NextNumber(0.3, ARC_RADIUS)
		place(arc, start, start + random:NextUnitVector() * random:NextNumber(1, 2.5), width * 0.5)
	end
end

local function updateBolts(now: number)
	local fadeTime = math.max(read("BoltFadeTime", 0.25), 0.01)
	for index = #bolts, 1, -1 do
		local bolt = bolts[index]
		local share = if bolt.endedAt then 1 - (now - bolt.endedAt) / fadeTime else 1
		if share <= 0 then
			bolt.folder:Destroy()
			table.remove(bolts, index)
		elseif now >= bolt.nextStepAt then
			bolt.nextStepAt = now + STEP_TIME
			drawBolt(bolt, share)
			if bolt.light and bolt.endedAt then
				bolt.light.Brightness *= 0.7
			end
		end
	end
end

---- Static ----

local function removeStatic(index: number)
	statics[index].folder:Destroy()
	table.remove(statics, index)
end

-- isArrival: the static stays on the body and thins out. Otherwise it stands where the body was and collapses into a line.
local function newStatic(player: Player, character: Model, root: BasePart, isArrival: boolean, now: number)
	local duration = read("StaticTime", 0.25)
	if duration <= 0 then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "Static"
	local limbs: { Limb } = {}
	for _, name in LIMBS do
		local source = character:FindFirstChild(name)
		if source and source:IsA("BasePart") then
			-- The part of an R6 head is wider than the head that is seen
			local size = if name == "Head" then Vector3.one * 1.3 else source.Size + Vector3.one * 0.08
			table.insert(limbs, {
				part = clonePart(effect:FindFirstChild("Body"), folder),
				source = if isArrival then source else nil,
				pose = source.CFrame,
				size = size,
				tear = 0,
			})
		end
	end
	local templates = effect:FindFirstChild("Pixels")
	local choices = if templates then templates:GetChildren() else {}
	if #limbs == 0 then
		folder:Destroy()
		return
	end
	local pixels: { Pixel } = {}
	if #choices > 0 then
		local left = MAX_PIXELS
		for _, other in statics do
			left -= #other.pixels
		end
		for index = 1, math.clamp(read("StaticCount", 170), 0, math.max(left, 0)) do
			table.insert(pixels, { part = clonePart(choices[index % #choices + 1], folder), limb = 1, offset = CFrame.identity })
		end
	end
	folder.Parent = container
	table.insert(statics, {
		player = player,
		folder = folder,
		limbs = limbs,
		pixels = pixels,
		center = root.CFrame,
		startedAt = now,
		duration = duration,
		nextStepAt = 0,
		isArrival = isArrival,
	})
end

-- A random limb, bigger ones more often.
local function pickLimb(limbs: { Limb }): number
	local total = 0
	for _, limb in limbs do
		total += limb.size.X * limb.size.Y
	end
	local left = random:NextNumber() * total
	for index, limb in limbs do
		left -= limb.size.X * limb.size.Y
		if left <= 0 then
			return index
		end
	end
	return #limbs
end

-- New places for the pixels: flat dashes on the sides of the limbs that the camera sees.
local function shuffle(static: Static, share: number)
	local eye = (Workspace.CurrentCamera :: Camera).CFrame.Position
	local widths = read("StaticWidth", NumberRange.new(0.2, 0.9))
	for _, limb in static.limbs do
		limb.tear = if random:NextNumber() < 0.4 then random:NextNumber(-0.35, 0.35) else 0
		if static.isArrival then
			limb.part.Transparency = if share < 0.4 then 0 else random:NextNumber(0.3, 1)
		end
	end
	local visible = if static.isArrival then #static.pixels * (1 - share) else #static.pixels
	for index, pixel in static.pixels do
		pixel.part.Transparency = if index <= visible then 0 else 1
		pixel.limb = pickLimb(static.limbs)
		local limb = static.limbs[pixel.limb]
		local size = limb.size
		local toEye = limb.pose:PointToObjectSpace(eye)
		-- On the left or right side of the limb instead of the front or back; more often the side that faces the camera
		local turned = random:NextNumber() * (math.abs(toEye.X) + math.abs(toEye.Z)) < math.abs(toEye.X)
		local faceWidth = if turned then size.Z else size.X
		local depth = (if turned then size.X else size.Z) / 2 + 0.03
		local width = math.min(random:NextNumber(widths.Min, widths.Max), faceWidth)
		local height = random:NextNumber(0.08, 0.2)
		local side = if (if turned then toEye.X else toEye.Z) < 0 then -1 else 1
		pixel.part.Size = Vector3.new(width, height, 0.06)
		pixel.offset = CFrame.Angles(0, if turned then math.pi / 2 else 0, 0)
			* CFrame.new(
				random:NextNumber(-0.5, 0.5) * (faceWidth - width),
				random:NextNumber(-0.5, 0.5) * (size.Y - height),
				depth * side
			)
	end
end

local function updateStatics(now: number)
	for index = #statics, 1, -1 do
		local static = statics[index]
		local share = (now - static.startedAt) / static.duration
		local first = static.limbs[1].source
		-- The body dashes again, or is gone
		if share >= 1 or static.isArrival and (dashes[static.player] or not first or not first:IsDescendantOf(Workspace)) then
			removeStatic(index)
			continue
		end
		if now >= static.nextStepAt then
			static.nextStepAt = now + STEP_TIME
			shuffle(static, share)
		end

		local height = 1
		if not static.isArrival and share > SQUASH_START then
			height = math.max(1 - (share - SQUASH_START) / (1 - SQUASH_START), 0.03)
		end
		local function squash(pose: CFrame): CFrame
			if height == 1 then
				return pose
			end
			local offset = pose.Position - static.center.Position
			return pose.Rotation + static.center.Position + offset * Vector3.new(1, height, 1)
		end

		local parts: { BasePart } = {}
		local poses: { CFrame } = {}
		local right = static.center.RightVector
		for _, limb in static.limbs do
			if limb.source then
				limb.pose = limb.source.CFrame
			end
			limb.part.Size = limb.size * Vector3.new(1, height, 1)
			table.insert(parts, limb.part)
			table.insert(poses, squash(limb.pose + right * limb.tear))
		end
		for _, pixel in static.pixels do
			local limb = static.limbs[pixel.limb]
			table.insert(parts, pixel.part)
			table.insert(poses, squash((limb.pose + right * limb.tear) * pixel.offset))
		end
		Workspace:BulkMoveTo(parts, poses, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

---- Dashes ----

-- Something different for each lightning dash, or nil when there is none.
local function getDashId(player: Player, character: Model, root: BasePart, dash: Dash?): any
	if player == localPlayer then
		-- Set by DashInput, so it does not wait for the network
		return if player:GetAttribute("Vanishing") == true then player:GetAttribute("LightningDashAt") else nil
	end
	if character:GetAttribute("LightningForward") == "Hidden" then
		return "Forward"
	end
	local vanished = character:GetAttribute("Vanished") == true
	local direction = character:GetAttribute("Dashing")
	-- Skills make a character vanish too, but do not set Dashing
	local isStart = vanished and (direction == "Back" or direction == "Left" or direction == "Right")
	if isStart then
		return character:GetAttribute("ModeDashesLeft") or 0
	end
	-- VanishEffect keeps the body hidden a little longer, until it has arrived on this screen
	return if dash and (vanished or root.LocalTransparencyModifier >= 1) then dash.id else nil
end

local function endDash(player: Player, dash: Dash, now: number)
	dashes[player] = nil
	if dash.bolt then
		dash.bolt.endedAt = now
	end
end

local function updatePlayer(player: Player, now: number)
	local dash = dashes[player]
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local camera = Workspace.CurrentCamera
	if
		not character
		or not root
		or not humanoid
		or humanoid.Health <= 0
		or not camera
		or (camera.CFrame.Position - root.Position).Magnitude > MAX_DISTANCE
		or dash and dash.character ~= character
	then
		if dash then
			endDash(player, dash, now)
		end
		return
	end

	local id = getDashId(player, character, root, dash)
	if dash then
		if dash.bolt then
			extendBolt(dash.bolt, root.Position)
		end
		if id == dash.id then
			return
		end
		endDash(player, dash, now)
		if id == nil then
			newStatic(player, character, root, true, now)
		end
	end
	if id ~= nil then
		newStatic(player, character, root, false, now)
		dashes[player] = { character = character, id = id, bolt = newBolt(root.Position) }
	end
end

RunService.PreRender:Connect(function()
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		updatePlayer(player, now)
	end
	updateBolts(now)
	updateStatics(now)
end)

Players.PlayerRemoving:Connect(function(player: Player)
	local dash = dashes[player]
	if dash then
		endDash(player, dash, os.clock())
	end
end)
