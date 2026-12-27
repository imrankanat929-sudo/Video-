-- Копия данных игрока на клиенте: только для показа.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local Rewards = require(ReplicatedStorage.Shared.Config.Rewards)
local Events = require(ReplicatedStorage.Shared.Config.Events)

local player = Players.LocalPlayer

local State = {
	data = { specimens = {}, upgrades = {}, pads = 4, rebirths = 0, index = {}, mutation = nil, stats = {}, gear = {}, items = {}, daily = { day = 0, streak = 0 }, gifts = { day = 0, time = 0, n = 0 } } :: any,
	receivedAt = 0, -- когда пришёл снимок: время подарков дальше считаем сами
	loaded = false,
	player = player,
	goal = nil :: string?, -- куда ведёт текущая подсказка
	revenge = false, -- вести стрелки к базе обидчика
	visited = false, -- дошёл ли игрок до своей базы
}

local listeners: { () -> () } = {}
local moneyListeners: { (number) -> () } = {}

function State.money(): number
	return player:GetAttribute("Money") or 0
end

function State.mult(): number
	return Formulas.playerMult(State.data) * (player:GetAttribute("Boost") or 1)
end

-- Текущее событие сервера (или nil) и сколько секунд осталось до его конца либо до следующего
function State.event(): (any, number)
	local active = Events.byId[workspace:GetAttribute("EventId") or ""]
	local at = workspace:GetAttribute(if active then "EventEnds" else "EventNext") or 0
	return active, math.max(0, at - workspace:GetServerTimeNow())
end

-- Удача яиц с учётом события: шансы в интерфейсе обязаны совпадать с серверными
function State.luck(): number
	local active = State.event()
	local boost = if (workspace:GetAttribute("LuckUntil") or 0) > workspace:GetServerTimeNow() then Products.LUCK else 1
	return Formulas.luck(State.data.upgrades.Luck) * math.max(active and active.luck or 1, boost)
end

-- Ежедневная награда: какой день серии следующий и можно ли забрать сейчас
function State.daily(): (number, boolean)
	local d, today = State.data.daily, workspace:GetServerTimeNow() // 86400
	return if d.day >= today - 1 then d.streak % #Rewards.daily + 1 else 1, d.day < today
end

function State.playedToday(): number
	return State.data.gifts.time + os.clock() - State.receivedAt
end

-- Есть ли бесплатная награда, которую пора забрать
function State.rewardReady(): boolean
	local _, daily = State.daily()
	local gift = Rewards.gifts[State.data.gifts.n + 1]
	return State.loaded and (daily or (gift ~= nil and State.playedToday() >= gift.at * 60))
end

function State.onChange(fn: () -> ())
	table.insert(listeners, fn)
	if State.loaded then
		fn()
	end
end

function State.onMoney(fn: (number) -> ())
	table.insert(moneyListeners, fn)
	fn(State.money())
end

local function apply(snapshot)
	local before = State.data.mutation
	State.data = snapshot
	State.loaded = true
	State.receivedAt = os.clock()
	if snapshot.mutation then
		-- время считаем от своих часов: часы сервера и клиента могут расходиться
		local m = snapshot.mutation
		m.readyAt = os.clock() + m.remaining
		-- полная длительность для полосы прогресса: во время события мутации короче
		m.total = if before and math.abs(before.readyAt - m.readyAt) < 2 then before.total else m.remaining
	end
	for _, fn in listeners do
		task.spawn(fn)
	end
end

-- Повторить подписчикам: изменилось что-то кроме данных сервера
function State.refresh()
	for _, fn in listeners do
		task.spawn(fn)
	end
end

function State.start()
	Remotes.event("State").OnClientEvent:Connect(apply)
	player:GetAttributeChangedSignal("Money"):Connect(function()
		local m = State.money()
		for _, fn in moneyListeners do
			fn(m)
		end
	end)
	task.spawn(function()
		while not State.loaded do
			local ok, success, _, snapshot = pcall(function()
				return Remotes.func("GetState"):InvokeServer()
			end)
			if ok and success and not State.loaded then
				apply(snapshot)
			end
			task.wait(1)
		end
	end)
end

return State
