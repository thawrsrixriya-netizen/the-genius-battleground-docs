--!strict
-- The shapes of the movement animations for R6: walking and running cycles, the stop, the jump and the landing.
-- Only does the maths. MovementAnimation decides which one a character shows. All values come from ReplicatedStorage.Effects.Movement.
--
-- A pose is a list of numbers, so two poses can be mixed by mixing their numbers. Angles are in degrees.
-- Limb angles are measured against the world, not the torso: 0 hangs straight down, + is forward, - is back.

local LEG = 2 -- studs from the hip to the sole
local FOOT = 0.5 -- studs from the middle of the sole to its front and back edge
local STAND = 3 -- studs from the ground to the root of a standing character
local SAMPLES = 64 -- poses stored for one cycle
local HIP_SMOOTHING = 12 -- times the height of the hips is averaged with its neighbours
local TOE_OFF = 40 -- degrees the standing leg points back when it leaves the ground

local MovementPose = {}

-- Positions in a pose
MovementPose.LEAN = 1 -- torso forward
MovementPose.ROLL = 2 -- torso to the left
MovementPose.TWIST = 3 -- torso turned to the left
MovementPose.HIP = 4 -- studs from the ground to the hips
MovementPose.LEG_R = 5
MovementPose.LEG_L = 6
MovementPose.ARM_R = 7
MovementPose.ARM_L = 8
MovementPose.OUT_R = 9 -- arm away from the body
MovementPose.OUT_L = 10
MovementPose.POCKET = 11 -- 0: the left arm swings, 1: the left hand is in the trouser pocket
MovementPose.COUNT = 11

export type Pose = { number }
export type Gait = {
	speed: number, -- studs per second at which this cycle is shown pure
	stride: number, -- studs covered by one full cycle, which is two steps
	frames: { Pose }, -- SAMPLES + 1 poses; the last equals the first
}

local function number(settings: Instance, name: string, default: number): number
	local value = settings:GetAttribute(name)
	return if type(value) == "number" then value else default
end

-- How high the hips must be for a leg at this angle to stand on the ground
local function legHeight(angle: number): number
	local radians = math.rad(angle)
	return LEG * math.cos(radians) + FOOT * math.abs(math.sin(radians))
end

-- How far ahead of the hips a leg touches the ground. It rolls over the sole: first the heel, then the toes.
local function footReach(angle: number): number
	local radians = math.rad(angle)
	if angle >= 0 then
		return LEG * math.sin(radians) - FOOT * math.cos(radians)
	end
	return LEG * math.sin(radians) + FOOT * math.cos(radians) - 2 * FOOT
end

-- A smooth curve through the points that never swings past them, so a held pose stays held.
local function curve(times: { number }, values: { number }, t: number): number
	local count = #times
	local i = 1
	while i < count - 1 and t > times[i + 1] do
		i += 1
	end
	local function slope(k: number): number
		return (values[k + 1] - values[k]) / (times[k + 1] - times[k])
	end
	local function tangent(k: number): number
		if k == 1 then
			return slope(1)
		elseif k == count then
			return slope(count - 1)
		end
		local before, after = slope(k - 1), slope(k)
		return if before * after <= 0 then 0 else 2 * before * after / (before + after)
	end
	local width = times[i + 1] - times[i]
	local x = math.clamp((t - times[i]) / width, 0, 1)
	local x2, x3 = x * x, x * x * x
	return (2 * x3 - 3 * x2 + 1) * values[i]
		+ (x3 - 2 * x2 + x) * width * tangent(i)
		+ (3 * x2 - 2 * x3) * values[i + 1]
		+ (x3 - x2) * width * tangent(i + 1)
end

