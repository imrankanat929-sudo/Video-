-- Чистые формулы. Сервер считает по ним деньги, клиент — только показывает.
local Config = script.Parent.Config
local GameConfig = require(Config.GameConfig)
local Specimens = require(Config.Specimens)
local Mutations = require(Config.Mutations)
local Upgrades = require(Config.Upgrades)
local Rarities = require(Config.Rarities)
local Quests = require(Config.Quests)
local Format = require(script.Parent.Format)

local Formulas = {}

local REBIRTH_MULT = { 1.5, 2, 3, 4, 5, 6.5, 8, 10, 12.5, 15 }

function Formulas.rebirthMult(n: number): number
	if n <= 0 then
		return 1
	end
	return REBIRTH_MULT[n] or (15 + (n - #REBIRTH_MULT) * 2.5)
end

-- Подобрано симуляцией: обычный магазин даёт первый Rebirth минут за 15–20,
-- а с четвёртого уже нужны редкие существа из хранилища, яиц и мутаций.
local REBIRTH_COST = { 250e3, 25e6, 500e6, 2e9, 6e9, 20e9, 60e9, 200e9 }

function Formulas.rebirthCost(n: number): number
	local last = #REBIRTH_COST
	return REBIRTH_COST[n + 1] or math.min(REBIRTH_COST[last] * 3 ^ (n + 1 - last), GameConfig.MAX_MONEY)
end

function Formulas.upgradeCost(id: string, level: number): number
	local u = Upgrades.byId[id]
	return math.floor(u.base * u.growth ^ level)
end

-- Цена следующей платформы, если сейчас открыто count
function Formulas.padCost(count: number, extra: number?): number
	count -= extra or 0 -- подаренные платформы (геймпасс) не удорожают следующие
	return math.floor(1000 * 2.2 ^ (count - GameConfig.START_PADS))
end

function Formulas.traitMult(trait: string?): number
	local t = trait and Mutations.traits[trait]
	return if t then t.mult else 1
end

function Formulas.value(id: string, trait: string?): number
	return math.floor(Specimens.byId[id].price * Formulas.traitMult(trait))
end

function Formulas.sellPrice(id: string, trait: string?): number
	return math.floor(Formulas.value(id, trait) * GameConfig.SELL_RATIO)
end

function Formulas.countIndex(index: { [string]: boolean }): number
	local n = 0
	for _ in index do
		n += 1
	end
	return n
end

-- Общий множитель дохода игрока. data: { upgrades, rebirths, index }
function Formulas.playerMult(data): number
	local up = data.upgrades
	return (1 + 0.1 * (up.Income or 0))
		* (1 + 0.2 * (up.Lab or 0))
		* Formulas.rebirthMult(data.rebirths)
		* (1 + GameConfig.INDEX_BONUS * Formulas.countIndex(data.index))
end

function Formulas.income(id: string, trait: string?, mult: number): number
	return Specimens.byId[id].income * Formulas.traitMult(trait) * mult
end

function Formulas.luck(level: number?): number
	return 1 + 0.06 * (level or 0)
end

function Formulas.stealHold(level: number?): number
	return GameConfig.STEAL_HOLD * (1 - 0.06 * (level or 0))
end

function Formulas.shieldDuration(level: number?): number
	return GameConfig.SHIELD_DURATION + 10 * (level or 0)
end

function Formulas.mutationFee(a, b): number
	return math.floor((Formulas.value(a.id, a.t) + Formulas.value(b.id, b.t)) * GameConfig.MUTATION_FEE)
end

-- Вероятности яйца с учётом удачи; их же видит игрок в интерфейсе.
function Formulas.eggOdds(egg, luck: number)
	local minOrder = math.huge
	for _, e in egg.pool do
		minOrder = math.min(minOrder, Rarities[Specimens.byId[e[1]].rarity].order)
	end
	local total, out = 0, {}
	for _, e in egg.pool do
		local order = Rarities[Specimens.byId[e[1]].rarity].order
		local w = e[2] * luck ^ (order - minOrder)
		total += w
		table.insert(out, { id = e[1], weight = w, chance = 0 })
	end
	for _, o in out do
		o.chance = o.weight / total
	end
	return out
end

function Formulas.traitOdds(luck: number)
	local total, out = 0, {}
	for _, id in Mutations.traitOrder do
		local t = Mutations.traits[id]
		local w = t.weight * luck ^ (t.order - 1)
		total += w
		table.insert(out, { id = id, weight = w, chance = 0 })
	end
	for _, o in out do
		o.chance = o.weight / total
	end
	return out
end

-- Две значащие цифры: 12 345 -> 12 000
function Formulas.roundNice(n: number): number
	local p = 10 ^ math.max(0, math.floor(math.log10(math.max(n, 1))) - 1)
	return math.floor(n / p) * p
end

function Formulas.questReward(quest, income: number): number
	return Formulas.roundNice(math.max(quest.reward, income * quest.minutes * 60))
end

function Formulas.questText(quest, goal: number): string
	return if quest.money then "Earn " .. Format.money(goal) else quest.text
end

function Formulas.bonusEgg(rebirths: number): string
	return Quests.bonusEggs[math.min(rebirths, #Quests.bonusEggs)]
end

-- Награда деньгами: { money, minutes }
function Formulas.reward(r, income: number): number
	return Formulas.roundNice(math.max(r.money, income * r.minutes * 60))
end

function Formulas.gadgetPrice(gear, income: number): number
	return Formulas.roundNice(math.max(gear.price, income * 40))
end

-- Открыто ли сезонное яйцо; сезон может переходить через Новый год
function Formulas.inSeason(egg, time: number): boolean
	if not egg.season then
		return true
	end
	local d = os.date("!*t", time) :: any
	local now, from, to = d.month * 100 + d.day, egg.season.from[1] * 100 + egg.season.from[2], egg.season.to[1] * 100 + egg.season.to[2]
	return if from <= to then now >= from and now <= to else now >= from or now <= to
end

-- С какого момента у базы есть второй этаж
function Formulas.hasFloor2(lab: number?, pads: number): boolean
	return (lab or 0) >= GameConfig.FLOOR2_LAB or pads >= 16
end

function Formulas.pick(odds, roll: number): string
	local acc = 0
	for _, o in odds do
		acc += o.chance
		if roll < acc then
			return o.id
		end
	end
	return odds[#odds].id
end

return Formulas
