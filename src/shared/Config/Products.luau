--[[
	Покупки за Robux. Пока id = 0, товар виден как COMING SOON и купить его нельзя.
	Создаются на create.roblox.com: игра → Monetization → Passes / Developer Products; номер вписать сюда.

	random = true: товар помогает открывать яйца, то есть косвенно даёт случайные предметы за Robux.
	Правила Roblox запрещают это в некоторых странах, поэтому таким игрокам сервер и клиент его не предлагают (PolicyService).
	Сами яйца за Robux намеренно не продаются.
]]
local passes = {
	{ id = 0, key = "DoubleMoney", icon = "💰", name = "2x Money", desc = "Your specimens earn twice as much, forever" },
	{ id = 0, key = "VIP", icon = "👑", name = "VIP", desc = "+25% income and a golden VIP tag" },
	{ id = 0, key = "AutoCollect", icon = "🧲", name = "Auto Collect", desc = "Cash flies to you from any place on the map" },
	{ id = 0, key = "ExtraPads", icon = "🧱", name = "+4 Platforms", desc = "Four extra platforms right away" },
}
local products = {
	{ id = 0, key = "CashSmall", icon = "💵", name = "Pocket Cash", desc = "30 minutes of income", money = 5000, minutes = 30, random = true },
	{ id = 0, key = "CashMedium", icon = "💼", name = "Cash Case", desc = "3 hours of income", money = 50e3, minutes = 180, random = true },
	{ id = 0, key = "CashBig", icon = "🏦", name = "Cash Vault", desc = "12 hours of income", money = 500e3, minutes = 720, random = true },
	{ id = 0, key = "ServerLuck", icon = "🍀", name = "Server Luck", desc = "x1.5 egg luck for everyone, 15 minutes", luck = 900, random = true },
}

local byKey = {}
for _, list in { passes, products } do
	for _, p in list do
		byKey[p.key] = p
	end
end

return { passes = passes, products = products, byKey = byKey, LUCK = 1.5, DOUBLE = 2, VIP = 1.25, PADS = 4 }
