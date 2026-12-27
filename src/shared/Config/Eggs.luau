local rgb = Color3.fromRGB

-- rebirths — сколько Rebirth нужно, чтобы открывать яйцо.
-- Из яиц выпадают только существа с полем egg в Specimens: больше их нигде не получить.
-- place — папка на карте, если яйцо стоит не в зоне EGGS; season — когда его можно открывать.
-- pool: { id существа, вес }. Удача усиливает веса редких существ (см. Formulas.eggOdds).
local eggs = {
	{
		id = "Basic", name = "Basic Egg", price = 300, color = rgb(255, 225, 245), spots = rgb(120, 200, 255),
		theme = "Farm friends",
		pool = { { "EggyChick", 52 }, { "CloudLamb", 30 }, { "HoneyBee", 15 }, { "RainbowUnicorn", 3 } },
	},
	{
		id = "Rare", name = "Rare Egg", price = 3000, color = rgb(70, 160, 255), spots = rgb(255, 240, 120),
		theme = "Ocean",
		pool = { { "PenguinPete", 52 }, { "CoralAxolotl", 30 }, { "PearlClam", 15 }, { "StormShark", 3 } },
	},
	{
		id = "Epic", name = "Epic Egg", price = 25000, color = rgb(180, 90, 255), spots = rgb(255, 170, 240),
		theme = "Candy",
		pool = { { "GummyBear", 54 }, { "DonutPug", 31 }, { "SundaeGolem", 14 }, { "CandyDragon", 1 } },
	},
	{
		id = "Legendary", name = "Legendary Egg", price = 250000, color = rgb(255, 195, 40), spots = rgb(80, 220, 180),
		theme = "Legends",
		pool = { { "SamuraiPanda", 57 }, { "MimicChest", 33 }, { "Kitsune", 9.8 }, { "JadeEmperor", 0.2 } },
	},
	{
		id = "Secret", name = "Secret Egg", price = 10e6, color = rgb(30, 25, 45), spots = rgb(255, 60, 70),
		theme = "Nightmares",
		pool = { { "LittleReaper", 50 }, { "PumpkinKing", 36 }, { "Cerberus", 12 }, { "EclipseTitan", 2 } },
	},
	{
		-- стоит в секретной лаборатории; сервер проверяет rebirths
		id = "Quantum", name = "Quantum Egg", price = 40e6, rebirths = 2, color = rgb(20, 60, 90), spots = rgb(90, 255, 230),
		theme = "Future",
		pool = { { "NeonRaptor", 50 }, { "HoloWhale", 33 }, { "StarWalker", 14 }, { "CosmicEgg", 3 } },
	},
	{
		-- стоит на Луне: туда пускают с первого Rebirth
		id = "Lunar", name = "Lunar Egg", price = 1.5e6, rebirths = 1, place = "Moon", color = rgb(150, 160, 200), spots = rgb(120, 255, 240),
		theme = "Moon",
		pool = { { "MoonBunny", 54 }, { "UfoPal", 33 }, { "MeteorGolem", 12.5 }, { "SaturnCat", 0.5 } },
	},
	{
		-- сезонное: каждый год с 15 декабря по 15 января (месяц, день по UTC)
		id = "Winter", name = "Winter Egg", price = 60000, place = "Winter", season = { from = { 12, 15 }, to = { 1, 15 } }, color = rgb(225, 245, 255), spots = rgb(235, 60, 70),
		theme = "New Year",
		pool = { { "SnowPal", 55 }, { "GingerGuy", 32 }, { "ReindeerRudy", 12.4 }, { "YetiKing", 0.6 } },
	},
}

local byId = {}
for _, e in eggs do
	byId[e.id] = e
end

return { list = eggs, byId = byId }
