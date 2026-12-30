--[[
	Каталог существ.
	Поля строки: id, имя, редкость, цена, доход/сек, анимация, скорость анимации.
	Внешний вид каждого id описан в SpecimenModels.
	shop = true  -> продаётся в обычном магазине
	hybrid = true -> получается только в лаборатории мутаций
	egg = id яйца -> выпадает только из этого яйца
	exclusive = true -> только за Robux: не крадётся, не продаётся, не идёт в мутацию, остаётся после Rebirth
]]
export type Specimen = {
	id: string,
	name: string,
	rarity: string,
	price: number,
	income: number,
	anim: string,
	speed: number,
	shop: boolean,
	hybrid: boolean,
	egg: string?,
	exclusive: boolean?,
	index: number,
}

local list: { Specimen } = {}
local byId: { [string]: Specimen } = {}

local function add(id, name, rarity, price, income, anim, speed, hybrid: boolean?, egg: string?)
	local shop = not hybrid and not egg and rarity ~= "Mythical" and rarity ~= "Secret"
	local s: Specimen = {
		id = id, name = name, rarity = rarity, price = price, income = income,
		anim = anim, speed = speed, shop = shop, hybrid = hybrid == true, egg = egg, index = #list + 1,
	}
	table.insert(list, s)
	byId[id] = s
end

add("Blob", "Blob", "Common", 100, 5, "squash", 1)
add("BubbleBlob", "Bubble Blob", "Common", 130, 6, "bounce", 1)
add("MiniSlime", "Mini Slime", "Common", 160, 7, "hop", 1.2)
add("TinyBug", "Tiny Bug", "Common", 240, 9, "scurry", 1.6)
add("WiggleWorm", "Wiggle Worm", "Common", 290, 10, "slither", 1)
add("Eyeball", "Eyeball", "Common", 340, 12, "look", 1)
add("WaxBuddy", "Wax Buddy", "Common", 400, 14, "sway", 1.2)
add("Sproutling", "Sproutling", "Common", 450, 15, "sway", 1)
add("PixelChick", "Pixel Chick", "Common", 520, 16, "hop", 1.5)
add("PebblePal", "Pebble Pal", "Common", 600, 18, "stomp", 0.8)

add("JellyFloater", "Jelly Floater", "Uncommon", 800, 22, "float", 0.8)
add("ToxicFrog", "Toxic Frog", "Uncommon", 900, 24, "hop", 1)
add("Shroomie", "Shroomie", "Uncommon", 1000, 26, "sway", 1.5)
add("LabBat", "Lab Bat", "Uncommon", 1250, 31, "flap", 1.4)
add("CactusCub", "Cactus Cub", "Uncommon", 1350, 33, "wobble", 1)
add("SpikePuff", "Spike Puff", "Uncommon", 1500, 36, "breathe", 1)
add("RocketDuck", "Rocket Duck", "Uncommon", 1650, 38, "hover", 1.4)
add("TubeTimmy", "Test Tube Timmy", "Uncommon", 1800, 41, "wobble", 1.3)
add("BoomBot", "Boom Bot", "Uncommon", 1950, 43, "bounce", 1.6)
add("SnailBot", "Snail Bot", "Uncommon", 2100, 45, "scurry", 0.5)

add("ShadowCat", "Shadow Cat", "Rare", 2500, 50, "prowl", 1)
add("ElectricFrog", "Electric Frog", "Rare", 3800, 72, "hop", 0.8)
add("CrystalWolf", "Crystal Wolf", "Rare", 4500, 84, "prowl", 1.2)
add("CrystalBeast", "Crystal Beast", "Rare", 5500, 100, "stomp", 0.6)
add("LavaTurtle", "Lava Turtle", "Rare", 6400, 114, "stomp", 0.5)
add("FrostFox", "Frost Fox", "Rare", 7500, 130, "prowl", 1.4)
add("NeonSpider", "Neon Spider", "Rare", 8600, 146, "scurry", 1.3)
add("InkSquid", "Ink Squid", "Rare", 9500, 160, "float", 1.2)
add("TideSeahorse", "Tide Seahorse", "Rare", 10800, 178, "hover", 1)
add("MagnetCrab", "Magnet Crab", "Rare", 12000, 195, "scurry", 1)

