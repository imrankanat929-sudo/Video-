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

	WALK_SPEED = 20,

	MUTATION_TIME = 20,
	MUTATION_FEE = 0.1, -- доля от суммарной цены родителей
	RECIPE_CHANCE = 0.7,

	INDEX_BONUS = 0.01, -- +1% дохода за каждый открытый вид

	-- События сервера
	EVENT_FIRST = 240,
	EVENT_INTERVAL = 600,
	EVENT_DURATION = 120,

	AUTOSAVE = 60,
	DATASTORE = "StealASpecimen_v1",
}

return GameConfig
