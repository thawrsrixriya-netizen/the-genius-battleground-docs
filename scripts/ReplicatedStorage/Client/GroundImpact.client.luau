--!strict
-- Scatters rocks and dust where a character is driven into the ground. Looks only: nothing here touches gameplay.
-- Other client scripts can play an effect at a place: PlayAt (BindableEvent in this script), with the effect name and a position.
-- What it looks like is in ReplicatedStorage.Effects.<effect name>: the parts, the particles and the attributes there.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local effects = ReplicatedStorage:WaitForChild("Effects")
local impactRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("GroundImpact") :: RemoteEvent

local MAX_DISTANCE = 200 -- studs from the camera; farther impacts are not drawn
local MAX_ROCKS = 120 -- rocks and pebbles on screen at once, to stay light on phones
local LAND_TIMEOUT = 2.5 -- seconds to wait for the body to reach the ground
local LAND_HEIGHT = 1.7 -- studs from the ground to the centre of a body that has landed
local SETTLE_TIME = 0.8 -- after this many seconds a body that lies still counts as landed too,
local SETTLE_HEIGHT = 5 -- if the ground is this close (it may lie on somebody else)
local FADE_TIME = 0.3 -- seconds
local BOUNCE = 0.3 -- share of the speed a rock keeps on its first bounce

-- What an impact throws. The attributes of the effect start with the name, such as RockCount and PebbleCount.
-- These are the defaults for attributes that are missing.
local LAYERS = {
	{
		name = "Rock", -- big ones from the middle
		count = 10,
		scale = NumberRange.new(0.6, 1.4),
		radius = NumberRange.new(0.3, 1.5), -- studs from the impact where they start
		speed = NumberRange.new(8, 18),
		lift = NumberRange.new(16, 30),
	},
	{
		name = "Pebble", -- small ones in a ring around it
		count = 0,
		scale = NumberRange.new(0.2, 0.45),
		radius = NumberRange.new(3, 4.5),
		speed = NumberRange.new(3, 9),
		lift = NumberRange.new(14, 26),
	},
}

local PLAIN_MATERIALS = { [Enum.Material.Plastic] = true, [Enum.Material.SmoothPlastic] = true }

type Rock = {
	part: BasePart,
	position: Vector3,
	velocity: Vector3,
	rotation: CFrame,
	spinAxis: Vector3,
	spinSpeed: number,
	restHeight: number,
	bounced: boolean,
	resting: boolean,
	missedGround: boolean, -- it flew over an edge, so it keeps falling
}

local random = Random.new()
local activeRocks = 0
-- Counts the impacts of each body, so that a newer one can take over. Weak keys: forgets bodies that are gone
local newestImpact: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

-- An attribute that was deleted or has the wrong type falls back to the default.
local function read<T>(effect: Instance, name: string, default: T): T
	local value: any = effect:GetAttribute(name)
	return if typeof(value) == typeof(default) then value else default
end

local function pick(range: NumberRange): number
	return range.Min + (range.Max - range.Min) * random:NextNumber()
end

-- The first solid thing below that is not a character.
local function findGround(from: Vector3, depth: number): RaycastResult?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	for _ = 1, 10 do
		local hit = Workspace:Raycast(from, -Vector3.yAxis * depth, params)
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

-- Waits until the body reaches the ground. Returns nil if it does not, for example after an escape dash in the air,
-- when a skill catches it, or when a newer impact of the same body takes over (an uppercut followed by a slam).
local function waitForLanding(character: Model): RaycastResult?
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil -- far away characters may not be streamed in
	end
	local impact = (newestImpact[character] or 0) + 1
	newestImpact[character] = impact
	local startedAt = os.clock()
	local wasDown = false
	while root:IsDescendantOf(Workspace) do
		local isDown = character:GetAttribute("KnockedDown") == true
		if wasDown and not isDown or character:GetAttribute("Grabbed") or newestImpact[character] ~= impact then
			return nil
		end
		wasDown = isDown

		local elapsed = os.clock() - startedAt
		local hit = findGround(root.Position, SETTLE_HEIGHT)
		if hit then
			-- A body that is still upright has not fallen yet: the fall is seen with a delay
			local isLying = math.abs(root.CFrame.UpVector.Y) < 0.7
			local hasSettled = elapsed > SETTLE_TIME and isLying and math.abs(root.AssemblyLinearVelocity.Y) < 2
			if hit.Distance <= LAND_HEIGHT or hasSettled then
				return hit
			end
		end
		if elapsed > LAND_TIMEOUT then
			return nil
		end
		RunService.PreRender:Wait()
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

