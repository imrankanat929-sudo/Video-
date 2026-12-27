--[[
	Ежедневные задания. Обновляются в полночь по UTC.
	Другие сервисы сообщают о событиях через progress(игрок, вид, сколько).
	Хранится в данных игрока: quests = { day, bonus, list = { [id] = { p = сделано, g = цель, c = получено } } }.
]]
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local Quests = require(Shared.Config.Quests)
local Eggs = require(Shared.Config.Eggs)
local Specimens = require(Shared.Config.Specimens)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)

local QuestService = {}
local S: any

local function today(): number
	return os.time() // 86400
end

-- Выдаёт новый набор, если наступил новый день
function QuestService.refresh(player: Player)
	local data = S.PlayerDataService.get(player)
	if not data or (data.quests and data.quests.day == today()) then
		return
	end
	local list = {}
	for _, q in Quests.list do
		local goal = q.goal
		if q.money then
			goal = Formulas.roundNice(math.max(goal, S.EconomyService.incomePerSecond(player) * 300))
		end
		list[q.id] = { p = 0, g = goal, c = false }
	end
	data.quests = { day = today(), bonus = false, list = list }
	S.PlayerDataService.markDirty(player)
end

function QuestService.progress(player: Player, id: string, amount: number)
	local data = S.PlayerDataService.get(player)
	local q = data and data.quests and data.quests.list[id]
	if not q or q.p >= q.g then
		return
	end
	local before = q.p
	q.p = math.min(q.p + amount, q.g)
	-- деньги капают часто: клиенту шлём только заметные изменения
	if q.p >= q.g or math.floor(before / q.g * 50) ~= math.floor(q.p / q.g * 50) then
		S.PlayerDataService.markDirty(player)
	end
	if q.p >= q.g then
		S.Net.notify(player, `📜 Quest complete: {Formulas.questText(Quests.byId[id], q.g)}! Claim your reward`, "good")
	end
end

function QuestService.claim(player: Player, id: string): (boolean, string?)
	local data = S.PlayerDataService.get(player)
	local def = Quests.byId[id]
	local q = data and data.quests and data.quests.list[id]
	if not def or not q then
		return false, "Unknown quest"
	end
	if q.c then
		return false, "Already claimed"
	end
	if q.p < q.g then
		return false, "Not finished yet"
	end
	q.c = true
	local reward = Formulas.questReward(def, S.EconomyService.incomePerSecond(player))
	S.EconomyService.add(player, reward, true)
	S.PlayerDataService.markDirty(player)
	S.Net.effect(player, "Quest", { amount = reward })
	return true, `Reward: {Format.money(reward)}`
end

-- Приз за все задания: существо из яйца
function QuestService.claimBonus(player: Player): (boolean, string?, any?)
	local data = S.PlayerDataService.get(player)
	if not data or not data.quests then
		return false, "Loading"
	end
	if data.quests.bonus then
		return false, "Already claimed"
	end
	for _, q in data.quests.list do
		if not q.c then
			return false, "Claim all quests first"
		end
	end
	if not S.SpecimenService.hasRoom(player) then
		return false, "Inventory is full"
	end
	data.quests.bonus = true
	local eggId = Formulas.bonusEgg(data.rebirths)
	local id = Formulas.pick(Formulas.eggOdds(Eggs.byId[eggId], S.EggService.luckOf(player)), math.random())
	local isNew = not data.index[id]
	S.SpecimenService.grant(player, id)
	S.PlayerDataService.markDirty(player)
	task.spawn(S.PlayerDataService.save, player)
	return true, nil, { id = id, egg = eggId, isNew = isNew, name = Specimens.byId[id].name }
end

function QuestService.Init(services)
	S = services
	S.Net.handle("ClaimQuest", { "string" }, 0.2, QuestService.claim)
	S.Net.handle("ClaimQuestBonus", {}, 1, QuestService.claimBonus)
end

function QuestService.Start()
	while true do
		task.wait(10)
		for _, player in Players:GetPlayers() do
			QuestService.refresh(player)
		end
	end
end

return QuestService
