-- Деньги: начисление, списание, пассивный доход и сбор.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.Config.GameConfig)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)

local EconomyService = {}
local S: any

local function publish(player: Player, money: number)
	player:SetAttribute("Money", money)
	local stats = player:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild("Money")
	if value then
		(value :: StringValue).Value = Format.money(money)
	end
end

function EconomyService.setup(player: Player)
	local data = S.PlayerDataService.get(player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local money = Instance.new("StringValue")
	money.Name = "Money"
	money.Parent = stats
	local rebirths = Instance.new("IntValue")
	rebirths.Name = "Rebirths"
	rebirths.Value = data.rebirths
	rebirths.Parent = stats
	stats.Parent = player
	publish(player, data.money)
end

-- bonus = true: награда, не засчитывается в задание «заработай денег»
function EconomyService.add(player: Player, amount: number, bonus: boolean?)
	local data = S.PlayerDataService.get(player)
	if not data or amount ~= amount or amount <= 0 then
		return
	end
	data.money = math.min(data.money + amount, GameConfig.MAX_MONEY)
	if data.stats.earned == 0 then
		S.PlayerDataService.markDirty(player) -- клиентская подсказка для новичка
	end
	data.stats.earned += amount
	publish(player, data.money)
	if not bonus then
		S.QuestService.progress(player, "Earn", amount)
	end
end

function EconomyService.trySpend(player: Player, amount: number): boolean
	local data = S.PlayerDataService.get(player)
	if not data or amount ~= amount or amount < 0 or data.money < amount then
		return false
	end
	data.money -= amount
	publish(player, data.money)
	return true
end

function EconomyService.set(player: Player, amount: number)
	local data = S.PlayerDataService.get(player)
	data.money = amount
	publish(player, amount)
end

-- Забирает накопленное со всех существ (или с одного)
-- quiet — без звука и надписи (автосбор)
function EconomyService.collect(player: Player, only: any?, quiet: boolean?): number
	local data = S.PlayerDataService.get(player)
	if not data then
		return 0
	end
	local total = 0
	for _, s in data.specimens do
		if (not only or only == s) and s.c >= 1 then
			total += s.c
			s.c = 0
			S.BaseService.setStored(player, s)
		end
	end
	total = math.floor(total)
	if total > 0 then
		EconomyService.add(player, total)
		if not only and not quiet then
			S.Net.effect(player, "Collect", { amount = total })
		end
	end
	return total
end

-- Множитель дохода игрока вместе с геймпассами и друзьями; их часть клиент видит в атрибуте Boost
function EconomyService.mult(player: Player): number
	local data = S.PlayerDataService.get(player)
	return Formulas.playerMult(data) * S.StoreService.incomeMult(player) * S.RewardService.friendMult(player)
end

function EconomyService.refreshBoost(player: Player)
	player:SetAttribute("Boost", S.StoreService.incomeMult(player) * S.RewardService.friendMult(player))
	S.BaseService.refresh(player)
end

function EconomyService.incomePerSecond(player: Player): number
	local data = S.PlayerDataService.get(player)
	if not data then
		return 0
	end
	local mult, sum = EconomyService.mult(player) * S.EventService.mult("income"), 0
	for _, s in data.specimens do
		if s.s and not S.SpecimenService.isLocked(player, s.u) then
			sum += Formulas.income(s.id, s.t, mult)
		end
	end
	return sum
end

function EconomyService.tick(player: Player, dt: number)
	local data = S.PlayerDataService.get(player)
	if not data then
		return
	end
	local mult = EconomyService.mult(player) * S.EventService.mult("income")
	for _, s in data.specimens do
		-- пока существо несёт вор, дохода нет
		if s.s and not S.SpecimenService.isLocked(player, s.u) then
			s.c = math.min(s.c + Formulas.income(s.id, s.t, mult) * dt, GameConfig.MAX_MONEY)
			S.BaseService.setStored(player, s)
		end
	end
	player:SetAttribute("Income", EconomyService.incomePerSecond(player))
end

function EconomyService.Init(services)
	S = services
end

function EconomyService.Start()
	local last = os.clock()
	while true do
		task.wait(1)
		local now = os.clock()
		local dt = math.min(now - last, 5)
		last = now
		for _, player in Players:GetPlayers() do
			EconomyService.tick(player, dt)
		end
	end
end

return EconomyService
