--[[
	Покупки за Robux. Номера вписывать не обязательно: сервер сам находит Developer Products игры по названию
	(регистр, пробелы и знаки не важны) и включает кнопку. Нет такого товара в игре — на кнопке SOON.
	Создаются на create.roblox.com: игра → Monetization → Developer Products. robux — советуемая цена, настоящую берём у Roblox.

	passes — покупки навсегда. Если хочется продавать их как Passes, впишите номер пропуска в id.
	random = true: товар помогает открывать яйца, то есть косвенно даёт случайные предметы за Robux.
	Правила Roblox запрещают это в некоторых странах, поэтому таким игрокам сервер и клиент его не предлагают (PolicyService).
	Сами яйца за Robux намеренно не продаются; существа ниже — ровно те, что нарисованы на карточке.
]]
local passes = {
	{ id = 0, key = "DoubleMoney", icon = "💰", name = "2x Money", desc = "Your specimens earn twice as much, forever", robux = 249 },
	{ id = 0, key = "VIP", icon = "👑", name = "VIP", desc = "+25% income and a golden VIP tag", robux = 149 },
	{ id = 0, key = "AutoCollect", icon = "🧲", name = "Auto Collect", desc = "Cash flies to you from any place on the map", robux = 129 },
	{ id = 0, key = "ExtraPads", icon = "🧱", name = "+4 Platforms", desc = "Four extra platforms", robux = 99 },
	{ id = 0, key = "FastRunner", icon = "👟", name = "Fast Runner", desc = "+15% speed, even while stealing", robux = 129 },
	{ id = 0, key = "DefensePack", icon = "🛡", name = "Defense Pack", desc = "Bear traps, laser door and guard dog", robux = 199 },
}
local products = {
	{ id = 0, key = "CashSmall", icon = "💵", name = "Pocket Cash", desc = "30 minutes of income", money = 5000, minutes = 30, random = true, robux = 25 },
	{ id = 0, key = "CashMedium", icon = "💼", name = "Cash Case", desc = "3 hours of income", money = 50e3, minutes = 180, random = true, robux = 99 },
	{ id = 0, key = "CashBig", icon = "🏦", name = "Cash Vault", desc = "12 hours of income", money = 500e3, minutes = 720, random = true, robux = 299 },
	{ id = 0, key = "ServerLuck", icon = "🍀", name = "Server Luck", desc = "x1.5 egg luck for everyone, 15 minutes", luck = 900, random = true, robux = 79 },
	{ id = 0, key = "GadgetPack", icon = "🎒", name = "Gadget Pack", desc = "3 Drinks, 3 Hooks and 3 Cloaks", gadgets = 3, robux = 35 },
	{ id = 0, key = "MegaShield", icon = "🔒", name = "Mega Shield", desc = "+10 minutes of base shield", shield = 600, robux = 45 },
	-- эксклюзивные существа: их нельзя украсть, продать или пустить в мутацию, и они остаются после Rebirth
	{ id = 0, key = "Pegasus", icon = "🦄", name = "Star Pegasus", desc = "Exclusive", specimen = "StarPegasus", robux = 149 },
	{ id = 0, key = "Griffin", icon = "🦅", name = "Royal Griffin", desc = "Exclusive", specimen = "RoyalGriffin", robux = 349 },
	{ id = 0, key = "Dragon", icon = "🐉", name = "Diamond Dragon", desc = "Exclusive", specimen = "DiamondDragon", robux = 799 },
}

local byKey = {}
for _, p in passes :: { any } do
	p.isPass = true
end
for _, list in { passes, products } :: { any } do
	for _, p in list do
		byKey[p.key] = p
	end
end

return { passes = passes, products = products, byKey = byKey, LUCK = 1.5, DOUBLE = 2, VIP = 1.25, PADS = 4, RUN = 1.15 }
