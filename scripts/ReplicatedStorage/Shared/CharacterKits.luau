--!strict
-- Which skill each playable character has in each slot. The numbers of a skill are in CombatConfig.Skills.<id>,
-- its server code is ServerScriptService.Combat.Skills.<id>.

export type Skill = {
	Id: string,
	DisplayName: string, -- shown on the combat HUD
}
export type Kit = { [string]: Skill } -- slot "1" to "4" or "R"

local KITS: { [string]: Kit } = {
	Tesla = {
		["1"] = { Id = "ShockGrab", DisplayName = "Shock Grab" },
		["2"] = { Id = "VoltRush", DisplayName = "Volt Rush" },
		["3"] = { Id = "StormField", DisplayName = "Storm Field" },
		["4"] = { Id = "VoltCounter", DisplayName = "Volt Counter" },
		["R"] = { Id = "LightningMode", DisplayName = "Lightning" },
	},
}

local CharacterKits = {}

-- There is no character selection yet, so every player has Tesla's skills.
function CharacterKits.GetKit(_player: Player): Kit
	return KITS.Tesla
end

return CharacterKits
