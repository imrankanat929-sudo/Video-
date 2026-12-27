--[[
	Каталог существ.
	Поля строки: id, имя, редкость, цена, доход/сек, анимация, скорость анимации.
	Внешний вид каждого id описан в SpecimenModels.
	shop = true  -> продаётся в обычном магазине
	hybrid = true -> получается только в лаборатории мутаций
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
	index: number,
}

local list: { Specimen } = {}
local byId: { [string]: Specimen } = {}

local function add(id, name, rarity, price, income, anim, speed, hybrid: boolean?)
	local shop = not hybrid and rarity ~= "Mythical" and rarity ~= "Secret"
	local s: Specimen = {
		id = id, name = name, rarity = rarity, price = price, income = income,
		anim = anim, speed = speed, shop = shop, hybrid = hybrid == true, index = #list + 1,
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

return { list = list, byId = byId }