-- Builds one cycle. At phase 0 the right foot lands, at 0.5 the left foot.
function MovementPose.Bake(settings: Instance): Gait
	local legForward = number(settings, "LegForward", 45)
	local legBack = -number(settings, "LegBack", 95)
	local lean = number(settings, "Lean", 40)
	local leanUpright = number(settings, "LeanUpright", 20)
	local twist = number(settings, "Twist", 20)
	local armForward = number(settings, "ArmForward", 85)
	local armBack = number(settings, "ArmBack", 90)
	local armOut = number(settings, "ArmOut", 25)
	local bounce = number(settings, "Bounce", 0.4)
	local snap = math.max(number(settings, "Snap", 1.6), 0.01)
	local stride = math.max(number(settings, "StepLength", 6), 1) * 2
	local pocket = math.clamp(number(settings, "Pocket", 0), 0, 1)

	local landing = legForward * 0.65
	local toeOff = math.max(-TOE_OFF, legBack)
	local passing = 0.45 * (footReach(landing) - footReach(toeOff)) / stride -- the standing leg is upright here

	local function leanAt(phase: number): number
		-- One even wave per step. A short dip here looks like a stutter
		return lean - (lean - leanUpright) * (0.5 + 0.5 * math.cos(4 * math.pi * (phase - passing)))
	end
	-- The torso is moved forward a little when it leans, see Build
	local function hipAhead(phase: number): number
		return -0.4 * math.sin(math.rad(leanAt(phase)))
	end

	-- While the foot stands, the leg angle follows from the ground passing below, so the foot does not slide
	local planted = hipAhead(0) + footReach(landing)
	local function standingAngle(phase: number): number
		local wanted = planted - stride * phase - hipAhead(phase)
		local low, high = -89, 60
		for _ = 1, 24 do
			local middle = (low + high) / 2
			if footReach(middle) < wanted then
				low = middle
			else
				high = middle
			end
		end
		return (low + high) / 2
	end
	local stance = 0
	while stance < 0.48 and standingAngle(stance) > toeOff do
		stance += 0.002
	end

	-- The free leg: kicks up behind, swings forward in one even move, reaches out and comes back to the ground
	local kicked = math.min(stance + 0.16, 0.6)
	local times = { stance, kicked, 0.9, 1 }
	local values = { toeOff, legBack, legForward, landing }
	local function legAt(phase: number): number
		phase %= 1
		return if phase <= stance then standingAngle(phase) else curve(times, values, phase)
	end

	local function hipAt(phase: number): number
		phase %= 0.5
		if phase <= stance then
			return legHeight(standingAngle(phase))
		end
		local x = (phase - stance) / (0.5 - stance)
		local from, to = legHeight(toeOff), legHeight(landing)
		return from + (to - from) * x + 4 * bounce * x * (1 - x)
	end

	-- The hips rise and sink evenly, and never so low that a foot sinks into the ground
	local needed, hips = {}, {}
	for i = 0, SAMPLES - 1 do
		local phase = i / SAMPLES
		needed[i] = math.max(legHeight(legAt(phase)), legHeight(legAt(phase + 0.5)))
		hips[i] = math.max(hipAt(phase), needed[i])
	end
	for _ = 1, HIP_SMOOTHING do
		local before = table.clone(hips)
		for i = 0, SAMPLES - 1 do
			local average = (before[(i - 1) % SAMPLES] + 2 * before[i] + before[(i + 1) % SAMPLES]) / 4
			hips[i] = math.max(average, needed[i])
		end
	end

	local frames: { Pose } = table.create(SAMPLES + 1)
	for i = 0, SAMPLES do
		local phase = i / SAMPLES
		-- 1 while the right arm is in front, -1 while it is behind. A higher Snap holds both ends longer
		local swing = math.tanh(snap * math.sin(2 * math.pi * (phase - passing))) / math.tanh(snap)
		local function arm(side: number): number
			return if side > 0 then side * armForward else side * armBack
		end
		frames[i + 1] = {
			leanAt(phase),
			-3 * math.cos(2 * math.pi * (phase - passing)),
			twist * swing,
			hips[i % SAMPLES],
			legAt(phase),
			legAt(phase + 0.5),
			arm(swing),
			arm(-swing),
			4 + armOut * math.max(-swing, 0),
			4 + armOut * math.max(swing, 0),
			pocket,
		}
	end
	return { speed = number(settings, "Speed", 24), stride = stride, frames = frames }
