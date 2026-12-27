-- Доска «самый богатый на сервере».
local Players = game:GetService("Players")
local Format = require(game:GetService("ReplicatedStorage").Shared.Format)

local LeaderboardService = {}
local S: any

function LeaderboardService.update()
	local rows = {}
	for _, player in Players:GetPlayers() do
		local data = S.PlayerDataService.get(player)
		if data then
			-- таблица в интерфейсе читает атрибуты (Money и Income ставит EconomyService)
			player:SetAttribute("Steals", data.stats.steals)
			player:SetAttribute("Rebirths", data.rebirths)
			table.insert(rows, { name = player.DisplayName, money = data.money })
		end
	end
	table.sort(rows, function(a, b)
		return a.money > b.money
	end)
	for _, gui in (workspace :: any).Map.Leaderboard:GetChildren() do
		if gui:IsA("SurfaceGui") then
			for i = 1, 5 do
				local row = rows[i];
				(gui :: any)["Name" .. i].Text = if row then `{i}. {row.name}` else `{i}.`;
				(gui :: any)["Value" .. i].Text = if row then Format.money(row.money) else ""
			end
		end
	end
end

function LeaderboardService.Init(services)
	S = services
end

function LeaderboardService.Start()
	while true do
		LeaderboardService.update()
		task.wait(3)
	end
end

return LeaderboardService
