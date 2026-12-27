local rgb = Color3.fromRGB

-- pool: { id существа, вес }. Удача усиливает веса редких существ (см. Formulas.eggOdds).
local eggs = {
	{
		id = "Basic", name = "Basic Egg", price = 300, color = rgb(255, 225, 245), spots = rgb(120, 200, 255),
		pool = { { "Blob", 30 }, { "MiniSlime", 26 }, { "TinyBug", 18 }, { "Eyeball", 12 }, { "Sproutling", 8 }, { "JellyFloater", 4 }, { "ShadowCat", 2 } },
	},
	{
		id = "Rare", name = "Rare Egg", price = 3000, color = rgb(70, 160, 255), spots = rgb(255, 240, 120),
		pool = { { "Shroomie", 26 }, { "LabBat", 22 }, { "SpikePuff", 18 }, { "SnailBot", 14 }, { "ShadowCat", 10 }, { "CrystalBeast", 7 }, { "ToxicMonster", 3 } },
	},
	{
		id = "Epic", name = "Epic Egg", price = 25000, color = rgb(180, 90, 255), spots = rgb(255, 170, 240),
		pool = { { "FrostFox", 28 }, { "InkSquid", 24 }, { "MagnetCrab", 19 }, { "ToxicMonster", 13 }, { "CyberSlime", 9 }, { "LavaCreature", 5 }, { "PlasmaBeast", 2 } },
	},
	{
		id = "Legendary", name = "Legendary Egg", price = 250000, color = rgb(255, 195, 40), spots = rgb(80, 220, 180),
		pool = { { "LavaCreature", 30 }, { "StormRay", 25 }, { "ClockworkOwl", 19 }, { "PlasmaBeast", 13 }, { "GoldenSpecimen", 8 }, { "VoidMonster", 4 }, { "GalaxyCreature", 1 } },
	},
	{
		id = "Secret", name = "Secret Egg", price = 10e6, color = rgb(30, 25, 45), spots = rgb(255, 60, 70),
		pool = { { "VoidMonster", 34 }, { "ThunderDrake", 32 }, { "GalaxyCreature", 18 }, { "AncientEntity", 9 }, { "PhoenixPrime", 5 }, { "Unknown001", 1.5 }, { "TheObserver", 0.4 }, { "ExperimentZero", 0.1 } },
	},
}

local byId = {}
for _, e in eggs do
	byId[e.id] = e
end

return { list = eggs, byId = byId }
