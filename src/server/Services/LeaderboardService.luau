--[[
	Доски лидеров. У зоны улучшений — игроки этого сервера, на стартовой площади — весь мир (OrderedDataStore).
	Пока мировых данных нет (Studio, сбой, новая игра), площадь показывает игроков сервера.
]]
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.Config.GameConfig)
local Format = require(Shared.Format)

local LeaderboardService = {}
local S: any

local WORLD_EVERY = 120
-- доска на карте -> что сравнивает; world — мировая
local BOARDS = {
	Leaderboard = { key = "money" },
	TopMoney = { key = "money", world = true, title = "RICHEST" },
	TopSteals = { key = "steals", world = true, title = "THIEVES" },
}
local stores: { [string]: any } = {}
local world: { [string]: { any } } = {}
local names: { [number]: string } = {}

local function fill(name: string, board, rows: { any }, isWorld: boolean)
	for _, gui in (workspace :: any).Map[name]:GetChildren() do
		if gui:IsA("SurfaceGui") then
			if board.world then
				(gui :: any).Header.Text = (if isWorld then "🌍 WORLD " else "SERVER ") .. board.title
			end
			for i = 1, 5 do
				local row = rows[i];
				(gui :: any)["Name" .. i].Text = if row then `{i}. {row.name}` else `{i}.`;
				(gui :: any)["Value" .. i].Text = if not row then "" elseif board.key == "money" then Format.money(row.value) else Format.short(row.value)
			end
		end
	end
end

function LeaderboardService.update()
	local all = {}
	for _, player in Players:GetPlayers() do
		local data = S.PlayerDataService.get(player)
		if data then
			-- таблица в интерфейсе читает атрибуты (Money и Income ставит EconomyService)
			player:SetAttribute("Steals", data.stats.steals)
			player:SetAttribute("Rebirths", data.rebirths)
			table.insert(all, { name = player.DisplayName, money = data.money, steals = data.stats.steals })
		end
	end
	for name, board in BOARDS do
		local top = board.world and world[board.key]
		if top and #top > 0 then
			fill(name, board, top, true)
			continue
		end
		local rows = {}
		for _, r in all do
			table.insert(rows, { name = r.name, value = r[board.key] })
		end
		table.sort(rows, function(a, b)
			return a.value > b.value
		end)
		fill(name, board, rows, false)
	end
end

local function nameOf(userId: number): string
	local here = Players:GetPlayerByUserId(userId)
	if here then
		return here.DisplayName
	end
	if not names[userId] then
		local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
		if not ok then
			return "Player"
		end
		names[userId] = name
	end
	return names[userId]
end

-- Отправляет результаты своих игроков и читает мировую пятёрку
function LeaderboardService.sync()
	for key, store in stores do
		for _, player in Players:GetPlayers() do
			local data = S.PlayerDataService.get(player)
			local value = data and math.floor(if key == "money" then data.money else data.stats.steals)
			if value and value > 0 then
				pcall(store.SetAsync, store, tostring(player.UserId), value)
			end
		end
		local ok, page = pcall(function()
			return store:GetSortedAsync(false, 5):GetCurrentPage()
		end)
		if ok then
			local rows = {}
			for _, e in page do
				table.insert(rows, { name = nameOf(tonumber(e.key) or 0), value = e.value })
			end
			world[key] = rows
		end
	end
end

function LeaderboardService.Init(services)
	S = services
	for _, board in BOARDS do
		if board.world then
			pcall(function()
				stores[board.key] = DataStoreService:GetOrderedDataStore(GameConfig.TOP_DATASTORE .. board.key)
			end)
		end
	end
end

function LeaderboardService.Start()
	task.spawn(function()
		task.wait(10)
		while true do
			LeaderboardService.sync()
			task.wait(WORLD_EVERY)
		end
	end)
	while true do
		LeaderboardService.update()
		task.wait(3)
	end
end

return LeaderboardService
