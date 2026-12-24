--!strict
-- Stops a character from moving, jumping and attacking for a short time. Server only.
-- Attack scripts must check Stun.IsStunned before and during an attack.

local ServerScriptService = game:GetService("ServerScriptService")

local MoveSpeed = require(ServerScriptService.Combat.MoveSpeed)

type StunState = {
	endsAt: number,
	jumpPower: number,
	jumpHeight: number,
}

local states: { [Humanoid]: StunState } = {}

local Stun = {}

function Stun.IsStunned(character: Model): boolean
	return character:GetAttribute("Stunned") == true
end

-- A new stun never shortens one that is already running. Does nothing to a character with the attribute SuperArmor.
function Stun.Apply(character: Model, duration: number)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or character:GetAttribute("SuperArmor") then
		return
	end

	local endsAt = os.clock() + duration
	local current = states[humanoid]
	if current then
		current.endsAt = math.max(current.endsAt, endsAt)
		return
	end

	local state: StunState = {
		endsAt = endsAt,
		jumpPower = humanoid.JumpPower,
		jumpHeight = humanoid.JumpHeight,
	}
	states[humanoid] = state
	MoveSpeed.Set(humanoid, "Stun", 0)
	humanoid.JumpPower = 0
	humanoid.JumpHeight = 0
	character:SetAttribute("Stunned", true)

	task.spawn(function()
		while os.clock() < state.endsAt do
			task.wait(state.endsAt - os.clock())
		end
		-- Stun.Clear may have ended it already
		if states[humanoid] == state then
			Stun.Clear(character)
		end
	end)
end

-- Ends a running stun at once.
function Stun.Clear(character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local state = humanoid and states[humanoid]
	if not humanoid or not state then
		return
	end
	states[humanoid] = nil
	MoveSpeed.Set(humanoid, "Stun", nil)
	humanoid.JumpPower = state.jumpPower
	humanoid.JumpHeight = state.jumpHeight
	character:SetAttribute("Stunned", nil)
end

return Stun