-- Returns nil where there is no ground, such as beyond the edge of a platform.
local function newRock(effect: Instance, layer: typeof(LAYERS[1]), template: BasePart, hit: RaycastResult): Rock?
	local angle = random:NextNumber(0, 2 * math.pi)
	local outward = Vector3.new(math.cos(angle), 0, math.sin(angle))
	local offset = outward * pick(read(effect, layer.name .. "Radius", layer.radius))
	-- Follows the tilt of the ground
	local position = hit.Position + offset - Vector3.yAxis * (offset:Dot(hit.Normal) / math.max(hit.Normal.Y, 0.1))
	if not findGround(position + Vector3.yAxis, 3) then
		return nil
	end

	local part = template:Clone()
	part.Size *= pick(read(effect, layer.name .. "Scale", layer.scale))
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	if read(effect, "MatchGround", true) then
		matchGround(part, hit)
	end

	local speed = pick(read(effect, layer.name .. "Speed", layer.speed))
	local lift = pick(read(effect, layer.name .. "Lift", layer.lift))
	local rock: Rock = {
		part = part,
		position = position,
		velocity = outward * speed + Vector3.yAxis * lift,
		rotation = CFrame.fromOrientation(random:NextNumber(0, 6), random:NextNumber(0, 6), 0),
		spinAxis = random:NextUnitVector(),
		spinSpeed = random:NextNumber(5, 15),
		restHeight = math.min(part.Size.X, part.Size.Y, part.Size.Z) / 2,
		bounced = false,
		resting = false,
		missedGround = false,
	}
	part.CFrame = rock.rotation + rock.position
	return rock
end

local function moveRock(rock: Rock, hit: RaycastResult, deltaTime: number)
	if rock.resting then
		return
	end
	rock.velocity -= Vector3.yAxis * Workspace.Gravity * deltaTime
	rock.position += rock.velocity * deltaTime
	rock.rotation = CFrame.fromAxisAngle(rock.spinAxis, rock.spinSpeed * deltaTime) * rock.rotation

	-- The ground is taken as flat around the impact, tilted like the spot that was hit
	local height = (rock.position - hit.Position):Dot(hit.Normal) - rock.restHeight
	if height <= 0 and rock.velocity.Y < 0 and not rock.missedGround then
		if not findGround(rock.position + Vector3.yAxis, 3) then
			rock.missedGround = true
		else
			rock.position -= hit.Normal * height
			if rock.bounced then
				rock.resting = true
			else
				rock.bounced = true
				rock.velocity = Vector3.new(rock.velocity.X, -rock.velocity.Y, rock.velocity.Z) * BOUNCE
			end
		end
	end
	rock.part.CFrame = rock.rotation + rock.position
end