add("ToxicMonster", "Toxic Monster", "Epic", 18000, 285, "stomp", 1)
add("CyberMonkey", "Cyber Monkey", "Epic", 22000, 345, "bounce", 1.2)
add("CyberSlime", "Cyber Slime", "Epic", 26000, 400, "glitch", 1)
add("ThornRex", "Thorn Rex", "Epic", 32000, 485, "stomp", 0.9)
add("LavaCreature", "Lava Creature", "Epic", 38000, 570, "breathe", 0.6)
add("PharaohScarab", "Pharaoh Scarab", "Epic", 45000, 665, "scurry", 0.8)
add("StormRay", "Storm Ray", "Epic", 52000, 760, "flap", 0.6)
add("PhantomKnight", "Phantom Knight", "Epic", 60000, 875, "hover", 0.7)
add("ClockworkOwl", "Clockwork Owl", "Epic", 70000, 1000, "look", 1.6)

add("PlasmaBeast", "Plasma Beast", "Legendary", 100000, 1500, "prowl", 0.7)
add("PlasmaDragon", "Plasma Dragon", "Legendary", 160000, 2350, "flap", 0.8)
add("GoldenSpecimen", "Golden Specimen", "Legendary", 220000, 3100, "spin", 0.6)
add("VoidCreature", "Void Creature", "Legendary", 320000, 4400, "slither", 0.6)
add("VoidMonster", "Void Monster", "Legendary", 450000, 6000, "float", 0.5)
add("StormGolem", "Storm Golem", "Legendary", 650000, 8500, "stomp", 0.6)
add("CrystalSerpent", "Crystal Serpent", "Legendary", 800000, 10300, "slither", 0.8)
add("ThunderDrake", "Thunder Drake", "Legendary", 900000, 11500, "flap", 0.9)

add("GalaxyCreature", "Galaxy Creature", "Mythical", 3e6, 34000, "spin", 0.3)
add("GalaxyBeast", "Galaxy Beast", "Mythical", 4.5e6, 49000, "prowl", 0.6)
add("AncientGuardian", "Ancient Guardian", "Mythical", 6.5e6, 68000, "stomp", 0.4)
add("AncientEntity", "Ancient Entity", "Mythical", 8e6, 82000, "float", 0.35)
add("SolarLion", "Solar Lion", "Mythical", 12e6, 118000, "prowl", 0.8)
add("PhoenixPrime", "Phoenix Prime", "Mythical", 18e6, 170000, "flap", 0.8)

add("QuantumMonster", "Quantum Monster", "Mythical", 25e6, 230000, "glitch", 1.2)
add("Unknown001", "Unknown-001", "Secret", 60e6, 5e5, "glitch", 1.8)
add("Anomaly404", "Anomaly 404", "Secret", 90e6, 7.2e5, "glitch", 1.4)
add("TheObserver", "The Observer", "Secret", 150e6, 1.15e6, "look", 0.5)
add("TimeKeeper", "Time Keeper", "Secret", 220e6, 1.65e6, "hover", 0.6)
add("ExperimentZero", "Experiment Zero", "Secret", 400e6, 2.8e6, "breathe", 1.6)

add("OmegaPrototype", "Omega Prototype", "Secret", 600e6, 4.1e6, "breathe", 0.8)

-- Гибриды из лаборатории
add("NightWatcher", "Night Watcher", "Rare", 6500, 95, "flap", 1.1, true)
add("BugByte", "Bug Byte", "Rare", 8400, 120, "glitch", 0.7, true)
add("ElectricBlob", "Electric Blob", "Rare", 10500, 150, "squash", 1.8, true)
add("CrystalShadow", "Crystal Shadow", "Epic", 21000, 300, "prowl", 0.9, true)
add("GlacierKraken", "Glacier Kraken", "Epic", 43000, 620, "float", 0.9, true)
add("ToxicShroom", "Toxic Shroom", "Epic", 45000, 650, "wobble", 0.9, true)
add("SlimeKing", "Slime King", "Epic", 56000, 800, "squash", 0.7, true)
add("MechaCrab", "Mecha Crab", "Legendary", 180000, 2600, "scurry", 0.7, true)
add("MagmaPlasma", "Magma Plasma", "Legendary", 300000, 4200, "breathe", 1, true)
add("GoldenDrake", "Golden Drake", "Mythical", 2.4e6, 30000, "flap", 0.7, true)
add("CosmicHorror", "Cosmic Horror", "Mythical", 8e6, 90000, "wobble", 0.5, true)
add("Singularity", "Singularity", "Secret", 70e6, 6e5, "spin", 1.2, true)

