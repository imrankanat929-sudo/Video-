--[[
	Ежедневные задания. kind — что считает QuestService.progress.
	Награда: reward или minutes минут текущего дохода игрока — что больше.
	goal у Earn растёт вместе с доходом, он считается при выдаче заданий.
]]
local list = {
	{ id = "Buy", icon = "🛒", text = "Buy 5 specimens", goal = 5, reward = 1500, minutes = 3 },
	{ id = "Steal", icon = "🦹", text = "Steal 2 specimens", goal = 2, reward = 5000, minutes = 6 },
	{ id = "Hatch", icon = "🥚", text = "Hatch 3 eggs", goal = 3, reward = 3000, minutes = 4 },
	{ id = "Earn", icon = "💰", text = "Earn cash", goal = 5000, reward = 4000, minutes = 4, money = true },
	{ id = "Mutate", icon = "🧬", text = "Create a mutation", goal = 1, reward = 4000, minutes = 5 },
}

local byId = {}
for _, q in list do
	byId[q.id] = q
end

-- За все задания дня — существо из яйца; чем больше Rebirth, тем лучше яйцо
local bonusEggs = { [0] = "Rare", "Epic", "Legendary" }

return { list = list, byId = byId, bonusEggs = bonusEggs }
