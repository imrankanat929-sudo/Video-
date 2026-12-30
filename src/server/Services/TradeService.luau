--[[
	Обмен существами. Приглашение → оба выкладывают существ → оба подтверждают → короткий отсчёт → обмен.
	Любое изменение предложения снимает оба подтверждения, поэтому подменить существо в последний миг нельзя.
	До конца обмена существа остаются у хозяев; перед обменом сервер ещё раз проверяет, что всё на месте.
]]
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.Config.GameConfig)
local Remotes = require(Shared.Remotes)

local TradeService = {}
local S: any

local INVITE_TIME = 25

type Trade = { players: { Player }, offers: { { number } }, ready: { boolean }, endsAt: number?, version: number }
local trades: { [Player]: Trade } = {}
local invites: { [Player]: { [Player]: number } } = {} -- кому -> от кого -> до какого времени

-- Правила страны (PolicyService); пока они неизвестны — нельзя
local function allowed(player: Player): boolean
	return player:GetAttribute("NoTrade") == false
end

local function sideOf(trade: Trade, player: Player): number
	return if trade.players[1] == player then 1 else 2
end

local function listOf(player: Player, uids: { number })
	local out = {}
	for _, uid in uids do
		local s = S.SpecimenService.find(player, uid)
		if s then
			table.insert(out, { u = s.u, id = s.id, t = s.t })
		end
	end
	return out
end

local function publish(trade: Trade)
	for i, player in trade.players do
		local other = 3 - i
		Remotes.event("Trade"):FireClient(player, {
			name = trade.players[other].DisplayName,
			mine = listOf(player, trade.offers[i]), theirs = listOf(trade.players[other], trade.offers[other]),
			ready = trade.ready[i], theirReady = trade.ready[other],
			remaining = trade.endsAt and math.max(0, trade.endsAt - os.clock()),
		})
	end
end

local function close(trade: Trade, message: string, kind: string)
	for _, player in trade.players do
		trades[player] = nil
		if player.Parent then
			Remotes.event("Trade"):FireClient(player, nil)
			S.Net.notify(player, message, kind)
		end
	end
	trade.version += 1
end

function TradeService.cancel(player: Player, message: string?)
	invites[player] = nil
	local trade = trades[player]
	if trade then
		close(trade, message or "Trade cancelled", "bad")
	end
end

function TradeService.request(player: Player, userId: string): (boolean, string?)
	local target = Players:GetPlayerByUserId(tonumber(userId) or 0)
	if not target or target == player or not S.PlayerDataService.get(target) or not S.PlayerDataService.get(player) then
		return false, "Player not found"
	end
	if trades[player] or trades[target] then
		return false, "Already trading"
	end
	if not allowed(player) then
		return false, "Trading is not available in your region"
	elseif not allowed(target) then
		return false, "Trading is not available for this player"
	end
	-- встречное приглашение — это согласие
	if invites[player] and (invites[player][target] or 0) > os.clock() then
		return TradeService.answer(player, userId, true)
	end
	invites[target] = invites[target] or {}
	if (invites[target][player] or 0) > os.clock() then
		return false, "Wait for the answer"
	end
	invites[target][player] = os.clock() + INVITE_TIME
	S.Net.effect(target, "TradeInvite", { userId = tostring(player.UserId), name = player.DisplayName, time = INVITE_TIME })
	return true, `Trade request sent to {target.DisplayName}`
end

function TradeService.answer(player: Player, userId: string, yes: boolean): (boolean, string?)
	local from = Players:GetPlayerByUserId(tonumber(userId) or 0)
	local mine = invites[player]
	if not from or not mine or (mine[from] or 0) < os.clock() then
		return false, "The request has expired"
	end
	mine[from] = nil
	if not yes then
		S.Net.notify(from, `{player.DisplayName} declined the trade`, "bad")
		return true
	end
	if trades[player] or trades[from] then
		return false, "Already trading"
	end
	local trade: Trade = { players = { from, player }, offers = { {}, {} }, ready = { false, false }, endsAt = nil, version = 0 }
	trades[from], trades[player] = trade, trade
	publish(trade)
	return true
end

-- Положить существо в предложение или убрать
function TradeService.offer(player: Player, uid: number): (boolean, string?)
	local trade = trades[player]
	if not trade then
		return false, "No trade"
	end
	local side = sideOf(trade, player)
	local offer = trade.offers[side]
	local i = table.find(offer, uid)
	if i then
		table.remove(offer, i)
	else
		local s, err = S.SpecimenService.usable(player, uid)
		if not s then
			return false, err
		end
		if #offer >= GameConfig.TRADE_MAX then
			return false, `Up to {GameConfig.TRADE_MAX} specimens`
		end
		table.insert(offer, uid)
	end
	trade.ready = { false, false }
	trade.endsAt = nil
	trade.version += 1
	publish(trade)
	return true
end

local function execute(trade: Trade)
	local a, b = trade.players[1], trade.players[2]
	local moved = {}
	for side, player in trade.players do
		local data = S.PlayerDataService.get(player)
		if not data or S.StealingService.isCarrying(player) then
			return close(trade, "Trade failed", "bad")
		end
		if #data.specimens - #trade.offers[side] + #trade.offers[3 - side] > GameConfig.MAX_INVENTORY then
			return close(trade, `{player.DisplayName} has no room`, "bad")
		end
		moved[side] = {}
		for _, uid in trade.offers[side] do
			local s = S.SpecimenService.usable(player, uid)
			if not s then
				return close(trade, "A specimen is no longer available", "bad")
			end
			table.insert(moved[side], { id = s.id, t = s.t })
		end
	end
	-- ниже нет ожиданий: данные обоих меняются за один шаг
	for side, player in trade.players do
		for _, uid in trade.offers[side] do
			S.SpecimenService.remove(player, uid)
		end
	end
	for side, player in trade.players do
		for _, s in moved[3 - side] do
			S.SpecimenService.grant(player, s.id, s.t)
		end
	end
	close(trade, "Trade complete!", "good")
	for _, player in { a, b } do
		S.Net.effect(player, "TradeDone")
		task.spawn(S.PlayerDataService.save, player)
	end
end

function TradeService.confirm(player: Player): (boolean, string?)
	local trade = trades[player]
	if not trade then
		return false, "No trade"
	end
	if #trade.offers[1] + #trade.offers[2] == 0 then
		return false, "Add a specimen first"
	end
	local side = sideOf(trade, player)
	trade.ready[side] = not trade.ready[side]
	trade.version += 1
	trade.endsAt = nil
	if trade.ready[1] and trade.ready[2] then
		local version = trade.version
		trade.endsAt = os.clock() + GameConfig.TRADE_COUNTDOWN
		task.delay(GameConfig.TRADE_COUNTDOWN, function()
			if trade.version == version and trades[player] == trade then
				execute(trade)
			end
		end)
	end
	publish(trade)
	return true
end

function TradeService.Init(services)
	S = services
	S.Net.handle("TradeRequest", { "string" }, 1, TradeService.request)
	S.Net.handle("TradeAnswer", { "string", "boolean" }, 0.3, TradeService.answer)
	S.Net.handle("TradeOffer", { "number" }, 0.1, TradeService.offer)
	S.Net.handle("TradeConfirm", {}, 0.4, TradeService.confirm)
	S.Net.handle("TradeCancel", {}, 0.4, function(player)
		TradeService.cancel(player)
		return true
	end)
	Players.PlayerRemoving:Connect(function(player)
		for _, from in invites do
			from[player] = nil
		end
	end)
end

return TradeService