end

-- Writes the pose of a cycle at a phase from 0 to 1 into out
function MovementPose.Sample(gait: Gait, phase: number, out: Pose)
	local position = phase % 1 * SAMPLES
	local index = math.floor(position)
	local alpha = position - index
	local from, to = gait.frames[index + 1], gait.frames[index + 2] or gait.frames[1]
	for k = 1, MovementPose.COUNT do
		out[k] = from[k] + (to[k] - from[k]) * alpha
	end
end

-- Moves out towards another pose
function MovementPose.Mix(out: Pose, other: Pose, alpha: number)
	for k = 1, MovementPose.COUNT do
		out[k] += (other[k] - out[k]) * alpha
	end
end

-- The same pose with left and right swapped. The pocket stays the left one
function MovementPose.Mirror(pose: Pose): Pose
	return { pose[1], -pose[2], -pose[3], pose[4], pose[6], pose[5], pose[8], pose[7], pose[10], pose[9], pose[11] }
end

-- Poses of the stop, with the right leg in front
function MovementPose.Stop(settings: Instance): (Pose, Pose)
	local front, back = number(settings, "LegForward", 38), -number(settings, "LegBack", 48)
	local arm = number(settings, "ArmSwing", 45)
	local lean = -number(settings, "LeanBack", 15)
	local brake = { lean, 3, -14, 0, front, back, -arm, arm, 22, 12, 0 }
	local settle = { 6, 0, -5, 0, front * 0.4, back * 0.3, -arm * 0.2, arm * 0.25, 10, 8, 0 }
	return brake, settle
end

-- Poses of the jump with the right leg in front first: going up, coming down, and the crouch of the landing
function MovementPose.Jump(settings: Instance): (Pose, Pose, Pose)
	local front, back = number(settings, "LegForward", 52), -number(settings, "LegBack", 58)
	local armUp = number(settings, "ArmUp", 135)
	local lean = number(settings, "Lean", 36)
	local crouch = number(settings, "LandCrouch", 65)
	local spread = number(settings, "ArmSpread", 0.6) -- how far the arms are away from the body: 0 close, 1 wide
	local rise = { lean, 0, 12, LEG, front, back, -35, armUp, 32 * spread, 14 * spread, 0 }
	local fall = { 4, -8, -14, LEG, -12, 36, armUp * 0.78, -35, 18 * spread, 45 * spread, 0 }
	local land = { 34, 0, 6, 0, crouch * 0.75, -crouch * 1.15, 15, 35, 28 * spread, 24 * spread, 0 }
	return rise, fall, land
end

export type Direction = {
	angle: number, -- radians from where the character faces to where it moves; + is left
	turn: number, -- radians the hips turn towards that
	head: number, -- share of the torso's lean, roll and twist the head follows: 0 stays level, 1 is fixed to the torso
	pocket: CFrame, -- the left arm from the torso while its hand is in the pocket, see Pocket
	pocketSwing: number, -- share of the normal arm swing the left arm keeps while its hand is in the pocket
	pocketPivot: number, -- studs from the finger tips to the point that arm turns around: 0 the finger tips, 1.5 the shoulder
}

local HIP_R, HIP_L = CFrame.new(0.5, -1, 0), CFrame.new(-0.5, -1, 0)
local SHOULDER_R, SHOULDER_L = Vector3.new(1.5, 0.5, 0), Vector3.new(-1.5, 0.5, 0)
local NECK = Vector3.new(0, 1, 0)
local LEG_CENTRE, ARM_CENTRE, HEAD_CENTRE = CFrame.new(0, -1, 0), CFrame.new(0, -0.5, 0), CFrame.new(0, 0.5, 0)

-- Where the left arm is, seen from the torso, while its hand is in the pocket: it points from the shoulder to the pocket
function MovementPose.Pocket(settings: Instance): CFrame
	local tips = Vector3.new(-number(settings, "Side", 0.72), -number(settings, "Down", 0.82), number(settings, "Back", 0.32))
	local shoulder = SHOULDER_L + Vector3.new(0, 0, number(settings, "ShoulderBack", 0.1))
	local up = (shoulder - tips).Unit
	return CFrame.fromMatrix(tips + up, up:Cross(Vector3.zAxis).Unit, up)
