--!strict
-- The only place that changes WalkSpeed during combat. Server only.
-- Effects set a multiplier under their own name; all active multipliers are combined.

type SpeedState = {
	base: number, -- WalkSpeed before the first effect
	multipliers: { [string]: number },
}

local states: { [Humanoid]: SpeedState } = {}

local MoveSpeed = {}

-- Pass nil to end the effect. When the last effect ends, the original WalkSpeed returns.
function MoveSpeed.Set(humanoid: Humanoid, effect: string, multiplier: number?)
	local state = states[humanoid]
	if not state then
		if not multiplier then
			return
		end
		state = { base = humanoid.WalkSpeed, multipliers = {} }
		states[humanoid] = state
	end

	state.multipliers[effect] = multiplier :: any
	local speed = state.base
	for _, value in state.multipliers do
		speed *= value
	end
	humanoid.WalkSpeed = speed

	if next(state.multipliers) == nil then
		states[humanoid] = nil
	end
end

return MoveSpeed
