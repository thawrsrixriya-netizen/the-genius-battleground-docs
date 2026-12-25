--!strict
-- Counter stances: a character in one turns an attack against itself into its own attack on the attacker. Server only.
-- Every attack must call Counter.Check once with all its targets, before Block.Check and before any damage.
-- Which attacks can be countered is set in CombatConfig: Punch.Counterable, Dash.ForwardCounterable and Skills.<Id>.Counterable.

local Workspace = game:GetService("Workspace")

local stances: { [Model]: (attacker: Model) -> () } = {}

local Counter = {}

-- Puts the character in a stance. onCounter runs at most once, at the moment of the hit, and must not wait: when it returns,
-- the attacker must be held and the character must be safe from other attacks. Returns a function that ends the stance.
function Counter.Start(character: Model, onCounter: (attacker: Model) -> ()): () -> ()
	stances[character] = onCounter
	return function()
		if stances[character] == onCounter then
			stances[character] = nil
		end
	end
end

-- Someone who is held by a skill, invisible or protected cannot be caught. Their attack is stopped all the same.
local function canCatch(attacker: Model): boolean
	local humanoid = attacker:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil
		and humanoid.Health > 0
		and attacker:IsDescendantOf(Workspace)
		and attacker:FindFirstChild("HumanoidRootPart") ~= nil
		and not attacker:GetAttribute("Grabbed")
		and not attacker:GetAttribute("Vanished")
		and not attacker:FindFirstChildOfClass("ForceField")
end

-- Returns true when one of the targets counters the attack: then the whole attack must end at once, for every target, without
-- damage, stun or knockback. isCounterable is the setting of the attack; nil counts as false.
-- endAttack runs before the attacker is caught, for an attack that makes its attacker invisible.
function Counter.Check(targets: { Model }, attacker: Model, isCounterable: boolean?, endAttack: (() -> ())?): boolean
	if not isCounterable then
		return false
	end
	for _, target in targets do
		local onCounter = stances[target]
		-- A ForceField (spawn protection) already stops the hit
		if onCounter and target ~= attacker and not target:FindFirstChildOfClass("ForceField") then
			if endAttack then
				endAttack()
			end
			if canCatch(attacker) then
				stances[target] = nil
				onCounter(attacker)
			end
			return true
		end
	end
	return false
end

return Counter
