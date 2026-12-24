--!strict
-- Starts skills. Clients only send which slot they pressed; permission, cooldown and hits are decided on the server.
-- Each skill is a ModuleScript in ServerScriptService.Combat.Skills with one function:
--   Run(character: Model, defer: (() -> ()) -> ())
-- It returns when the user may act again. Functions given to defer always run after it, also after an error.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local CharacterKits = require(ReplicatedStorage.Shared.CharacterKits)
local CombatConfig = require(ReplicatedStorage.Shared.CombatConfig)
local Block = require(ServerScriptService.Combat.Block)
local Ragdoll = require(ServerScriptService.Combat.Ragdoll)
local Stun = require(ServerScriptService.Combat.Stun)

local config = CombatConfig.Skills
local modules = ServerScriptService.Combat.Skills
local skillRemote = ReplicatedStorage.Remotes.Skill :: RemoteEvent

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

local function run(character: Model, skillId: string)
	local deferred: { () -> () } = {}
	character:SetAttribute("UsingSkill", skillId)
	local ok, err = xpcall(function()
		local skill = require(modules:FindFirstChild(skillId)) :: any
		skill.Run(character, function(callback: () -> ())
			table.insert(deferred, callback)
		end)
	end, debug.traceback)
	if not ok then
		warn(`[SkillServer] {skillId} failed: {err}`)
	end
	for index = #deferred, 1, -1 do
		task.spawn(deferred[index])
	end
	character:SetAttribute("UsingSkill", nil)
end

skillRemote.OnServerEvent:Connect(function(player: Player, slot: unknown)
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
	readyAt[skill.Id] = now + cooldown
	player:SetAttribute(`Skill{slot}ReadyAt`, Workspace:GetServerTimeNow() + cooldown) -- for the HUD

	run(character, skill.Id)
end)

Players.PlayerRemoving:Connect(function(player)
	cooldowns[player] = nil
	isWaiting[player] = nil
end)
