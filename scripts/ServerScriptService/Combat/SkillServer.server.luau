--!strict
-- Starts skills. Clients only send which slot they pressed; permission, cooldown and hits are decided on the server.
-- Each skill is a ModuleScript in ServerScriptService.Combat.Skills with one function:
--   Run(character: Model, defer: (() -> ()) -> (), context: Context)
-- It returns when the user may act again. Functions given to defer always run after it, also after an error.
-- The cooldown starts at the press. A skill with StartsOwnCooldown = true calls context.StartCooldown itself, once.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local CharacterKits = require(ReplicatedStorage.Shared.CharacterKits)
local CombatConfig = require(ReplicatedStorage.Shared.CombatConfig)
local Block = require(ServerScriptService.Combat.Block)
local LightningMode = require(ServerScriptService.Combat.Skills.LightningMode)
local Ragdoll = require(ServerScriptService.Combat.Ragdoll)
local Stun = require(ServerScriptService.Combat.Stun)

local config = CombatConfig.Skills
local modules = ServerScriptService.Combat.Skills
local skillRemote = ReplicatedStorage.Remotes.Skill :: RemoteEvent

export type Context = {
	DamageMultiplier: number, -- multiply all damage of the skill by this
	Heading: Vector3?, -- horizontal unit vector while the player holds back, for skills that can go backward
	StartCooldown: () -> (),
	SetActiveFor: (seconds: number?) -> (), -- shows on the HUD that the skill stays on for this long; nil: not any more
}

local cooldowns: { [Player]: { [string]: number } } = {} -- skill id to the os.clock() time it is ready again
local isWaiting: { [Player]: boolean } = {} -- a press is waiting for a punch or dash to end

local function canAct(character: Model?): boolean
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return character ~= nil
		and humanoid ~= nil
		and humanoid.Health > 0
		and character:IsDescendantOf(Workspace)
		and character:FindFirstChild("HumanoidRootPart") ~= nil
		and not Stun.IsStunned(character)
		and not Ragdoll.IsDown(character)
		and not Block.IsBlocking(character)
		and character:GetAttribute("UsingSkill") == nil
end

local function isAttackingOrDashing(character: Model): boolean
	return character:GetAttribute("Punching") ~= nil or character:GetAttribute("Dashing") ~= nil
end

local function run(character: Model, skillId: string, context: Context): boolean
	local deferred: { () -> () } = {}
	character:SetAttribute("UsingSkill", skillId)
	local ok, err = xpcall(function()
		local skill = require(modules:FindFirstChild(skillId)) :: any
		skill.Run(character, function(callback: () -> ())
			table.insert(deferred, callback)
		end, context)
	end, debug.traceback)
	if not ok then
		warn(`[SkillServer] {skillId} failed: {err}`)
	end
	for index = #deferred, 1, -1 do
		task.spawn(deferred[index])
	end
	character:SetAttribute("UsingSkill", nil)
	return ok
end

-- Returns the direction sent by the client as a horizontal unit vector, or nil when there is none or it is not usable.
local function readHeading(value: unknown): Vector3?
	if typeof(value) ~= "Vector3" then
		return nil
	end
	local flat = value * Vector3.new(1, 0, 1)
	-- Also rejects NaN and infinity
	return if flat.Magnitude > 0.01 and flat.Magnitude < 10 then flat.Unit else nil
end

skillRemote.OnServerEvent:Connect(function(player: Player, slot: unknown, heading: unknown)
	if type(slot) ~= "string" or isWaiting[player] then
		return
	end
	local skill = CharacterKits.GetKit(player)[slot]
	local character = player.Character
	if not skill or not character then
		return
	end

	local waitUntil = os.clock() + config.BufferTime
	isWaiting[player] = true
	while isAttackingOrDashing(character) and os.clock() < waitUntil do
		task.wait()
	end
	isWaiting[player] = nil
	if player.Parent ~= Players or not canAct(character) or isAttackingOrDashing(character) then
		return
	end

	local readyAt = cooldowns[player]
	if not readyAt then
		readyAt = {}
		cooldowns[player] = readyAt
	end
	local now = os.clock()
	if now < (readyAt[skill.Id] or 0) then
		return
	end
	local cooldown = (config :: any)[skill.Id].Cooldown :: number
	local function startCooldown()
		readyAt[skill.Id] = os.clock() + cooldown
		player:SetAttribute(`Skill{slot}ReadyAt`, Workspace:GetServerTimeNow() + cooldown) -- for the HUD
	end
	local startsOwnCooldown = (require(modules:FindFirstChild(skill.Id)) :: any).StartsOwnCooldown == true
	if startsOwnCooldown then
		readyAt[skill.Id] = math.huge -- not again until the skill starts its cooldown
	else
		startCooldown()
	end

	local ok = run(character, skill.Id, {
		DamageMultiplier = LightningMode.TakeSkillMultiplier(character), -- also ends the mode
		Heading = readHeading(heading),
		StartCooldown = startCooldown,
		SetActiveFor = function(seconds: number?)
			player:SetAttribute(`Skill{slot}ActiveUntil`, if seconds then Workspace:GetServerTimeNow() + seconds else nil)
		end,
	})
	if not ok and startsOwnCooldown then
		startCooldown()
	end
end)

Players.PlayerRemoving:Connect(function(player)
	cooldowns[player] = nil
	isWaiting[player] = nil
end)
