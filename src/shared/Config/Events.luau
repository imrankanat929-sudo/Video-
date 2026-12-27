local rgb = Color3.fromRGB

--[[
	События сервера идут по очереди (EventService). Множители:
	income — доход, luck — удача яиц, mutationLuck и mutationTime — лаборатория,
	crystals = true — в Event Zone падают кристаллы с деньгами.
]]
local list = {
	{ id = "CashRush", name = "Cash Rush", icon = "💸", desc = "All bases earn x2 income", color = rgb(70, 230, 120), income = 2 },
	{ id = "LuckyStars", name = "Lucky Stars", icon = "🍀", desc = "x1.5 luck when hatching eggs", color = rgb(255, 210, 60), luck = 1.5 },
	{ id = "MutationStorm", name = "Mutation Storm", icon = "🧬", desc = "Mutations are 4x faster with x2 luck", color = rgb(210, 90, 255), mutationLuck = 2, mutationTime = 0.25 },
	{ id = "CrystalRain", name = "Crystal Rain", icon = "💎", desc = "Grab cash crystals in the Event Zone", color = rgb(90, 225, 255), crystals = true },
}

local byId = {}
for _, e in list do
	byId[e.id] = e
end

return { list = list, byId = byId }
