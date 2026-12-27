--!strict
-- Decides whether a dash is allowed and runs the punch of the forward dash.
-- The player's own client moves the character (see ReplicatedStorage.Client.DashInput); it only sends a direction.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CombatConfig = require(ReplicatedStorage.Shared.CombatConfig)
local PassThrough = require(ReplicatedStorage.Shared.PassThrough)
local AttackPose = require(ServerScriptService.Combat.AttackPose)
local Block = require(ServerScriptService.Combat.Block)
local Counter = require(ServerScriptService.Combat.Counter)
local EscapeCooldown = require(ServerScriptService.Combat.EscapeCooldown)
local HealthService = require(ServerScriptService.Combat.HealthService)
local Hitbox = require(ServerScriptService.Combat.Hitbox)
local Knockback = require(ServerScriptService.Combat.Knockback)
local LightningMode = require(ServerScriptService.Combat.Skills.LightningMode)
local Ragdoll = require(ServerScriptService.Combat.Ragdoll)
local Stun = require(ServerScriptService.Combat.Stun)

local config = CombatConfig.Dash
local modeConfig = CombatConfig.Skills.LightningMode
local dashRemote = ReplicatedStorage.Remotes.Dash :: RemoteEvent
local escapeRemote = ReplicatedStorage.Remotes.EscapeDash :: RemoteEvent
local backhandRemote = ReplicatedStorage.Remotes.Backhand :: RemoteEvent

type DashState = {
	mainReadyAt: number, -- when forward and back are ready again (they share one cooldown)
	sideReadyAt: number, -- when left and right are ready again
	dashId: number, -- counts dashes, so an old dash never ends a newer one
	hasBackhand: boolean, -- the last forward dash was in lightning mode and its backhand was not shown yet
}

local CATCH_UP_TIME = 0.3 -- seconds a lightning dash may stay invisible after its end, until the server sees where it ended
local CATCH_UP_DISTANCE = 6 -- studs between the reported and the seen position that count as caught up

local states: { [Player]: DashState } = {}

local function getState(player: Player): DashState
	local state = states[player]
	if not state then
		state = { mainReadyAt = 0, sideReadyAt = 0, dashId = 0, hasBackhand = false }
		states[player] = state
	end
	return state
end

local function isDirection(value: unknown): boolean
	return value == "Forward" or value == "Back" or value == "Left" or value == "Right"
end

-- Returns the character's root only while it can act: alive, not stunned, not knocked down and not using a skill.
local function getActiveRoot(character: Model): BasePart?
	if not character:IsDescendantOf(workspace) or Stun.IsStunned(character) or Ragdoll.IsDown(character) then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or character:GetAttribute("UsingSkill") then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function flatten(vector: Vector3): Vector3
	return vector * Vector3.new(1, 0, 1)
end

-- Remembers who stands close when the dash starts, and in which direction.
local function getCloseTargets(character: Model): { [Model]: Vector3 }
	local close: { [Model]: Vector3 } = {}
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	for _, part in workspace:GetPartBoundsInRadius(root.Position, config.CloseDistance, params) do
		local other = part:FindFirstAncestorOfClass("Model")
		local otherRoot = other and other:FindFirstChild("HumanoidRootPart") :: BasePart?
		if other and otherRoot and other:FindFirstChildOfClass("Humanoid") then
			local offset = flatten(otherRoot.Position - root.Position)
			if offset.Magnitude <= config.CloseDistance then
				close[other] = offset
			end
		end
	end
	return close
end