local function throwRocks(effect: Instance, folder: Folder, hit: RaycastResult)
	local templates: { BasePart } = {}
	local rockFolder = effect:FindFirstChild("Rocks")
	for _, child in if rockFolder then rockFolder:GetChildren() else {} do
		if child:IsA("BasePart") then
			table.insert(templates, child)
		end
	end
	if #templates == 0 then
		return
	end

	local rocks: { Rock } = {}
	for _, layer in LAYERS do
		local count = math.min(math.floor(read(effect, layer.name .. "Count", layer.count)), MAX_ROCKS - activeRocks)
		for _ = 1, count do
			local rock = newRock(effect, layer, templates[random:NextInteger(1, #templates)], hit)
			if rock then
				rock.part.Parent = folder
				table.insert(rocks, rock)
				activeRocks += 1
			end
		end
	end

	local lifetime = read(effect, "RockTime", 1.2)
	local age = 0
	while age < lifetime do
		local deltaTime = RunService.PreRender:Wait()
		age += deltaTime
		local fade = math.clamp(1 - (lifetime - age) / FADE_TIME, 0, 1)
		for _, rock in rocks do
			moveRock(rock, hit, math.min(deltaTime, 0.05))
			if fade > 0 then
				rock.part.Transparency = fade
			end
		end
	end
	activeRocks -= #rocks
	for _, rock in rocks do
		rock.part:Destroy()
	end
end

-- Plays every ParticleEmitter inside the part Burst once. The attribute EmitCount on an emitter is its number of particles.
-- Returns the seconds until the last particle is gone.
local function emitParticles(effect: Instance, folder: Folder, hit: RaycastResult): number
	local template = effect:FindFirstChild("Burst")
	if not template or not template:IsA("BasePart") then
		return 0
	end
	local burst = template:Clone()
	burst.Anchored = true
	burst.CanCollide = false
	burst.CanQuery = false
	burst.CanTouch = false
	burst.Transparency = 1
	burst.CFrame = CFrame.new(hit.Position)
	burst.Parent = folder
	local longest = 0
	for _, emitter in burst:GetDescendants() do
		if emitter:IsA("ParticleEmitter") then
			emitter.Enabled = false
			emitter:Emit(read(emitter, "EmitCount", 10))
			longest = math.max(longest, emitter.Lifetime.Max)
		end
	end
	return longest
end

local function play(effect: Instance?, hit: RaycastResult?)
	local camera = Workspace.CurrentCamera
	if not effect or not hit or not camera or (camera.CFrame.Position - hit.Position).Magnitude > MAX_DISTANCE then
		return
	end

	local folder = Instance.new("Folder")
	folder.Name = "GroundImpact"
	folder.Parent = Workspace
	local startedAt = os.clock()
	local particleTime = emitParticles(effect, folder, hit)
	local smoke = (script:WaitForChild("CrackSmoke") :: ParticleEmitter):Clone()
 local point = Instance.new("Attachment")
 point.Name = "CrackSmokePoint"
 point.CFrame = CFrame.new(hit.Position + hit.Normal * 0.65)
 point.Parent = Workspace.Terrain
 smoke.Parent = point
 smoke:Emit(3)
 game:GetService("Debris"):AddItem(point, smoke.Lifetime.Max + 0.1)
 throwRocks(effect, folder, hit)
 task.wait(math.max(particleTime - (os.clock() - startedAt), 0))
	folder:Destroy()
end

impactRemote.OnClientEvent:Connect(function(effectName: string, character: Model?)
	local effect = effects:FindFirstChild(effectName)
	play(effect, if effect and character then waitForLanding(character) else nil)
end)

local playAt = script:WaitForChild("PlayAt") :: BindableEvent
playAt.Event:Connect(function(effectName: string, position: Vector3)
	play(effects:FindFirstChild(effectName), findGround(position + Vector3.yAxis, 4))
end)

-- Shock Grab: a shallow fractured basin, local visual geometry only.
local tweenService=game:GetService("TweenService")
local cfg=require(ReplicatedStorage.Shared.CombatConfig).Skills.ShockGrab
local skillEvent=ReplicatedStorage.Remotes.SkillEffect :: RemoteEvent
skillEvent.OnClientEvent:Connect(function(user:Model,target:Model,duration:number)
 if not user or not target or type(duration)~="number" or math.abs(duration-cfg.PullTime-cfg.HoldTime)>.01 then return end
 task.wait(cfg.PullTime)
 local a=user:FindFirstChild("HumanoidRootPart")
 local b=target:FindFirstChild("HumanoidRootPart")
 if not a or not a:IsA("BasePart") or not b or not b:IsA("BasePart") or not target:GetAttribute("Grabbed") then return end
 local mid=a.Position+a.CFrame.LookVector*math.min((b.Position-a.Position).Magnitude,cfg.HoldDistance)*.5
 local cam=Workspace.CurrentCamera
 if not cam or (cam.CFrame.Position-mid).Magnitude>MAX_DISTANCE then return end
 local ground=findGround(mid+Vector3.yAxis*2,12)
 if not ground then return end
 local folder=Instance.new("Folder")
 folder.Name="ShockCrater"
 folder.Parent=Workspace
 game:GetService("Debris"):AddItem(folder,cfg.HoldTime+3)
 local rng=Random.new()
 local function slab(hit:RaycastResult,size:Vector3,cf:CFrame,delayTime:number)
  local v=(effects.Slam.Rocks.Block :: BasePart):Clone()
  v.Anchored=true
  v.CanCollide=false
  v.CanQuery=false
  v.CanTouch=false
  matchGround(v,hit)
  v.Size=size
  v.CFrame=cf-Vector3.yAxis*(size.Y+1.3)
  v.Parent=folder
  tweenService:Create(v,TweenInfo.new(.19,Enum.EasingStyle.Back,Enum.EasingDirection.Out,0,false,delayTime),{CFrame=cf}):Play()
 end
 local deadline=os.clock()+cfg.HoldTime
 for band,rad in {7,15,23} do
  if band>1 then task.wait(.18) end
  if not target:GetAttribute("Grabbed") then break end
  local count=rng:NextInteger(3*band+2,3*band+5)
  local phase=rng:NextNumber(0,math.pi*2)
  for i=1,count do
   local angle=phase+(i+rng:NextNumber(-.28,.28))*2*math.pi/count
   local radial=Vector3.new(math.cos(angle),0,math.sin(angle))
   local radius=rad+rng:NextNumber(-.75,.75)
   local hit=findGround(ground.Position+radial*radius+Vector3.yAxis*2,4)
   if not hit or hit.Normal.Y<.7 then continue end
   local base=CFrame.fromMatrix(hit.Position,hit.Normal:Cross(radial).Unit,hit.Normal)
   local size=Vector3.new(rng:NextNumber(1.3,3.8),rng:NextNumber(.55,1.55),rng:NextNumber(1.1,2.75))*(.78+.18*band)
   slab(hit,size,base*CFrame.new(0,-.08,0)*CFrame.Angles(rng:NextNumber(-.62,-.21),rng:NextNumber(-.36,.36),rng:NextNumber(-.17,.17)),rng:NextNumber(0,.06))
  end
 end

 repeat task.wait(.08) until os.clock()>=deadline or not target.Parent or not target:GetAttribute("Grabbed")
 task.wait(.55)
 for _,v in folder:GetChildren() do
  if v:IsA("BasePart") then
   for _,layer in v:GetChildren() do
    if layer:IsA("Decal") then tweenService:Create(layer,TweenInfo.new(.45),{Transparency=1}):Play() end
   end
   tweenService:Create(v,TweenInfo.new(.55,Enum.EasingStyle.Quad,Enum.EasingDirection.In,0,false,rng:NextNumber(0,.22)),{CFrame=v.CFrame-Vector3.yAxis*3,Transparency=1}):Play()
  end
 end
 task.wait(.85)
 folder:Destroy()
end)
