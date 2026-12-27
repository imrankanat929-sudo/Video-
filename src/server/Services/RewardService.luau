-- Награды за возвращение: вход каждый день, время в игре, промокоды, бонус за друзей на сервере.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local Rewards = require(Shared.Config.Rewards)
local Gear = require(Shared.Config.Gear)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)
local Codes = require(script.Parent.Parent.Codes)

local RewardService = {}
local S: any

local STEP = 5
local friends: { [Player]: number } = {}

local function today(): number
	return os.time() // 86400
end

-- Выдаёт награду. Возвращает сообщение и, если это яйцо, данные для сцены открытия
local function give(player: Player, r): (boolean, string?, any?)
	if r.egg then
		if not S.SpecimenService.hasRoom(player) then
			return false, "Inventory is full"
		end
		local eggId = r.egg
		if type(eggId) == "number" then
			eggId = Formulas.bonusEgg(S.PlayerDataService.get(player).rebirths + eggId)
		end
		return true, nil, S.EggService.gift(player, eggId)
	elseif r.item then
		S.GearService.addItem(player, r.item, r.count or 1)
		return true, `You got {r.count or 1} x {Gear.byId[r.item].name}!`
	end
	local amount = Formulas.reward(r, S.EconomyService.incomePerSecond(player))
	S.EconomyService.add(player, amount, true)
	S.Net.effect(player, "Quest", { amount = amount })
	return true, `Reward: {Format.money(amount)}`
end

function RewardService.claimDaily(player: Player): (boolean, string?, any?)
	local data = S.PlayerDataService.get(player)
	if not data then
		return false, "Loading"
	end
	local d, day = data.daily, today()
	if d.day >= day then
		return false, "Come back tomorrow!"
	end
	local streak = if d.day == day - 1 then d.streak % #Rewards.daily + 1 else 1
	local ok, message, payload = give(player, Rewards.daily[streak])
	if ok then
		data.daily = { day = day, streak = streak }
		S.PlayerDataService.markDirty(player)
		task.spawn(S.PlayerDataService.save, player)
	end
	return ok, message, payload
end

function RewardService.claimGift(player: Player): (boolean, string?, any?)
	local data = S.PlayerDataService.get(player)
	if not data then
		return false, "Loading"
	end
	local gift = Rewards.gifts[data.gifts.n + 1]
	if not gift then
		return false, "Already claimed"
	end
	if data.gifts.time < gift.at * 60 then
		return false, "Play a bit longer"
	end
	local ok, message, payload = give(player, gift)
	if ok then
		data.gifts.n += 1
		S.PlayerDataService.markDirty(player)
	end
	return ok, message, payload
end

function RewardService.redeem(player: Player, text: string): (boolean, string?, any?)
	local data = S.PlayerDataService.get(player)
	if not data then
		return false, "Loading"
	end
	local code = text:upper():gsub("%s", "")
	local r = Codes[code]
	if not r then
		return false, "This code does not exist"
	end
	if data.codes[code] then
		return false, "You already used this code"
	end
	local last = r.untilDay
	if last and os.time() >= os.time({ year = last[1], month = last[2], day = last[3], hour = 0 }) then
		return false, "This code has expired"
	end
	local ok, message, payload = give(player, r)
	if ok then
		data.codes[code] = true
		S.PlayerDataService.markDirty(player)
		task.spawn(S.PlayerDataService.save, player)
	end
	return ok, message, payload
end

function RewardService.friendMult(player: Player): number
	return 1 + Rewards.FRIEND_BONUS * (friends[player] or 0)
end

-- Пересчёт друзей на сервере: только для загруженных игроков
local function countFriends(player: Player)
	local n = 0
	for _, other in Players:GetPlayers() do
		if other ~= player then
			local ok, yes = pcall(player.IsFriendsWithAsync, player, other.UserId)
			n += if ok and yes then 1 else 0
		end
	end
	n = math.min(n, Rewards.FRIEND_MAX)
	if S.PlayerDataService.get(player) and friends[player] ~= n then
		friends[player] = n
		player:SetAttribute("Friends", n)
		S.EconomyService.refreshBoost(player)
	end
end

function RewardService.setup(player: Player)
	RewardService.tick(player, 0)
	task.spawn(function()
		for _, p in Players:GetPlayers() do
			countFriends(p)
		end
	end)
end

-- Время в игре за сегодня; в полночь по UTC начинается заново
function RewardService.tick(player: Player, seconds: number)
	local data = S.PlayerDataService.get(player)
	if not data then
		return
	end
	if data.gifts.day ~= today() then
		data.gifts = { day = today(), time = 0, n = 0 }
		S.PlayerDataService.markDirty(player)
	end
	local g = data.gifts
	local before = g.time
	g.time = math.min(g.time + seconds, 86400)
	local gift = Rewards.gifts[g.n + 1]
	if gift and before < gift.at * 60 and g.time >= gift.at * 60 then
		S.PlayerDataService.markDirty(player)
		S.Net.notify(player, "🎁 A free gift is ready! Open Rewards", "good")
	end
end

function RewardService.Init(services)
	S = services
	S.Net.handle("ClaimDaily", {}, 1, RewardService.claimDaily)
	S.Net.handle("ClaimGift", {}, 1, RewardService.claimGift)
	S.Net.handle("RedeemCode", { "string" }, 1.5, RewardService.redeem)
	Players.PlayerRemoving:Connect(function(player)
		friends[player] = nil
		task.delay(1, function()
			for _, p in Players:GetPlayers() do
				countFriends(p)
			end
		end)
	end)
end

function RewardService.Start()
	while true do
		task.wait(STEP)
		for _, player in Players:GetPlayers() do
			RewardService.tick(player, STEP)
		end
	end
end

return RewardService