-- Только из яиц: egg = id яйца. В магазине, хранилище и на карте не встречаются.
-- Доход щедрый, а цена продажи низкая: яйцо выгодно открывать ради дохода, но не ради перепродажи.
add("EggyChick", "Eggy Chick", "Common", 76, 8, "hop", 1.2, false, "Basic")
add("CloudLamb", "Cloud Lamb", "Uncommon", 170, 18, "bounce", 0.8, false, "Basic")
add("HoneyBee", "Honey Bee", "Rare", 430, 45, "flap", 1.5, false, "Basic")
add("RainbowUnicorn", "Rainbow Unicorn", "Epic", 1500, 160, "prowl", 1, false, "Basic")
add("PenguinPete", "Penguin Pete", "Uncommon", 530, 36, "wobble", 1.2, false, "Rare")
add("CoralAxolotl", "Coral Axolotl", "Rare", 1100, 75, "slither", 1, false, "Rare")
add("PearlClam", "Pearl Clam", "Epic", 3200, 220, "breathe", 1, false, "Rare")
add("StormShark", "Storm Shark", "Legendary", 17000, 1200, "hover", 1.2, false, "Rare")
add("GummyBear", "Gummy Bear", "Rare", 3400, 220, "bounce", 1, false, "Epic")
add("DonutPug", "Donut Pug", "Epic", 7500, 480, "prowl", 1.3, false, "Epic")
add("SundaeGolem", "Sundae Golem", "Legendary", 26000, 1700, "stomp", 0.7, false, "Epic")
add("CandyDragon", "Candy Dragon", "Mythical", 370000, 24000, "flap", 0.9, false, "Epic")
add("SamuraiPanda", "Samurai Panda", "Epic", 35000, 1900, "look", 1, false, "Legendary")
add("MimicChest", "Mimic Chest", "Legendary", 81000, 4300, "bounce", 1.1, false, "Legendary")
add("Kitsune", "Nine-Tail Kitsune", "Mythical", 600000, 32000, "prowl", 0.8, false, "Legendary")
add("JadeEmperor", "Jade Emperor", "Secret", 10e6, 550000, "slither", 0.6, false, "Legendary")
add("LittleReaper", "Little Reaper", "Legendary", 3.4e6, 60000, "float", 1, false, "Secret")
add("PumpkinKing", "Pumpkin King", "Mythical", 8.7e6, 150000, "hover", 0.9, false, "Secret")
add("Cerberus", "Cerberus", "Mythical", 20e6, 350000, "prowl", 0.9, false, "Secret")
add("EclipseTitan", "Eclipse Titan", "Secret", 110e6, 2e6, "stomp", 0.4, false, "Secret")
add("NeonRaptor", "Neon Raptor", "Mythical", 15e6, 220000, "stomp", 1.3, false, "Quantum")
add("HoloWhale", "Holo Whale", "Mythical", 31e6, 450000, "float", 0.6, false, "Quantum")
add("StarWalker", "Star Walker", "Secret", 92e6, 1.3e6, "float", 0.8, false, "Quantum")
add("CosmicEgg", "Cosmic Egg", "Secret", 460e6, 6.5e6, "hover", 0.7, false, "Quantum")
add("SnowPal", "Snow Pal", "Rare", 9000, 520, "wobble", 1, false, "Winter")
add("GingerGuy", "Ginger Guy", "Epic", 20000, 1150, "bounce", 1.2, false, "Winter")
add("ReindeerRudy", "Reindeer Rudy", "Legendary", 90000, 5200, "prowl", 1.1, false, "Winter")
add("YetiKing", "Yeti King", "Mythical", 1.2e6, 70000, "stomp", 0.6, false, "Winter")
add("MoonBunny", "Moon Bunny", "Epic", 300000, 9000, "hop", 0.8, false, "Lunar")
add("UfoPal", "UFO Pal", "Legendary", 700000, 21000, "hover", 1, false, "Lunar")
add("MeteorGolem", "Meteor Golem", "Mythical", 2.5e6, 75000, "stomp", 0.5, false, "Lunar")
add("SaturnCat", "Saturn Cat", "Secret", 35e6, 1.1e6, "prowl", 0.7, false, "Lunar")

-- Только за Robux (Config/Products)
for _, s in {
	{ "StarPegasus", "Star Pegasus", "Legendary", 1000, 3000, "prowl", 1.1 },
	{ "RoyalGriffin", "Royal Griffin", "Mythical", 1000, 15000, "flap", 0.8 },
	{ "DiamondDragon", "Diamond Dragon", "Secret", 1000, 80000, "flap", 0.7 },
} :: { any } do
	add(s[1], s[2], s[3], s[4], s[5], s[6], s[7])
	byId[s[1]].shop = false
	byId[s[1]].exclusive = true
end

return { list = list, byId = byId }
