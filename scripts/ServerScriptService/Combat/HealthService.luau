--!strict
-- Single entry point for dealing damage to any character (players and dummies). Server only.
-- Decimal amounts are kept exactly as given; nothing is rounded to whole numbers.

local HealthService = {}

-- Damages the character and returns the health actually removed (0 if nothing happened).
-- Uses Humanoid:TakeDamage, so a ForceField (spawn protection) blocks the damage.
function HealthService.ApplyDamage(character: Model, amount: number): number
	-- amount ~= amount catches NaN
	if amount ~= amount or amount <= 0 or amount == math.huge then
		return 0
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return 0
	end

	local before = humanoid.Health
	humanoid:TakeDamage(amount)
	return before - math.max(humanoid.Health, 0)
end

return HealthService
