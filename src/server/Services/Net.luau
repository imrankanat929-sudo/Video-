--[[
	Безопасная обёртка над RemoteFunction/RemoteEvent.
	Проверяет типы аргументов, ограничивает частоту вызовов и ловит ошибки обработчиков.
	Обработчик возвращает: ok, сообщение, данные.
]]
local Players = game:GetService("Players")
local Remotes = require(game:GetService("ReplicatedStorage").Shared.Remotes)

local Net = {}
local lastCall: { [Player]: { [string]: number } } = {}

local function validArg(value, expected: string): boolean
	if type(value) ~= expected then
		return false
	end
	if expected == "string" then
		return #value > 0 and #value <= 64
	elseif expected == "number" then
		return value == value and math.abs(value) < 1e9 and value % 1 == 0
	end
	return true
end

function Net.handle(name: string, argTypes: { string }, cooldown: number, handler: (Player, ...any) -> (boolean, string?, any?))
	Remotes.func(name).OnServerInvoke = function(player: Player, ...)
		local args = { ... }
		for i, expected in argTypes do
			if not validArg(args[i], expected) then
				return false, "Bad request"
			end
		end
		local calls = lastCall[player]
		if not calls then
			if not player.Parent then
				return false, "Leaving"
			end
			calls = {}
			lastCall[player] = calls
		end
		local now = os.clock()
		if calls[name] and now - calls[name] < cooldown then
			return false, "Too fast!"
		end
		calls[name] = now

		local success, ok, message, data = pcall(handler, player, table.unpack(args, 1, #argTypes))
		if not success then
			warn(`[Net] {name}: {ok}`)
			return false, "Something went wrong"
		end
		return ok, message, data
	end
end

-- kind: "info" | "good" | "bad" | "alert"
function Net.notify(player: Player, text: string, kind: string?)
	Remotes.event("Notify"):FireClient(player, text, kind or "info")
end

function Net.notifyAll(text: string, kind: string?)
	Remotes.event("Notify"):FireAllClients(text, kind or "info")
end

function Net.effect(player: Player, name: string, payload: any?)
	Remotes.event("Effect"):FireClient(player, name, payload)
end

function Net.effectAll(name: string, payload: any?)
	Remotes.event("Effect"):FireAllClients(name, payload)
end

function Net.Init()
	Players.PlayerRemoving:Connect(function(player)
		lastCall[player] = nil
	end)
end

return Net
