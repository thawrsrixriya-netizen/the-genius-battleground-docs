--!strict
-- The only place that changes WalkSpeed during combat. Server only.
-- Effects set a multiplier under their own name; all active multipliers are combined.
-- Multipliers above 1 (running) do not count while a slowdown is active, so a slowdown is always a share of the normal speed.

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
	local slow, boost = 1, 1
	for _, value in state.multipliers do
		if value < 1 then
			slow *= value
		else
			boost *= value
		end
	end
	humanoid.WalkSpeed = state.base * (if slow < 1 then slow else boost)

	if next(state.multipliers) == nil then
		states[humanoid] = nil
	end
end

return MoveSpeed
