--[[
	Промокоды. Лежат на сервере: игроки не могут подсмотреть их в файлах клиента.
	Писать большими буквами. Каждый игрок использует код один раз.
	money / minutes — деньги или минуты дохода (что больше), egg — яйцо из Config/Eggs, item — гаджет из Config/Gear.
	untilDay — необязательная дата окончания по UTC: { год, месяц, день }.
]]
return {
	WELCOME = { money = 2500, minutes = 5 },
	THIEF = { item = "Cloak", count = 2 },
	NEWYEAR = { egg = "Winter", untilDay = { 2027, 1, 16 } },
	MOON = { money = 10000, minutes = 15 },
}
