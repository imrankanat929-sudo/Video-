-- cost(level) = base * growth ^ level, где level — текущий уровень
local list = {
	{ id = "Income", name = "Income Booster", icon = "💰", desc = "+10% income", max = 25, base = 500, growth = 1.9 },
	{ id = "Lab", name = "Laboratory Level", icon = "🏢", desc = "+20% income and a new base style", max = 5, base = 10000, growth = 8 },
	{ id = "Shield", name = "Shield Generator", icon = "🛡", desc = "+10s base protection", max = 10, base = 1500, growth = 2.4 },
	{ id = "Speed", name = "Turbo Boots", icon = "👟", desc = "+1 walk speed", max = 10, base = 1000, growth = 2.5 },
	{ id = "Hands", name = "Quick Hands", icon = "🧤", desc = "-6% stealing time", max = 10, base = 2000, growth = 2.5 },
	{ id = "Luck", name = "Lucky Serum", icon = "🍀", desc = "+6% egg and mutation luck", max = 15, base = 2500, growth = 2.3 },
}

local byId = {}
for _, u in list do
	byId[u.id] = u
end

return { list = list, byId = byId }
