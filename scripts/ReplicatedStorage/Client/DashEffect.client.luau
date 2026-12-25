--!strict
-- Rocks that pop up along the path of a dash, and wind that follows the character. Looks only: nothing here touches gameplay.
-- What it looks like is in ReplicatedStorage.Effects.Dash: the parts, the trails and the attributes there.
-- Normal and escape dashes only. Every dash of lightning mode that hides the body has LightningDashEffect instead.
-- This player: the Player attribute DashVisible, set by DashInput, so it does not wait for the network.
-- Other players: the character attribute Dashing, set by the server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local effect = ReplicatedStorage:WaitForChild("Effects"):WaitForChild("Dash")
local localPlayer = Players.LocalPlayer :: Player

local MAX_DISTANCE = 200 -- studs from the camera; farther dashes are not drawn
local MAX_ROCKS = 120 -- on screen at once, to stay light on phones
local GROUND_REACH = 4.5 -- studs from the character's centre down to the ground; higher up there are no rocks
local RISE_TIME = 0.08 -- seconds a rock takes to come out of the ground
local SINK_TIME = 0.25 -- seconds it takes to go back
local MAX_STEP = 15 -- studs in one frame; more is a teleport, not a dash
local TAIL_TIME = 0.3 -- seconds another player may still be seen dashing after Dashing ends
local TAIL_SPEED = 28 -- studs per second; faster than any run, so it can only be the dash

local PLAIN_MATERIALS = { [Enum.Material.Plastic] = true, [Enum.Material.SmoothPlastic] = true }

type Rock = {
	part: BasePart,
	top: CFrame, -- where it stands when it is out of the ground
	depth: number, -- studs it starts and ends below that
	bornAt: number,
	lifetime: number,
	isUp: boolean,
}

type Dash = {
	character: Model,
	position: Vector3, -- in the last frame
	untilRock: number, -- studs to go until the next pair of rocks
	lastActiveAt: number, -- last os.clock() time the dash was really on
	wind: BasePart?,
	windTime: number, -- seconds until the last streak is gone
	spin: number,
}

local random = Random.new()
local rocks: { Rock } = {}
local dashes: { [Player]: Dash } = {}

local folder = Instance.new("Folder")
folder.Name = "DashEffects"
folder.Parent = Workspace

-- An attribute that was deleted or has the wrong type falls back to the default.
local function read<T>(name: string, default: T): T
	local value: any = effect:GetAttribute(name)
	return if typeof(value) == typeof(default) then value else default
end

local function pick(range: NumberRange): number
	return range.Min + (range.Max - range.Min) * random:NextNumber()
end

-- The first solid thing below that is not a character.
local function findGround(from: Vector3): RaycastResult?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	for _ = 1, 10 do
		local hit = Workspace:Raycast(from, -Vector3.yAxis * GROUND_REACH, params)
		if not hit then
			return nil
		end
		local model = hit.Instance:FindFirstAncestorOfClass("Model")
		if not model or not model:FindFirstChildOfClass("Humanoid") then
			return hit
		end
		params:AddToFilter(model)
	end
	return nil
end

-- Gives a rock the look of the ground. Plain plastic keeps the rock's own material, so it still looks like stone.
local function matchGround(part: BasePart, hit: RaycastResult)
	local ground = hit.Instance
	if ground.Transparency >= 1 then
		return
	end
	local color = ground.Color
	if ground:IsA("Terrain") then
		color = ground:GetMaterialColor(hit.Material)
	end
	-- Slightly different shades, so that the rocks stand out from the ground
	part.Color = color:Lerp(if random:NextNumber() < 0.5 then Color3.new(1, 1, 1) else Color3.new(), random:NextNumber(0.05, 0.3))
	if not PLAIN_MATERIALS[hit.Material] then
		part.Material = hit.Material
	end
end

local function getRockTemplates(): { BasePart }
	local templates: { BasePart } = {}
	local rockFolder = effect:FindFirstChild("Rocks")
	for _, child in if rockFolder then rockFolder:GetChildren() else {} do
		if child:IsA("BasePart") then
			table.insert(templates, child)
		end
	end
	return templates
end