-- Checks the box in front of the attacker from ForwardHitDelay until it touches someone or the dash is over.
-- An attacker who touched nobody, or hit a block, is stunned, so the opponent can punish the miss.
-- speed: how many times faster than normal this dash is.
local dashImpact=game:GetService("ReplicatedStorage"):WaitForChild("DashPunchImpact") :: RemoteEvent
local function runForwardPunch(character: Model, state: DashState, dashId: number, startedAt: number, speed: number)
	local close = getCloseTargets(character)

	-- True for a target that was close at the start and that the attacker has not got past
	local function isBlocking(target: Model, origin: CFrame): boolean
		local startOffset = close[target]
		local targetRoot = target:FindFirstChild("HumanoidRootPart") :: BasePart?
		return startOffset ~= nil and targetRoot ~= nil and startOffset:Dot(targetRoot.Position - origin.Position) > 0
	end

	local function accept(target: Model, origin: CFrame): boolean
		if close[target] then
			-- Never locked on to, so touching the box is enough
			return not isBlocking(target, origin) or os.clock() - startedAt >= config.LaunchDelay / speed
		end
		-- Only a target in the middle of the path counts, not one whose arm brushes the box
		local targetRoot = target:FindFirstChild("HumanoidRootPart") :: BasePart?
		return targetRoot ~= nil and math.abs(origin:PointToObjectSpace(targetRoot.Position).X) <= config.CatchSide
	end

	task.wait(config.ForwardHitDelay / speed)

	local offset = CFrame.new(0, 0, -config.HitboxDistance)
	local endsAt = startedAt + config.Forward.Duration / speed + config.ForwardHitGrace
	-- Being hit, dying or a newer dash cancels the punch
	local targets, origin = Hitbox.Follow(character, offset, config.HitboxSize, endsAt, function(attacker: Model): BasePart?
		return if state.dashId == dashId then getActiveRoot(attacker) else nil
	end, accept)
	if Counter.Check(targets, character, config.ForwardCounterable) then
		return
	end

	local damage = config.ForwardDamage * LightningMode.GetPunchMultiplier(character)
	local wasBlocked, hasHit = false, false
	for _, target in targets do
		if origin and Block.Check(target, character, origin.Position) then
			wasBlocked = true
			continue
		end
		if LightningMode.TryDodge(target, character) then
			continue
		end
		local dealt = HealthService.ApplyDamage(target, damage)
		if dealt > 0 then
			hasHit = true
			local recoil = game:GetService("ReplicatedStorage"):WaitForChild("TGBPunchRecoil") :: RemoteEvent
			recoil:FireAllClients(target, character)
			dashImpact:FireAllClients(target)
			EscapeCooldown.CountHit(target, character)
		end
		if dealt > 0 and origin and not Ragdoll.IsGettingUp(target) then
			if isBlocking(target, origin) then
				Knockback.Launch(target, flatten(origin.LookVector).Unit)
			else
				Stun.Apply(target, config.ForwardHitStun)
			end
		end
	end
	if hasHit then
		character:SetAttribute("ForwardImpactAt", workspace:GetServerTimeNow())
		LightningMode.CountPunch(character)
	end
	-- An attacker who was hit or killed during the dash did not miss: the dash was interrupted
	if wasBlocked or (#targets == 0 and getActiveRoot(character)) then
		Stun.Apply(character, config.ForwardMissStun)
	end
end

-- A side or back dash of the lightning mode: farther, faster, invisible and it cannot be hit. Without the normal cooldown.
local function runLightningDash(player: Player, character: Model, direction: string)
	if direction == "Forward" or not LightningMode.TakeDash(character) then
		return
	end
	local state = getState(player)
	state.dashId += 1
	local dashId = state.dashId
	local normal = (config :: any)[direction]
	local distance = normal.Distance * modeConfig.DashDistanceMultiplier
	local duration = normal.Duration * modeConfig.DashDistanceMultiplier / modeConfig.DashSpeedMultiplier
	character:SetAttribute("Dashing", direction)
	character:SetAttribute("Vanished", true)
	AttackPose.Open(player, duration + config.PoseTail + config.CooldownGrace, distance + CATCH_UP_DISTANCE)
	task.wait(duration)
	if state.dashId ~= dashId then
		return
	end
	character:SetAttribute("Dashing", nil)

	-- The server sees the body arrive late. Until then it would reappear, and could be hit, where the dash started
	local giveUpAt = os.clock() + CATCH_UP_TIME
	while state.dashId == dashId and os.clock() < giveUpAt do
		local pose = AttackPose.Get(character)
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root or (pose and (pose.Position - root.Position).Magnitude <= CATCH_UP_DISTANCE) then
			break
		end
		task.wait()
	end
	if state.dashId == dashId then
		character:SetAttribute("Vanished", nil)
	end
end

dashRemote.OnServerEvent:Connect(function(player: Player, direction: unknown, isLightning: unknown)
	if not isDirection(direction) then
		return
	end
	local character = player.Character
	if not character or not getActiveRoot(character) or Block.IsBlocking(character) then
		return
	end
	-- A forward dash must end first, so another dash cannot be used to skip the stun of a miss
	if character:GetAttribute("Dashing") == "Forward" then
		return
	end
	if isLightning == true and direction ~= "Forward" then
		runLightningDash(player, character, direction :: string)
		return
	end

	local state = getState(player)

	-- The grace covers uneven network delay, because the client counts its own cooldown
	local now = os.clock()
	local isSide = direction == "Left" or direction == "Right"
	local readyAt = if isSide then state.sideReadyAt else state.mainReadyAt
	if readyAt - now > config.CooldownGrace then
		return
	end
	-- Counted from readyAt when early, so the grace cannot add up over many dashes
	local startedAt = math.max(now, readyAt)
	if isSide then
		state.sideReadyAt = startedAt + config.SideCooldown
	else
		state.mainReadyAt = startedAt + config.MainCooldown
	end

	state.dashId += 1
	local dashId = state.dashId
	-- In lightning mode the forward dash is faster. It also looks hidden until its hit, but it can be hit as always.
	-- The client has to agree, because it moves the character and may not know yet that the mode is on
	state.hasBackhand = direction == "Forward" and isLightning == true and LightningMode.IsActive(character)
	local speed = if state.hasBackhand then modeConfig.ForwardDashSpeedMultiplier else 1
	character:SetAttribute("LightningForward", if state.hasBackhand then "Hidden" else nil)
	character:SetAttribute("Dashing", direction)
	character:SetAttribute("Vanished", nil) -- a lightning dash may still be ending
	-- The server sees a faster dash farther behind
	local maxError = config.PoseMaxError * speed
	AttackPose.Open(player, (config :: any)[direction].Duration + config.PoseTail + config.CooldownGrace, maxError)
	if direction == "Forward" then
		local endPassThrough = PassThrough.Start(character, config.Forward.Distance)
		runForwardPunch(character, state, dashId, now, speed)
		endPassThrough()
	else
		task.wait((config :: any)[direction].Duration)
	end
	if state.dashId == dashId then
		character:SetAttribute("Dashing", nil)
		character:SetAttribute("LightningForward", nil)
	end
end)

-- The body of this player comes back at the end of a forward dash in lightning mode. Looks only: shows it to the others.
backhandRemote.OnServerEvent:Connect(function(player: Player)
	local state = getState(player)
	local character = player.Character
	if not state.hasBackhand or not character then
		return
	end
	state.hasBackhand = false
	if character:GetAttribute("LightningForward") then
		character:SetAttribute("LightningForward", "Shown")
	end
	for _, other in Players:GetPlayers() do
		if other ~= player then
			backhandRemote:FireClient(other, character)
		end
	end
end)

-- The escape dash: only while lying knocked down. It never punches and does not use the normal dash cooldowns.
escapeRemote.OnServerEvent:Connect(function(player: Player, direction: unknown)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not isDirection(direction) or not character or not humanoid or humanoid.Health <= 0 then
		return
	end
	if not character:IsDescendantOf(workspace) or not Ragdoll.IsDown(character) or not EscapeCooldown.TryStart(player) then
		return
	end

	local state = getState(player)
	state.dashId += 1
	local dashId = state.dashId
	local duration = (config :: any)[direction].Duration
	-- Set before getting up, so a held block button does not raise the block first
	character:SetAttribute("Dashing", "Escape")
	character:SetAttribute("Vanished", nil)
	character:SetAttribute("LightningForward", nil)
	Knockback.Recover(character)
	AttackPose.Open(player, duration + config.PoseTail + config.CooldownGrace)
	-- The client moves the character once it sees itself standing
	escapeRemote:FireClient(player, direction)
	task.wait(duration)
	if state.dashId == dashId then
		character:SetAttribute("Dashing", nil)
	end
end)

Players.PlayerRemoving:Connect(function(player)
	states[player] = nil
end)
