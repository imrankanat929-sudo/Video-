-- Общие настройки баланса. Почти всё, что хочется «подкрутить», лежит здесь.
local GameConfig = {
	START_MONEY = 250,
	MAX_MONEY = 1e15,
	MAX_INVENTORY = 100, -- всего существ у игрока, вместе с выставленными
	SELL_RATIO = 0.5,

	START_PADS = 4,
	MAX_PADS = 24, -- 1–16 на первом этаже, 17–24 на втором
	FLOOR2_LAB = 3, -- второй этаж появляется с этого уровня лаборатории или когда занят первый

	-- Щит
	SHIELD_DURATION = 60,
	SHIELD_COOLDOWN = 90, -- отсчитывается после окончания щита
	JOIN_PROTECTION = 120,
	ROBBED_PROTECTION = 30, -- автоматический щит после удачной кражи у игрока

	-- Кража
	STEAL_HOLD = 2.5,
	STEAL_DISTANCE = 12,
	STEAL_TIMEOUT = 90,
	STEAL_SAME_VICTIM_COOLDOWN = 60,
	STEAL_FAIL_COOLDOWN = 8,
	CARRY_SPEED = 0.8, -- множитель скорости при переноске

	-- Дикие существа в Steal Zone
	WILD_INTERVAL = 180,
	WILD_LIFETIME = 150,

	-- Хранилище редких существ в главном здании
	VAULT_REFRESH = 300,

	-- Дубинка
	BATON_RANGE = 9,
	BATON_COOLDOWN = 1,
	STUN_TIME = 1.6,
	STUN_MERCY = 2, -- столько секунд после оглушения дубинка не действует (кроме вора с добычей)

	WALK_SPEED = 20,

	MUTATION_TIME = 20,
	MUTATION_FEE = 0.1, -- доля от суммарной цены родителей
	RECIPE_CHANCE = 0.7,

	INDEX_BONUS = 0.01, -- +1% дохода за каждый открытый вид

	-- События сервера
	EVENT_FIRST = 240,
	EVENT_INTERVAL = 600,
	EVENT_DURATION = 120,

	-- Босс в Event Zone
	BOSS_FIRST = 420,
	BOSS_INTERVAL = 900,
	BOSS_DURATION = 180,
	BOSS_HP = 20, -- ударов, плюс BOSS_HP_PER_PLAYER за каждого игрока на сервере
	BOSS_HP_PER_PLAYER = 18,
	BOSS_REACH = 17,

	REVENGE_TIME = 300, -- сколько можно отомстить вору
	REVENGE_MINUTES = 2, -- премия за удачную месть: минуты дохода
	TRADE_MAX = 4, -- существ с каждой стороны
	TRADE_COUNTDOWN = 4,

	AUTOSAVE = 60,
	DATASTORE = "StealASpecimen_v1",
	TOP_DATASTORE = "StealASpecimen_Top_v1_", -- мировые топы, к имени добавляется money или steals
}

return GameConfig
