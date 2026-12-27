local rgb = Color3.fromRGB

-- Рецепты: пара родителей -> гибрид. Порядок родителей не важен.
local recipes = {
	{ "Blob", "ElectricFrog", "ElectricBlob" },
	{ "ShadowCat", "CrystalBeast", "CrystalShadow" },
	{ "LavaCreature", "PlasmaBeast", "MagmaPlasma" },
	{ "MiniSlime", "CyberSlime", "SlimeKing" },
	{ "Shroomie", "ToxicMonster", "ToxicShroom" },
	{ "FrostFox", "InkSquid", "GlacierKraken" },
	{ "TinyBug", "SnailBot", "BugByte" },
	{ "LabBat", "Eyeball", "NightWatcher" },
	{ "MagnetCrab", "ClockworkOwl", "MechaCrab" },
	{ "GoldenSpecimen", "ThunderDrake", "GoldenDrake" },
	{ "VoidMonster", "GalaxyCreature", "CosmicHorror" },
	{ "AncientEntity", "PhoenixPrime", "Singularity" },
}

-- Мутации-«черты»: накладываются на любое существо, умножают доход и меняют вид.
local traits = {
	Toxic = { name = "Toxic", order = 1, rarity = "Uncommon", mult = 1.5, weight = 50, color = rgb(120, 255, 60) },
	Frozen = { name = "Frozen", order = 2, rarity = "Rare", mult = 2, weight = 28, color = rgb(130, 225, 255) },
	Golden = { name = "Golden", order = 3, rarity = "Epic", mult = 3, weight = 14, color = rgb(255, 200, 40) },
	Rainbow = { name = "Rainbow", order = 4, rarity = "Legendary", mult = 5, weight = 6, color = rgb(255, 90, 200) },
	Void = { name = "Void", order = 5, rarity = "Mythical", mult = 10, weight = 2, color = rgb(130, 50, 255) },
}

local traitOrder = { "Toxic", "Frozen", "Golden", "Rainbow", "Void" }

local lookup: { [string]: string } = {}
for _, r in recipes do
	lookup[r[1] .. "+" .. r[2]] = r[3]
	lookup[r[2] .. "+" .. r[1]] = r[3]
end

local Mutations = { recipes = recipes, traits = traits, traitOrder = traitOrder }

function Mutations.recipeFor(a: string, b: string): string?
	return lookup[a .. "+" .. b]
end

return Mutations
