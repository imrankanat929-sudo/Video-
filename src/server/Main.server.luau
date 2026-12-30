-- Точка входа сервера: загружает сервисы, связывает их и запускает.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

Players.CharacterAutoLoads = false -- персонаж появляется после загрузки данных и выдачи базы

local ServicesFolder = script.Parent.Services
require(ReplicatedStorage:WaitForChild("Shared").Remotes)

local ORDER = {
	"Net", "GuardService", "PlayerDataService", "EconomyService", "BaseService", "SpecimenService", "CharacterService",
	"StealingService", "MutationService", "EggService", "UpgradeService", "RebirthService",
	"EventService", "QuestService", "RewardService", "StoreService", "GearService", "TradeService", "BossService", "MoonService",
	"VaultService", "LeaderboardService", "PlayerLifecycle",
}

local Services = {}
for _, name in ORDER do
	Services[name] = require(ServicesFolder[name])
end
for _, name in ORDER do
	if Services[name].Init then
		Services[name].Init(Services)
	end
end
for _, name in ORDER do
	if Services[name].Start then
		task.spawn(Services[name].Start)
	end
end
