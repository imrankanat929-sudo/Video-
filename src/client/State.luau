-- Копия данных игрока на клиенте: только для показа.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Formulas = require(ReplicatedStorage.Shared.Formulas)

local player = Players.LocalPlayer

local State = {
	data = { specimens = {}, upgrades = {}, pads = 4, rebirths = 0, index = {}, mutation = nil, stats = {} } :: any,
	loaded = false,
}

local listeners: { () -> () } = {}
local moneyListeners: { (number) -> () } = {}

function State.money(): number
	return player:GetAttribute("Money") or 0
end

function State.mult(): number
	return Formulas.playerMult(State.data)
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
	State.data = snapshot
	State.loaded = true
	if snapshot.mutation then
		-- время считаем от своих часов: часы сервера и клиента могут расходиться
		snapshot.mutation.readyAt = os.clock() + snapshot.mutation.remaining
	end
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