end

-- Turns a pose into CFrames relative to the HumanoidRootPart: torso, head, left arm, right arm, left leg, right leg.
-- isGrounded keeps the lower foot from sinking into the ground.
function MovementPose.Build(pose: Pose, direction: Direction, isGrounded: boolean): (CFrame, CFrame, CFrame, CFrame, CFrame, CFrame)
	local ahead = math.cos(direction.angle) -- 1 forward, 0 sideways, -1 backwards
	local side = math.max(ahead, 0)
	local lean = pose[1] * (0.45 + (if ahead > 0 then 0.55 else 0.2) * ahead)
	-- Kicking up high behind only looks right when running forward
	local kick = 0.35 + (if ahead > 0 then 0.65 else 0.25) * ahead
	local legR, legL = pose[5], pose[6]
	if legR < -TOE_OFF then
		legR = -TOE_OFF + (legR + TOE_OFF) * kick
	end
	if legL < -TOE_OFF then
		legL = -TOE_OFF + (legL + TOE_OFF) * kick
	end
	local arms = 0.6 + 0.4 * side

	local hip = pose[4]
	if isGrounded then
		hip = math.max(hip, legHeight(legR), legHeight(legL))
	end

	local along = CFrame.Angles(0, direction.angle, 0)
	local back = CFrame.Angles(0, -direction.angle, 0)
	local leanRadians = math.rad(lean)
	local torsoTurn = direction.turn * 0.5
	local position = along * Vector3.new(0, hip + math.cos(leanRadians) - STAND, -0.6 * math.sin(leanRadians))
	local torso = CFrame.new(position)
		* along
		* CFrame.Angles(-leanRadians, 0, 0)
		* back
		* CFrame.Angles(0, torsoTurn, math.rad(pose[2]))
		* CFrame.Angles(0, math.rad(pose[3]), 0)

	local legTurn = CFrame.Angles(0, direction.turn * 0.9, 0)
	local function leg(hipOffset: CFrame, angle: number): CFrame
		return CFrame.new((torso * hipOffset).Position) * along * CFrame.Angles(math.rad(angle), 0, 0) * back * legTurn * LEG_CENTRE
	end
	local armTurn = CFrame.Angles(0, torsoTurn + math.rad(pose[3] * 0.4), 0)
	local function arm(shoulder: Vector3, angle: number, out: number): CFrame
		return CFrame.new(torso * shoulder) * armTurn * CFrame.Angles(math.rad(angle * arms), 0, 0) * CFrame.Angles(0, 0, math.rad(out)) * ARM_CENTRE
	end

	-- The head looks ahead but moves along with the torso. If it stays level, it seems to float above the body
	local sway = along
		* CFrame.Angles(-leanRadians, 0, 0)
		* back
		* CFrame.Angles(0, 0, math.rad(pose[2]))
		* CFrame.Angles(0, math.rad(pose[3]), 0)
	local head = CFrame.new(torso * NECK)
		* CFrame.Angles(0, torsoTurn * 0.15, 0)
		* CFrame.identity:Lerp(sway, direction.head)
		* HEAD_CENTRE

	-- The pocket is part of the body, so this arm moves with the torso and only swings a little
	local armL = arm(SHOULDER_L, pose[8], -pose[10])
	if pose[11] > 0 then
		local pivot = CFrame.new(direction.pocket * Vector3.new(0, direction.pocketPivot - 1, 0))
		local swing = CFrame.Angles(math.rad(pose[8] * arms * direction.pocketSwing), 0, 0)
		armL = armL:Lerp(torso * pivot * swing * pivot:Inverse() * direction.pocket, pose[11])
	end

	return torso, head, armL, arm(SHOULDER_R, pose[7], pose[9]), leg(HIP_L, legL), leg(HIP_R, legR)
end

return MovementPose
