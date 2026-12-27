--[[
	Награды за возвращение в игру. Деньги: money или minutes минут дохода — что больше. egg — бесплатное яйцо:
	сколько ступеней добавить к обычному призовому яйцу игрока (Quests.bonusEggs).
]]
return {
	-- вход семь дней подряд; пропуск начинает серию заново
	daily = {
		{ money = 1000, minutes = 3 }, { money = 2500, minutes = 5 }, { money = 5000, minutes = 8 }, { egg = 0 },
		{ money = 10000, minutes = 12 }, { money = 20000, minutes = 18 }, { egg = 1 },
	},
	-- подарки за время в игре в течение дня (at — минуты)
	gifts = {
		{ at = 5, money = 1500, minutes = 3 }, { at = 15, money = 5000, minutes = 6 }, { at = 30, egg = 0 },
	},
	-- бонус к доходу за каждого друга на сервере
	FRIEND_BONUS = 0.1, FRIEND_MAX = 3,
}