local function addRock(from: Vector3, outward: Vector3)
	local hit = findGround(from)
	local templates = getRockTemplates()
	if not hit or #templates == 0 or #rocks >= MAX_ROCKS then
		return
	end
	local part = templates[random:NextInteger(1, #templates)]:Clone()
	part.Size *= pick(read("RockScale", NumberRange.new(0.9, 1.6)))
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	if read("MatchGround", true) then
		matchGround(part, hit)
	end

	-- Pushed up by the dash, so it leans away from the path
	local lean = CFrame.fromAxisAngle(Vector3.yAxis:Cross(outward), random:NextNumber(0.2, 0.7))
	local rock: Rock = {
		part = part,
		top = CFrame.new(hit.Position + hit.Normal * part.Size.Y * 0.2) * lean * CFrame.fromOrientation(0, random:NextNumber(0, 2 * math.pi), 0),
		depth = part.Size.Magnitude,
		bornAt = os.clock(),
		lifetime = math.max(read("RockTime", 0.9), RISE_TIME + SINK_TIME),
		isUp = false,
	}
	part.CFrame = rock.top - Vector3.yAxis * rock.depth
	part.Parent = folder
	table.insert(rocks, rock)
end

local function updateRocks(now: number)
	for index = #rocks, 1, -1 do
		local rock = rocks[index]
		local age = now - rock.bornAt
		local left = rock.lifetime - age
		if left <= 0 then
			rock.part:Destroy()
			rocks[index] = rocks[#rocks]
			rocks[#rocks] = nil
		elseif left < SINK_TIME then
			rock.part.CFrame = rock.top - Vector3.yAxis * rock.depth * (1 - left / SINK_TIME) ^ 2
		elseif not rock.isUp then
			local share = math.min(age / RISE_TIME, 1)
			rock.isUp = share >= 1
			rock.part.CFrame = rock.top - Vector3.yAxis * rock.depth * (1 - share) ^ 2
		end
	end
end

-- Puts a copy of the part Wind around the character. Its streaks come from the Trails inside.
local function startWind(dash: Dash, pose: CFrame)
	local template = effect:FindFirstChild("Wind")
	if not template or not template:IsA("BasePart") then
		return
	end
	local wind = template:Clone()
	wind.Anchored = true
	wind.CanCollide = false
	wind.CanQuery = false
	wind.CanTouch = false
	wind.Transparency = 1
	wind.CFrame = pose
	for _, item in wind:GetDescendants() do
		if item:IsA("Trail") or item:IsA("ParticleEmitter") then
			local lifetime = if item:IsA("Trail") then item.Lifetime else item.Lifetime.Max
			dash.windTime = math.max(dash.windTime, lifetime)
		end
	end
	wind.Parent = folder
	dash.wind = wind
end

-- The streaks that are already there fade out by themselves.
local function endDash(player: Player, dash: Dash)
	dashes[player] = nil
	local wind = dash.wind
	if not wind then
		return
	end
	for _, item in wind:GetDescendants() do
		if item:IsA("Trail") or item:IsA("ParticleEmitter") then
			item.Enabled = false
		end
	end
	task.delay(dash.windTime, wind.Destroy, wind)
end

local function isDashing(player: Player, character: Model): boolean
	if player == localPlayer then
		return player:GetAttribute("DashVisible") == true
	end
	return character:GetAttribute("Dashing") ~= nil
end

local function updateDash(player: Player, character: Model, root: BasePart, now: number, dt: number)
	local dash = dashes[player]
	local active = isDashing(player, character)
	local isLightning = character:GetAttribute("Vanished") == true or character:GetAttribute("LightningForward") ~= nil
	local isHidden = player ~= localPlayer and isLightning
	-- Positions of other players arrive later than attributes
	local inTail = dash ~= nil and player ~= localPlayer and now - dash.lastActiveAt < TAIL_TIME
	if isHidden or not (active or inTail) or character:GetAttribute("KnockedDown") == true then
		if dash then
			endDash(player, dash)
		end
		return
	end

	local position = root.Position
	if not dash or dash.character ~= character then
		if dash then
			endDash(player, dash)
		end
		dashes[player] =
			{ character = character, position = position, untilRock = 0, lastActiveAt = now, wind = nil, windTime = 0, spin = 0 }
		return
	end
	if active then
		dash.lastActiveAt = now
	end

	local last = dash.position
	dash.position = position
	local moved = (position - last) * Vector3.new(1, 0, 1)
	local distance = moved.Magnitude
	if distance > MAX_STEP or distance < 0.01 then
		return
	end
	-- Another player who is still walking on this screen has not started the dash yet, or has ended it
	if player ~= localPlayer and distance < TAIL_SPEED * dt then
		return
	end

	local heading = moved.Unit
	dash.spin += math.rad(read("WindSpin", 240)) * dt
	local pose = CFrame.lookAlong(position, heading) * CFrame.Angles(0, 0, dash.spin)
	if dash.wind then
		dash.wind.CFrame = pose
	else
		startWind(dash, pose)
	end

	local spacing = math.max(read("RockSpacing", 2.2), 0.5)
	local side = heading:Cross(Vector3.yAxis)
	local covered = dash.untilRock
	while covered <= distance do
		local center = last:Lerp(position, covered / distance)
		for _, outward in { side, -side } do
			local along = heading * random:NextNumber(-0.3, 0.3) * spacing
			addRock(center + along + outward * pick(read("RockSide", NumberRange.new(1.2, 2))), outward)
		end
		covered += spacing
	end
	dash.untilRock = covered - distance
end

RunService.PreRender:Connect(function(dt: number)
	local now = os.clock()
	local camera = Workspace.CurrentCamera
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if character and root and camera and (camera.CFrame.Position - root.Position).Magnitude <= MAX_DISTANCE then
			updateDash(player, character, root, now, dt)
		elseif dashes[player] then
			endDash(player, dashes[player])
		end
	end
	updateRocks(now)
end)

Players.PlayerRemoving:Connect(function(player: Player)
	if dashes[player] then
		endDash(player, dashes[player])
	end
end)
